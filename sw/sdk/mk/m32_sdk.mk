M32_SDK_MK := $(abspath $(lastword $(MAKEFILE_LIST)))
M32_SDK_ROOT := $(abspath $(dir $(M32_SDK_MK))/..)
M32_PROJECT_ROOT := $(abspath $(M32_SDK_ROOT)/../..)

APP ?= app
SRCS ?=
INCLUDES ?=
SDK_EXTRA_SRCS ?=
SDK_EXTRA_INC ?=
SDK_BUILD_DIR ?= .sdk_build

SDK_CC ?= riscv-none-elf-gcc
SDK_OBJDUMP ?= riscv-none-elf-objdump
SDK_PYTHON ?= python3

SDK_CRT0 := $(M32_SDK_ROOT)/startup/crt0.S
SDK_LD := $(M32_SDK_ROOT)/ld/m32_freertos.ld
SDK_IMAGE_TOOL := $(M32_PROJECT_ROOT)/soc/scripts/m32_make_flash_image.py
SDK_CRC_FLASH_BOOT_HEX := $(M32_PROJECT_ROOT)/soc/build/sw/m32_crc_flash_boot.hex
SDK_FREERTOS_ROOT := $(M32_SDK_ROOT)/freertos/kernel

# BSP sources always linked into every SDK app (UART core dump on exception).
SDK_BSP_SRCS := \
	$(M32_SDK_ROOT)/bsp/src/core_dump_entry.S \
	$(M32_SDK_ROOT)/bsp/src/core_dump.c

ifeq ($(USE_FREERTOS),1)
SDK_FREERTOS_SRCS := \
	$(SDK_FREERTOS_ROOT)/tasks.c \
	$(SDK_FREERTOS_ROOT)/queue.c \
	$(SDK_FREERTOS_ROOT)/list.c \
	$(SDK_FREERTOS_ROOT)/portable/MemMang/heap_4.c \
	$(SDK_FREERTOS_ROOT)/portable/GCC/RISC-V/port.c \
	$(M32_SDK_ROOT)/bsp/src/plic_isr.c \
	$(M32_SDK_ROOT)/bsp/src/freertos_hooks.c \
	$(M32_SDK_ROOT)/bsp/src/freertos_runtime.c
SDK_FREERTOS_ASM_SRCS := \
	$(SDK_FREERTOS_ROOT)/portable/GCC/RISC-V/portASM.S
SDK_FREERTOS_OBJS := \
	$(SDK_BUILD_DIR)/portASM.o
SDK_FREERTOS_INC := \
	-I$(SDK_FREERTOS_ROOT)/include \
	-I$(SDK_FREERTOS_ROOT)/portable/GCC/RISC-V \
	-I$(SDK_FREERTOS_ROOT)/portable/GCC/RISC-V/chip_specific_extensions/RISCV_MTIME_CLINT_no_extensions \
	-I$(M32_SDK_ROOT)/freertos/config
endif

SDK_ALL_SRCS := $(SRCS) $(SDK_EXTRA_SRCS) $(SDK_BSP_SRCS) $(SDK_CRT0)
SDK_ALL_SRCS += $(SDK_FREERTOS_SRCS)
SDK_INC_FLAGS := -I$(M32_SDK_ROOT)/bsp/include -I$(M32_PROJECT_ROOT)/sw/include $(INCLUDES) $(SDK_EXTRA_INC) $(SDK_FREERTOS_INC)
SDK_COMMON_FLAGS := -march=rv32im_zce_zicsr_zifencei -mabi=ilp32 -Os -ffreestanding -fno-builtin -Wall $(SDK_INC_FLAGS)
SDK_CFLAGS ?= -std=gnu99
SDK_LDFLAGS := -nostdlib -nostartfiles -Wl,-T$(SDK_LD) -Wl,--no-relax -Wl,-Map=$(APP).map

.PHONY: all build image image-badcrc bootrom flash debug-bit clean

all: build image

build: $(APP).elf

$(APP).elf: $(SDK_ALL_SRCS) $(SDK_FREERTOS_OBJS) $(SDK_LD)
	$(SDK_CC) $(SDK_COMMON_FLAGS) $(SDK_CFLAGS) $(SDK_LDFLAGS) -o $@ $(SDK_ALL_SRCS) $(SDK_FREERTOS_OBJS)

$(SDK_BUILD_DIR)/portASM.o: $(SDK_FREERTOS_ROOT)/portable/GCC/RISC-V/portASM.S
	@mkdir -p $(SDK_BUILD_DIR)
	$(SDK_CC) $(SDK_COMMON_FLAGS) $(SDK_CFLAGS) -c -o $@ $<

image: $(APP).bin

$(APP).bin: $(APP).elf $(SDK_IMAGE_TOOL)
	$(SDK_PYTHON) $(SDK_IMAGE_TOOL) \
		--copy-sections .vector \
		--copy-sections .dtcm_data \
		--copy-sections .text,.srodata,.rodata,.sdata,.data \
		--zero-section .sdk_no_zero_section \
		$< $@

image-badcrc: $(APP)_badcrc.bin

$(APP)_badcrc.bin: $(APP).elf $(SDK_IMAGE_TOOL)
	$(SDK_PYTHON) $(SDK_IMAGE_TOOL) \
		--copy-sections .vector \
		--copy-sections .dtcm_data \
		--copy-sections .text,.srodata,.rodata,.sdata,.data \
		--zero-section .sdk_no_zero_section \
		--no-crc \
		$< $@

bootrom:
	$(MAKE) -C $(M32_PROJECT_ROOT)/soc crc-flash-boot-hex

flash: $(APP).bin
	$(MAKE) -C $(M32_PROJECT_ROOT)/soc fpga-flash-program FLASH_BIN=$(abspath $(APP).bin) FLASH_OFFSET=0x0

debug-bit:
	$(MAKE) -C $(M32_PROJECT_ROOT)/soc fpga-pynq-z2-bit FPGA_ROM_INIT_HEX=$(abspath $(SDK_CRC_FLASH_BOOT_HEX)) M32_PYNQ_Z2_ENABLE_DEBUG=1

clean:
	rm -rf $(SDK_BUILD_DIR) $(APP).elf $(APP).bin $(APP)_badcrc.bin $(APP).map
