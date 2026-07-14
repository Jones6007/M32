SHELL := /bin/bash

PROJECT_ROOT := $(abspath ..)
SOC_ROOT := $(abspath .)
RTL_FILELIST := $(SOC_ROOT)/rtl/files.f
BUILD_DIR := $(SOC_ROOT)/build
RISCV_ARCH_TEST_DIR := $(SOC_ROOT)/third_party/riscv-arch-test
M32_ARCH_TEST_CONFIG_DIR := $(SOC_ROOT)/tests/arch/m32-rv32i
M32_ARCH_TEST_CONFIG := $(M32_ARCH_TEST_CONFIG_DIR)/test_config.yaml
M32_ARCH_TEST_ELF_DIR := $(BUILD_DIR)/riscv-arch-test/m32-rv32i/elfs
M32_ARCH_TEST_HEX_DIR := $(BUILD_DIR)/riscv-arch-test/m32-rv32i/hex
M32_ARCH_TEST_WORK_SRC := $(BUILD_DIR)/riscv-arch-test-src
M32_ARCH_TEST_EXTENSIONS := I,M,Zicsr,Zifencei,Zca
M32_ARCH_TEST_EXCLUDE_EXTENSIONS := Sm
SPIKE_TEXT_BASE := 0x80000000
SPIKE_PREFIX_TEST := core_alu_imm
SPIKE_PREFIX_COUNT := 31
SPIKE_REF_LD := $(SOC_ROOT)/tests/ref/spike_text_80000000.ld
CORE_TEST_SRC := $(wildcard $(PROJECT_ROOT)/sw/tests/core_*.S)
CORE_TRAP_SRC := $(wildcard $(PROJECT_ROOT)/sw/tests/core_trap_*.S)
CORE_CSR_SRC := $(wildcard $(PROJECT_ROOT)/sw/tests/core_csr_*.S)
CORE_M_SRC := $(wildcard $(PROJECT_ROOT)/sw/tests/core_m_*.S)
CORE_C_TRAP_SRC := $(wildcard $(PROJECT_ROOT)/sw/tests/core_c_trap_*.S)
CORE_C_SRC := $(filter-out $(CORE_C_TRAP_SRC),$(wildcard $(PROJECT_ROOT)/sw/tests/core_c_*.S))
CORE_PASS_SRC := $(filter-out $(CORE_TRAP_SRC) $(CORE_CSR_SRC) $(CORE_M_SRC) $(CORE_C_SRC) $(CORE_C_TRAP_SRC),$(CORE_TEST_SRC))
CORE_PASS_TESTS := $(basename $(notdir $(CORE_PASS_SRC)))
CORE_TRAP_TESTS := $(basename $(notdir $(CORE_TRAP_SRC)))
CORE_TESTS := $(CORE_PASS_TESTS) $(CORE_TRAP_TESTS)
CORE_TEST_HEX := $(addprefix $(BUILD_DIR)/tests/,$(addsuffix .hex,$(CORE_TESTS)))
CORE_CSR_TESTS := $(basename $(notdir $(CORE_CSR_SRC)))
CORE_CSR_HEX := $(addprefix $(BUILD_DIR)/tests/,$(addsuffix .hex,$(CORE_CSR_TESTS)))
CORE_CSR_LOCKSTEP_TESTS := core_csr_zicsr_lockstep
CORE_M_TESTS := $(basename $(notdir $(CORE_M_SRC)))
CORE_M_HEX := $(addprefix $(BUILD_DIR)/tests/,$(addsuffix .hex,$(CORE_M_TESTS)))
CORE_C_TESTS := $(basename $(notdir $(CORE_C_SRC)))
CORE_C_HEX := $(addprefix $(BUILD_DIR)/tests/,$(addsuffix .hex,$(CORE_C_TESTS)))
CORE_C_TRAP_TESTS := $(basename $(notdir $(CORE_C_TRAP_SRC)))
CORE_C_TRAP_HEX := $(addprefix $(BUILD_DIR)/tests/,$(addsuffix .hex,$(CORE_C_TRAP_TESTS)))
# m32_core is split into textbook submodules (regfile / decoder / alu / divider /
# lsu / csr / branch_predict / fetch). List them once here so every testbench and
# the SoC builds pick up new submodules by editing only this variable.
M32_CORE_SRCS := \
	$(SOC_ROOT)/rtl/core/m32_core.v \
	$(SOC_ROOT)/rtl/core/m32_divider.v \
	$(SOC_ROOT)/rtl/core/m32_branch_predict.v \
	$(SOC_ROOT)/rtl/core/m32_csr.v \
	$(SOC_ROOT)/rtl/core/m32_alu.v \
	$(SOC_ROOT)/rtl/core/m32_lsu.v \
	$(SOC_ROOT)/rtl/core/m32_fetch.v \
	$(SOC_ROOT)/rtl/core/m32_regfile.v \
	$(SOC_ROOT)/rtl/core/m32_decoder.v
CORE_TB_SRCS := $(M32_CORE_SRCS) $(SOC_ROOT)/sim/tb/tb_m32_core_smoke.v
CORE_WAIT_TB_SRCS := $(M32_CORE_SRCS) $(SOC_ROOT)/sim/tb/tb_m32_core_wait.v
CORE_DEBUG_TB_SRCS := $(M32_CORE_SRCS) $(SOC_ROOT)/sim/tb/tb_m32_core_debug.v
CORE_DEBUG_DRAIN_TB_SRCS := $(M32_CORE_SRCS) $(SOC_ROOT)/sim/tb/tb_m32_core_debug_drain.v
CORE_IRQ_TB_SRCS := $(M32_CORE_SRCS) $(SOC_ROOT)/sim/tb/tb_m32_core_irq.v
CORE_IRQ_VECTORED_HEX := $(BUILD_DIR)/tests/irq_vectored.hex
TCM_TB_SRCS := $(SOC_ROOT)/rtl/mem/m32_tcm.v $(SOC_ROOT)/sim/tb/tb_m32_tcm.v
IFETCH_TB_SRCS := $(SOC_ROOT)/rtl/core/m32_ifetch_buffer.v $(SOC_ROOT)/sim/tb/tb_m32_ifetch_buffer.v
IFETCH_PREFETCH_TB_SRCS := $(SOC_ROOT)/rtl/core/m32_ifetch_prefetch_buffer.v $(SOC_ROOT)/sim/tb/tb_m32_ifetch_prefetch_buffer.v
IFETCH_AXI_TB_SRCS := $(SOC_ROOT)/rtl/core/m32_ifetch_axi_adapter.v $(SOC_ROOT)/sim/tb/tb_m32_ifetch_axi_adapter.v
SOC_TB_SRCS := $(M32_CORE_SRCS) $(SOC_ROOT)/rtl/core/m32_ifetch_prefetch_buffer.v $(SOC_ROOT)/rtl/mem/m32_tcm.v $(SOC_ROOT)/rtl/periph/m32_uart16550.v $(SOC_ROOT)/rtl/top/m32_soc_top.v $(SOC_ROOT)/sim/tb/tb_m32_soc_uart.v
SOC_AXI_TB_SRCS := $(M32_CORE_SRCS) $(SOC_ROOT)/rtl/core/m32_ifetch_prefetch_buffer.v $(SOC_ROOT)/rtl/core/m32_ifetch_axi_adapter.v $(SOC_ROOT)/rtl/core/m32_lsu_axi_adapter.v $(SOC_ROOT)/rtl/axi/m32_axi_read_arbiter_2x1.v $(SOC_ROOT)/rtl/axi/m32_axi_interconnect_2x1.v $(SOC_ROOT)/rtl/axi/m32_axi_interconnect_3x1.v $(SOC_ROOT)/rtl/axi/gen/m32_axi_bus_xbar.v $(SOC_ROOT)/rtl/mem/m32_tcm.v $(SOC_ROOT)/rtl/mem/m32_axi_rom.v $(SOC_ROOT)/rtl/mem/m32_axi_bram.v $(SOC_ROOT)/rtl/periph/m32_uart.v $(SOC_ROOT)/rtl/periph/m32_uart16550.v $(SOC_ROOT)/rtl/periph/m32_uart_axi.v $(SOC_ROOT)/rtl/periph/m32_clint_axi.v $(SOC_ROOT)/rtl/periph/m32_plic_axi.v $(SOC_ROOT)/rtl/periph/m32_gpio_axi.v $(SOC_ROOT)/rtl/periph/m32_spi_flash_axi.v $(SOC_ROOT)/rtl/top/m32_core_cluster.v $(SOC_ROOT)/rtl/top/m32_soc_axi_top.v $(SOC_ROOT)/sim/tb/tb_m32_soc_axi_uart.v
CRC_BOOT_TB_SRCS := $(filter-out $(SOC_ROOT)/sim/tb/tb_m32_soc_axi_uart.v,$(SOC_AXI_TB_SRCS)) $(SOC_ROOT)/sim/tb/m32_spi_flash_model.v $(SOC_ROOT)/sim/tb/tb_m32_crc_boot.v
SOC_DEBUG_TB_SRCS := $(M32_CORE_SRCS) $(SOC_ROOT)/rtl/core/m32_ifetch_prefetch_buffer.v $(SOC_ROOT)/rtl/core/m32_ifetch_axi_adapter.v $(SOC_ROOT)/rtl/core/m32_lsu_axi_adapter.v $(SOC_ROOT)/rtl/axi/m32_axi_arbiter_2x1.v $(SOC_ROOT)/rtl/axi/m32_axi_read_arbiter_2x1.v $(SOC_ROOT)/rtl/axi/m32_axi_interconnect_2x1.v $(SOC_ROOT)/rtl/axi/m32_axi_interconnect_3x1.v $(SOC_ROOT)/rtl/axi/gen/m32_axi_bus_xbar.v $(SOC_ROOT)/rtl/mem/m32_tcm.v $(SOC_ROOT)/rtl/mem/m32_axi_rom.v $(SOC_ROOT)/rtl/mem/m32_axi_bram.v $(SOC_ROOT)/rtl/periph/m32_uart.v $(SOC_ROOT)/rtl/periph/m32_uart16550.v $(SOC_ROOT)/rtl/periph/m32_uart_axi.v $(SOC_ROOT)/rtl/periph/m32_clint_axi.v $(SOC_ROOT)/rtl/periph/m32_plic_axi.v $(SOC_ROOT)/rtl/periph/m32_gpio_axi.v $(SOC_ROOT)/rtl/periph/m32_spi_flash_axi.v $(SOC_ROOT)/rtl/debug/m32_jtag_dtm.v $(SOC_ROOT)/rtl/debug/m32_debug_module_axi.v $(SOC_ROOT)/rtl/top/m32_core_cluster.v $(SOC_ROOT)/rtl/top/m32_soc_axi_top.v $(SOC_ROOT)/sim/tb/tb_m32_soc_axi_debug.v
DEBUG_DM_TB_SRCS := $(SOC_ROOT)/rtl/debug/m32_debug_module_axi.v $(SOC_ROOT)/sim/tb/tb_m32_debug_module_axi.v
AXI_TB_SRCS := $(SOC_ROOT)/rtl/periph/m32_uart16550.v $(SOC_ROOT)/rtl/periph/m32_uart_axi.v $(SOC_ROOT)/sim/tb/tb_m32_uart_axi.v
UART16550_TB_SRCS := $(SOC_ROOT)/rtl/periph/m32_uart16550.v $(SOC_ROOT)/rtl/periph/m32_uart_axi.v $(SOC_ROOT)/rtl/periph/m32_uart_tx_serial.v $(SOC_ROOT)/rtl/periph/m32_uart_rx_serial.v $(SOC_ROOT)/sim/tb/tb_m32_uart16550.v
GPIO_AXI_TB_SRCS := $(SOC_ROOT)/rtl/periph/m32_gpio_axi.v $(SOC_ROOT)/sim/tb/tb_m32_gpio_axi.v
AXI_BRAM_TB_SRCS := $(SOC_ROOT)/rtl/mem/m32_axi_bram.v $(SOC_ROOT)/sim/tb/tb_m32_axi_bram.v
CLINT_AXI_TB_SRCS := $(SOC_ROOT)/rtl/periph/m32_clint_axi.v $(SOC_ROOT)/sim/tb/tb_m32_clint_axi.v
PLIC_AXI_TB_SRCS := $(SOC_ROOT)/rtl/periph/m32_plic_axi.v $(SOC_ROOT)/sim/tb/tb_m32_plic_axi.v
AXI_ROM_TB_SRCS := $(SOC_ROOT)/rtl/mem/m32_axi_rom.v $(SOC_ROOT)/sim/tb/tb_m32_axi_rom.v
AXI_READ_ARB_TB_SRCS := $(SOC_ROOT)/rtl/axi/m32_axi_read_arbiter_2x1.v $(SOC_ROOT)/sim/tb/tb_m32_axi_read_arbiter_2x1.v
AXI_LSU_TB_SRCS := $(SOC_ROOT)/rtl/core/m32_lsu_axi_adapter.v $(SOC_ROOT)/rtl/mem/m32_axi_bram.v $(SOC_ROOT)/sim/tb/tb_m32_lsu_axi_adapter.v
AXI_2X1_PRIORITY_TB_SRCS := $(SOC_ROOT)/rtl/axi/m32_axi_interconnect_2x1.v $(SOC_ROOT)/rtl/mem/m32_axi_bram.v $(SOC_ROOT)/sim/tb/tb_m32_axi_interconnect_2x1_priority.v
AXI_SUBSYSTEM_TB_SRCS := $(SOC_ROOT)/rtl/axi/m32_axi_interconnect_2x1.v $(SOC_ROOT)/rtl/mem/m32_axi_bram.v $(SOC_ROOT)/rtl/periph/m32_uart16550.v $(SOC_ROOT)/rtl/periph/m32_uart_axi.v $(SOC_ROOT)/sim/tb/tb_m32_axi_subsystem.v
AXI_SUBSYSTEM_3X1_TB_SRCS := $(SOC_ROOT)/rtl/axi/m32_axi_interconnect_3x1.v $(SOC_ROOT)/rtl/mem/m32_axi_rom.v $(SOC_ROOT)/rtl/mem/m32_axi_bram.v $(SOC_ROOT)/rtl/periph/m32_uart16550.v $(SOC_ROOT)/rtl/periph/m32_uart_axi.v $(SOC_ROOT)/sim/tb/tb_m32_axi_subsystem_3x1.v
AXI_XBAR_DEMO_TB_SRCS := $(SOC_ROOT)/rtl/axi/gen/m32_axi_xbar_demo.v $(SOC_ROOT)/rtl/mem/m32_axi_rom.v $(SOC_ROOT)/rtl/mem/m32_axi_bram.v $(SOC_ROOT)/sim/tb/tb_m32_axi_xbar_demo.v
AXI_XBAR_GEN := $(SOC_ROOT)/scripts/m32_axi_xbar_gen.py
COMPLIANCE_EXTS := rv32i rv32m rv32c rv32zicsr rv32zifencei
COMPLIANCE_TEST_SRC := $(foreach ext,$(COMPLIANCE_EXTS),$(wildcard $(PROJECT_ROOT)/sw/compliance/$(ext)/*.S))
COMPLIANCE_TESTS := $(patsubst $(PROJECT_ROOT)/sw/compliance/%.S,%,$(COMPLIANCE_TEST_SRC))
COMPLIANCE_TEST_HEX := $(addprefix $(BUILD_DIR)/compliance/,$(addsuffix .hex,$(COMPLIANCE_TESTS)))
FW_TEST_SRC := $(wildcard $(PROJECT_ROOT)/sw/firmware/*.S)
FW_ALL := $(basename $(notdir $(FW_TEST_SRC)))
FW_TESTS := $(filter-out pynq_% boot_jump_itcm boot_jump_bram boot_jump_xip m32_crc_flash_boot_start,$(FW_ALL))
FW_DIRECT_TESTS := uart_hello
FW_AXI_TESTS := $(filter-out uart_irq_echo,$(FW_TESTS))
FW_TEST_HEX := $(addprefix $(BUILD_DIR)/sw/,$(addsuffix .hex,$(FW_TESTS)))
UART_IRQ_HEX := $(BUILD_DIR)/sw/uart_irq_echo.hex
BENCH_DIR := $(PROJECT_ROOT)/sw/benchmarks
DHRYSTONE_SRCS := $(BENCH_DIR)/m32_bench_start.S $(BENCH_DIR)/dhrystone_m32.c $(BENCH_DIR)/dhrystone_support.c $(BENCH_DIR)/dhrystone.c $(BENCH_DIR)/m32_runtime.c
DHRYSTONE_ELF := $(BUILD_DIR)/bench/dhrystone.elf
DHRYSTONE_TEXT_HEX := $(BUILD_DIR)/bench/dhrystone_text.hex
DHRYSTONE_DATA_HEX := $(BUILD_DIR)/bench/dhrystone_data.hex
DHRYSTONE_LD ?= $(BENCH_DIR)/m32_bench.ld
DHRYSTONE_TEXT_SECTIONS ?= .vector
DHRYSTONE_DATA_SECTIONS ?= .text .rodata .data
DHRYSTONE_TEXT_HEX_WORDS ?= 2048
DHRYSTONE_DATA_HEX_WORDS ?= 16384
DHRYSTONE_DIRECT_DATA_BASE_WORD ?= 0
DHRYSTONE_AXI_DATA_BASE_WORD ?= 2048
DHRYSTONE_FLASH_ELF := $(BUILD_DIR)/bench/dhrystone_flash.elf
DHRYSTONE_FLASH_BIN := $(BUILD_DIR)/bench/dhrystone_flash_image.bin
DHRYSTONE_FLASH_LD := $(BENCH_DIR)/m32_dhrystone_flash.ld
DHRYSTONE_FLASH_SRCS := $(BENCH_DIR)/dhrystone_m32.c $(BENCH_DIR)/dhrystone_support.c $(BENCH_DIR)/dhrystone.c $(BENCH_DIR)/m32_runtime.c
DHRYSTONE_FLASH_OFFSET ?= 0x00000000
DHRYSTONE_FLASH_BOOT_ELF := $(BUILD_DIR)/sw/pynq_dhrystone_flash_boot.elf
DHRYSTONE_FLASH_BOOT_HEX := $(BUILD_DIR)/sw/pynq_dhrystone_flash_boot.hex
DHRYSTONE_FLASH_BOOT_SRCS := $(PROJECT_ROOT)/sw/firmware/pynq_dhrystone_flash_boot_start.S $(PROJECT_ROOT)/sw/firmware/pynq_dhrystone_flash_boot.c
DHRYSTONE_FLASH_BOOT_LD := $(PROJECT_ROOT)/sw/firmware/pynq_flash_boot.ld
CRC_FLASH_BOOT_ELF := $(BUILD_DIR)/sw/m32_crc_flash_boot.elf
CRC_FLASH_BOOT_HEX := $(BUILD_DIR)/sw/m32_crc_flash_boot.hex
CRC_FLASH_BOOT_SRCS := $(PROJECT_ROOT)/sw/firmware/m32_crc_flash_boot_start.S $(PROJECT_ROOT)/sw/firmware/m32_crc_flash_boot.c
CRC_FLASH_BOOT_LD := $(PROJECT_ROOT)/sw/firmware/pynq_flash_boot.ld
DHRYSTONE_MIXED_LD := $(BENCH_DIR)/m32_dhrystone_vector_itcm_data_dtcm_text_bram.ld
DHRYSTONE_MIXED_ELF := $(BUILD_DIR)/bench/dhrystone_vector_itcm_data_dtcm_text_bram.elf
DHRYSTONE_MIXED_ITCM_HEX := $(BUILD_DIR)/bench/dhrystone_vector_itcm.hex
DHRYSTONE_MIXED_BRAM_HEX := $(BUILD_DIR)/bench/dhrystone_text_rodata_bram.hex
DHRYSTONE_MIXED_DTCM_HEX := $(BUILD_DIR)/bench/dhrystone_data_dtcm.hex
DHRYSTONE_MIXED_FLASH_BIN := $(BUILD_DIR)/bench/dhrystone_vector_itcm_data_dtcm_text_bram_flash_image.bin
DHRYSTONE_MIXED_BOOT_HEX := $(BUILD_DIR)/sw/boot_jump_itcm.hex
DHRYSTONE_ISR_LD := $(BENCH_DIR)/m32_dhrystone_isr_itcm_data_dtcm_rest_bram.ld
DHRYSTONE_ISR_SRCS := $(BENCH_DIR)/m32_bench_isr_start.S $(BENCH_DIR)/dhrystone_m32.c $(BENCH_DIR)/dhrystone_support.c $(BENCH_DIR)/dhrystone.c $(BENCH_DIR)/m32_runtime.c
DHRYSTONE_ISR_ELF := $(BUILD_DIR)/bench/dhrystone_isr_itcm_data_dtcm_rest_bram.elf
DHRYSTONE_ISR_ITCM_HEX := $(BUILD_DIR)/bench/dhrystone_isr_vector_itcm.hex
DHRYSTONE_ISR_DTCM_HEX := $(BUILD_DIR)/bench/dhrystone_isr_data_dtcm.hex
DHRYSTONE_ISR_BRAM_HEX := $(BUILD_DIR)/bench/dhrystone_isr_text_rodata_data_bram.hex
DHRYSTONE_ISR_FLASH_BIN := $(BUILD_DIR)/bench/dhrystone_isr_itcm_data_dtcm_rest_bram_flash_image.bin
FREERTOS_TICK_APP_DIR := $(PROJECT_ROOT)/sw/sdk/app/freertos_tick
FREERTOS_TICK_ELF := $(FREERTOS_TICK_APP_DIR)/freertos_tick.elf
FREERTOS_TICK_ITCM_HEX := $(BUILD_DIR)/bench/freertos_tick_vector_itcm.hex
FREERTOS_TICK_DTCM_HEX := $(BUILD_DIR)/bench/freertos_tick_dtcm.hex
FREERTOS_TICK_BRAM_HEX := $(BUILD_DIR)/bench/freertos_tick_text_rodata_data_bram.hex
FREERTOS_TICK_BOOT_HEX := $(BUILD_DIR)/sw/boot_jump_bram.hex
FREERTOS_DEMO_APP_DIR := $(PROJECT_ROOT)/sw/sdk/app/freertos_demo
FREERTOS_DEMO_ELF := $(FREERTOS_DEMO_APP_DIR)/freertos_demo.elf
FREERTOS_DEMO_FLASH_BIN := $(FREERTOS_DEMO_APP_DIR)/freertos_demo.bin
FREERTOS_DEMO_FLASH_BADCRC_BIN := $(FREERTOS_DEMO_APP_DIR)/freertos_demo_badcrc.bin
FREERTOS_DEMO_ITCM_HEX := $(BUILD_DIR)/bench/freertos_demo_vector_itcm.hex
FREERTOS_DEMO_DTCM_HEX := $(BUILD_DIR)/bench/freertos_demo_dtcm.hex
FREERTOS_DEMO_BRAM_HEX := $(BUILD_DIR)/bench/freertos_demo_text_rodata_data_bram.hex
FREERTOS_DEMO_BOOT_HEX := $(BUILD_DIR)/sw/boot_jump_bram.hex
COREMARK_APP_DIR := $(PROJECT_ROOT)/sw/sdk/app/coremark
COREMARK_ELF := $(COREMARK_APP_DIR)/coremark.elf
COREMARK_FLASH_BIN := $(COREMARK_APP_DIR)/coremark.bin
COREMARK_TCM_LD := $(COREMARK_APP_DIR)/m32_coremark_tcm.ld
COREMARK_TCM_ELF := $(COREMARK_APP_DIR)/coremark_tcm.elf
COREMARK_TCM_FLASH_BIN := $(COREMARK_APP_DIR)/coremark_tcm.bin
COREMARK_MIXED_LD := $(COREMARK_APP_DIR)/m32_coremark_itcm_bram.ld
COREMARK_MIXED_ELF := $(COREMARK_APP_DIR)/coremark_itcm_bram.elf
COREMARK_MIXED_FLASH_BIN := $(COREMARK_APP_DIR)/coremark_itcm_bram.bin
COREMARK_ITCM_HEX := $(BUILD_DIR)/bench/coremark_vector_itcm.hex
COREMARK_DTCM_HEX := $(BUILD_DIR)/bench/coremark_dtcm.hex
COREMARK_BRAM_HEX := $(BUILD_DIR)/bench/coremark_text_rodata_data_bram.hex
COREMARK_BOOT_HEX := $(BUILD_DIR)/sw/boot_jump_bram.hex
COREMARK_ITERATIONS ?=
COREMARK_SIM_ITERATIONS ?= 1
CRC_BOOT_STUB_ELF := $(BUILD_DIR)/sim/crc_boot_stub.elf
CRC_BOOT_FLASH_BIN := $(BUILD_DIR)/sim/crc_boot_stub_flash.bin
CRC_BOOT_FLASH_BADCRC_BIN := $(BUILD_DIR)/sim/crc_boot_stub_flash_badcrc.bin
CRC_BOOT_FLASH_HEX := $(BUILD_DIR)/sim/crc_boot_stub_flash.hex
CRC_BOOT_FLASH_BADCRC_HEX := $(BUILD_DIR)/sim/crc_boot_stub_flash_badcrc.hex
XIP_EXEC_BOOT_HEX := $(BUILD_DIR)/sw/boot_jump_xip.hex
XIP_EXEC_WORD_HEX := $(BUILD_DIR)/sim/xip_exec_words.hex
XIP_EXEC_FLASH_HEX := $(BUILD_DIR)/sim/xip_exec_flash.hex
FAULT_TEST_APP_DIR := $(PROJECT_ROOT)/sw/sdk/app/fault_test
FAULT_TEST_ELF := $(FAULT_TEST_APP_DIR)/fault_test.elf
FAULT_TEST_ITCM_HEX := $(BUILD_DIR)/bench/fault_test_vector_itcm.hex
FAULT_TEST_DTCM_HEX := $(BUILD_DIR)/bench/fault_test_dtcm.hex
FAULT_TEST_BRAM_HEX := $(BUILD_DIR)/bench/fault_test_text_rodata_data_bram.hex
FAULT_TEST_BOOT_HEX := $(BUILD_DIR)/sw/boot_jump_bram.hex
FREERTOS_FAULT_APP_DIR := $(PROJECT_ROOT)/sw/sdk/app/freertos_fault
FREERTOS_FAULT_ELF := $(FREERTOS_FAULT_APP_DIR)/freertos_fault.elf
FREERTOS_FAULT_ITCM_HEX := $(BUILD_DIR)/bench/freertos_fault_vector_itcm.hex
FREERTOS_FAULT_DTCM_HEX := $(BUILD_DIR)/bench/freertos_fault_dtcm.hex
FREERTOS_FAULT_BRAM_HEX := $(BUILD_DIR)/bench/freertos_fault_text_rodata_data_bram.hex
FREERTOS_FAULT_BOOT_HEX := $(BUILD_DIR)/sw/boot_jump_bram.hex
FPGA_FW ?= uart_hello
FPGA_ROM_INIT_HEX ?= $(BUILD_DIR)/sw/$(FPGA_FW).hex
ENABLE_DEBUG ?= 0
FW_MARCH := rv32im_zce_zicsr_zifencei

TOOLS_PATH := /home/jones/tools/verilator/v5.048/bin:/home/jones/tools/riscv/bin:/home/jones/tools/riscv/xpack-riscv-none-elf-gcc-15.2.0-1/bin:/home/jones/tools/riscv/xpack-riscv-none-elf-gcc-14.2.0-2/bin:/home/jones/.local/bin:/home/jones/.local/share/gem/ruby/3.0.0/bin:/tools/Xilinx/Vivado/2024.2/bin:$(PATH)
SOC_AXI_FW_MAX_CYCLES ?= 90
SOC_AXI_IRQ_FW_MAX_CYCLES ?= 1000
SOC_DIRECT_FW_MAX_CYCLES ?= 25
BENCH_TIMEOUT_CYCLES ?= 120000000
DHRY_RUNS ?= 500
PYNQ_Z2_BUILD_TCL := $(SOC_ROOT)/fpga/pynq_z2/build.tcl
PYNQ_Z2_PROGRAM_TCL := $(SOC_ROOT)/fpga/pynq_z2/program.tcl
PYNQ_Z2_UPDATE_ROM_TCL := $(SOC_ROOT)/fpga/pynq_z2/update_rom.tcl
PYNQ_Z2_BIT := $(BUILD_DIR)/fpga/pynq_z2/m32_pynq_z2.bit
PYNQ_Z2_UPDATED_BIT := $(BUILD_DIR)/fpga/pynq_z2/m32_pynq_z2_rom_update.bit
PYNQ_Z2_MMI := $(BUILD_DIR)/fpga/pynq_z2/m32_pynq_z2.mmi
PYNQ_Z2_ROM_MEM := $(BUILD_DIR)/fpga/pynq_z2/rom_update.mem
PYNQ_Z2_UPDATEMEM_PROC ?= soc/boot_rom
FLASH_PROGRAM_ELF := $(BUILD_DIR)/tools/m32_flash_program.elf
FLASH_PROGRAM_BIN := $(BUILD_DIR)/tools/m32_flash_program.bin
FLASH_PROGRAM_SRCS := $(PROJECT_ROOT)/sw/tools/m32_flash_program_start.S $(PROJECT_ROOT)/sw/tools/m32_flash_program.c
FLASH_PROGRAM_LD := $(PROJECT_ROOT)/sw/tools/m32_flash_program.ld
FLASH_BIN ?=
FLASH_OFFSET ?= 0x00100000
FLASH_CHUNK_SIZE ?= 0x8000
FLASH_OPENOCD_CFG ?= $(SOC_ROOT)/scripts/openocd_hs2_m32_riscv.cfg

.PHONY: FORCE help check-tools lint lint-debug fpga-pynq-z2-bit fpga-pynq-z2-debug-bit fpga-pynq-z2-update-rom fpga-pynq-z2-program fpga-flash-program fpga-dhrystone-flash-image fpga-dhrystone-flash-program fpga-dhrystone-flash-bit fpga-dhrystone-mixed-flash-image fpga-dhrystone-mixed-flash-program fpga-dhrystone-mixed-flash-bit fpga-dhrystone-isr-flash-image fpga-dhrystone-isr-flash-program fpga-dhrystone-isr-flash-debug-bit crc-flash-boot-hex test-crc32 check-arch-test arch-test-plan generate-arch-tests list-arch-test-elfs test-arch-generated test-arch-generated-icarus test-arch-generated-verilator list-core-tests list-compliance-tests test test-unit test-retire-trace test-spike-retire-prefix test-spike-lockstep test-spike-lockstep-csr test-spike-lockstep-mc test-tcm test-tcm-icarus test-tcm-verilator test-ifetch test-ifetch-icarus test-ifetch-verilator test-ifetch-prefetch test-ifetch-prefetch-icarus test-ifetch-prefetch-verilator test-ifetch-axi test-ifetch-axi-icarus test-ifetch-axi-verilator test-core-wait test-core-wait-icarus test-core-wait-verilator test-core-debug test-core-debug-icarus test-core-debug-verilator test-core-irq test-core-irq-icarus test-core-irq-verilator test-core test-core-icarus test-core-verilator test-csr test-csr-icarus test-csr-verilator test-m test-m-icarus test-m-verilator test-c test-c-icarus test-c-verilator test-compliance test-compliance-icarus test-compliance-verilator test-debug-dm test-debug-dm-icarus test-debug-dm-verilator test-soc-debug test-soc-debug-icarus test-soc-debug-verilator test-uart16550 test-uart16550-icarus test-uart16550-verilator test-gpio-axi test-gpio-axi-icarus test-gpio-axi-verilator test-clint-axi test-clint-axi-icarus test-clint-axi-verilator test-plic-axi test-plic-axi-icarus test-plic-axi-verilator test-axi test-axi-icarus test-axi-verilator gen-axi-xbar-demo check-axi-xbar-gen test-sw test-sw-icarus test-sw-verilator test-sw-vcd test-sw-axi test-sw-axi-icarus test-sw-axi-verilator test-uart-isr test-uart-isr-icarus test-uart-isr-verilator bench-dhrystone bench-dhrystone-icarus bench-dhrystone-verilator bench-dhrystone-axi-verilator bench-dhrystone-mixed-axi-verilator bench-dhrystone-isr-axi-verilator bench-freertos-tick-verilator bench-freertos-demo-verilator bench-coredump-baremetal-verilator bench-coredump-freertos-verilator bench-dhrystone-vcd regress clean
.PHONY: test-crc-boot-verilator test-crc-boot-icarus test-xip-exec-verilator test-xip-exec-icarus fpga-freertos-demo-flash-image fpga-freertos-demo-flash-badcrc-image fpga-freertos-demo-flash-program fpga-freertos-demo-flash-badcrc-program fpga-freertos-demo-flash-debug-bit fpga-coremark-flash-image fpga-coremark-flash-program fpga-coremark-tcm-flash-image fpga-coremark-tcm-flash-program fpga-coremark-itcm-bram-flash-image fpga-coremark-itcm-bram-flash-program bench-coremark-smoke-verilator

FORCE:

help:
	@echo "M32 SoC make targets:"
	@echo "  check-tools  - print required tool versions"
	@echo "  fpga-pynq-z2-bit - build the PYNQ-Z2 bitstream with Vivado; FPGA_FW selects Boot ROM firmware"
	@echo "  fpga-pynq-z2-debug-bit - build the PYNQ-Z2 bitstream with the JTAG debug module enabled"
	@echo "  fpga-pynq-z2-update-rom - patch Boot ROM contents into an existing PYNQ-Z2 bitstream"
	@echo "  fpga-pynq-z2-program - program the existing PYNQ-Z2 bitstream over JTAG"
	@echo "  fpga-flash-program - program PMOD SPI flash via JTAG; pass FLASH_BIN and FLASH_OFFSET"
	@echo "  fpga-dhrystone-flash-image - build Dhrystone SPI flash image and Boot ROM loader"
	@echo "  fpga-dhrystone-flash-program - program Dhrystone SPI flash image via JTAG"
	@echo "  fpga-dhrystone-flash-bit - build bitstream with Dhrystone flash Boot ROM loader"
	@echo "  crc-flash-boot-hex - build CRC-checking SPI flash Boot ROM loader"
	@echo "  test-crc-boot-verilator - boot a CRC v3 image through the SPI NOR XIP model with Verilator"
	@echo "  test-crc-boot-icarus - boot a CRC v3 image through the SPI NOR XIP model with Icarus"
	@echo "  test-xip-exec-verilator - execute a branch loop directly from SPI NOR XIP with Verilator"
	@echo "  test-xip-exec-icarus - execute a branch loop directly from SPI NOR XIP with Icarus"
	@echo "  test-crc32   - compare shared C CRC helper against Python zlib.crc32"
	@echo "  bench-dhrystone-mixed-axi-verilator - Dhrystone with .vector ITCM, .data/.bss DTCM, .text/.rodata BRAM"
	@echo "  fpga-dhrystone-mixed-flash-program - program that mixed Dhrystone SPI flash image"
	@echo "  fpga-dhrystone-isr-flash-image - build timer-ISR Dhrystone SPI flash image and Boot ROM loader"
	@echo "  fpga-dhrystone-isr-flash-program - program timer-ISR Dhrystone SPI flash image via JTAG"
	@echo "  fpga-dhrystone-isr-flash-debug-bit - build debug-enabled bitstream with Dhrystone flash Boot ROM loader"
	@echo "  fpga-freertos-demo-flash-image - build FreeRTOS demo CRC flash image and Boot ROM loader"
	@echo "  fpga-freertos-demo-flash-badcrc-image - build FreeRTOS demo negative CRC flash image"
	@echo "  fpga-freertos-demo-flash-program - program FreeRTOS demo SPI flash image via JTAG"
	@echo "  fpga-freertos-demo-flash-badcrc-program - program FreeRTOS demo negative CRC flash image via JTAG"
	@echo "  fpga-freertos-demo-flash-debug-bit - build debug-enabled bitstream with CRC Boot ROM loader"
	@echo "  fpga-coremark-flash-image - build CoreMark CRC flash image and Boot ROM loader"
	@echo "  fpga-coremark-flash-program - program CoreMark SPI flash image via JTAG"
	@echo "  fpga-coremark-tcm-flash-image - build CoreMark TCM-resident CRC flash image and Boot ROM loader"
	@echo "  fpga-coremark-tcm-flash-program - program CoreMark TCM-resident SPI flash image via JTAG"
	@echo "  fpga-coremark-itcm-bram-flash-image - build CoreMark mixed-layout (.text ITCM, data BRAM) CRC flash image"
	@echo "  fpga-coremark-itcm-bram-flash-program - program CoreMark mixed-layout SPI flash image via JTAG"
	@echo "  bench-coremark-smoke-verilator - run CoreMark validation smoke in the AXI SoC sim"
	@echo "  bench-dhrystone-isr-axi-verilator - Dhrystone with timer ISR in ITCM, ISR data in DTCM, rest in BRAM"
	@echo "  bench-freertos-tick-verilator - FreeRTOS CLINT tick smoke with SDK app in BRAM"
	@echo "  bench-freertos-demo-verilator - FreeRTOS PLIC UART RX queue/preemption demo"
	@echo "  bench-coredump-baremetal-verilator - SDK bare-metal illegal instruction core dump smoke"
	@echo "  bench-coredump-freertos-verilator - FreeRTOS illegal instruction exception dump smoke"
	@echo "  check-arch-test - verify official riscv-arch-test submodule is present"
	@echo "  arch-test-plan - print official ACT4 build plan for M32"
	@echo "  generate-arch-tests - generate official ACT4 ELFs in soc/build"
	@echo "  list-arch-test-elfs - list generated official ACT4 ELFs, if any"
	@echo "  test-arch-generated - run generated official ACT4 ELFs with both simulators"
	@echo "  lint         - run Verilator lint when RTL files exist"
	@echo "  lint-debug   - run Verilator lint for m32_soc_axi_top with ENABLE_DEBUG=1"
	@echo "  list-core-tests - list discovered core regression tests"
	@echo "  list-compliance-tests - list discovered compliance-style tests"
	@echo "  test         - alias for test-unit"
	@echo "  test-unit    - run unit tests when testbenches exist"
	@echo "  test-retire-trace - compare parsed Icarus and Verilator core retire traces"
	@echo "  test-spike-retire-prefix - compare an M32 retire prefix against Spike"
	@echo "  test-spike-lockstep - compare local core tests against Spike retire commits"
	@echo "  test-spike-lockstep-mc - compare RV32M/RV32C tests against Spike"
	@echo "  test-ifetch  - run instruction fetch buffer tests with both simulators"
	@echo "  test-ifetch-prefetch - run instruction prefetch buffer tests with both simulators"
	@echo "  test-ifetch-axi - run instruction fetch AXI adapter tests with both simulators"
	@echo "  test-tcm    - run core-local TCM tests with both simulators"
	@echo "  test-core-wait - run core instruction hold wait-state test with both simulators"
	@echo "  test-core-debug - run core debug halt/step tests with both simulators"
	@echo "  test-core-irq - run core external interrupt tests with both simulators"
	@echo "  test-core    - run core tests when implemented"
	@echo "  test-core-icarus    - run core tests with Icarus Verilog"
	@echo "  test-core-verilator - run core tests with Verilator"
	@echo "  test-csr     - run machine CSR/trap-entry tests with both simulators"
	@echo "  test-m       - run RV32M tests with both simulators"
	@echo "  test-c       - run RV32C tests with both simulators"
	@echo "  test-compliance     - run compliance-style tests with both simulators"
	@echo "  test-gpio-axi - run GPIO AXI4-Lite tests with both simulators"
	@echo "  test-clint-axi - run CLINT AXI4-Lite tests with both simulators"
	@echo "  test-plic-axi - run PLIC AXI4-Lite tests with both simulators"
	@echo "  test-soc-debug - run SoC JTAG DTM/Debug Module integration tests with both simulators"
	@echo "  test-uart16550 - run 16550 UART register/FIFO tests with both simulators"
	@echo "  test-axi     - run AXI tests with both simulators"
	@echo "  test-axi-icarus    - run AXI tests with Icarus Verilog"
	@echo "  test-axi-verilator - run AXI tests with Verilator"
	@echo "  gen-axi-xbar-demo  - regenerate the demo partial crossbar from YAML"
	@echo "  check-axi-xbar-gen - verify the checked-in crossbar matches its YAML"
	@echo "  test-sw      - run SoC firmware smoke tests with both simulators"
	@echo "  test-sw-icarus    - run SoC firmware smoke tests with Icarus Verilog"
	@echo "  test-sw-verilator - run SoC firmware smoke tests with Verilator"
	@echo "  test-sw-vcd  - run direct SoC uart_hello and write build/waves/uart_hello.vcd"
	@echo "  test-sw-axi  - run AXI-backed SoC firmware smoke tests with both simulators"
	@echo "  test-uart-isr - run interrupt-driven 16550 RX echo firmware with both simulators"
	@echo "  bench-dhrystone - run Dhrystone from ITCM with data/bss in DTCM"
	@echo "  bench-dhrystone-axi-verilator - run Dhrystone from Boot ROM with data/bss/rodata in AXI BRAM"
	@echo "  bench-dhrystone-vcd - run one Dhrystone iteration with Verilator VCD"
	@echo "  regress      - run full regression when implemented"
	@echo "  clean        - remove generated build outputs"

check-tools:
	@PATH="$(TOOLS_PATH)" bash scripts/check_tools.sh

check-arch-test:
	@if [ ! -f "$(RISCV_ARCH_TEST_DIR)/README.md" ]; then \
		echo "Missing official riscv-arch-test submodule at $(RISCV_ARCH_TEST_DIR)"; \
		echo "Run: git submodule update --init --recursive"; \
		exit 1; \
	fi
	@echo "Found official riscv-arch-test submodule:"
	@git -C "$(RISCV_ARCH_TEST_DIR)" rev-parse --short=12 HEAD
	@for file in test_config.yaml m32-rv32i.yaml rvmodel_macros.h link.ld sail.json; do \
		if [ ! -f "$(M32_ARCH_TEST_CONFIG_DIR)/$$file" ]; then \
			echo "Missing M32 ACT4 config file: $(M32_ARCH_TEST_CONFIG_DIR)/$$file"; \
			exit 1; \
		fi; \
	done
	@echo "Found M32 ACT4 config draft: $(M32_ARCH_TEST_CONFIG)"
	@echo "Note: ACT4 generation/run flow is documented in soc/docs/riscv_arch_test.md."

arch-test-plan: check-arch-test
	@echo "Official ACT4 generation command draft:"
	@echo "  cp -a $(RISCV_ARCH_TEST_DIR) $(M32_ARCH_TEST_WORK_SRC)"
	@echo "  cd $(M32_ARCH_TEST_WORK_SRC)"
	@echo "  CONFIG_FILES=$(M32_ARCH_TEST_CONFIG) \\"
	@echo "  WORKDIR=$(BUILD_DIR)/riscv-arch-test \\"
	@echo "  EXTENSIONS=$(M32_ARCH_TEST_EXTENSIONS) \\"
	@echo "  EXCLUDE_EXTENSIONS=$(M32_ARCH_TEST_EXCLUDE_EXTENSIONS) \\"
	@echo "  make --jobs"
	@echo "Use test-arch-generated after ELFs are generated."

generate-arch-tests: check-arch-test
	@rm -rf "$(M32_ARCH_TEST_WORK_SRC)"
	@mkdir -p "$(dir $(M32_ARCH_TEST_WORK_SRC))"
	@cp -a "$(RISCV_ARCH_TEST_DIR)" "$(M32_ARCH_TEST_WORK_SRC)"
	@PATH="$(TOOLS_PATH)" mise trust "$(M32_ARCH_TEST_WORK_SRC)/.mise.toml"
	@cd "$(M32_ARCH_TEST_WORK_SRC)" && PATH="$(TOOLS_PATH)" \
		CONFIG_FILES="$(M32_ARCH_TEST_CONFIG)" \
		WORKDIR="$(BUILD_DIR)/riscv-arch-test" \
		EXTENSIONS="$(M32_ARCH_TEST_EXTENSIONS)" \
		EXCLUDE_EXTENSIONS="$(M32_ARCH_TEST_EXCLUDE_EXTENSIONS)" \
		$(MAKE) --jobs

list-arch-test-elfs:
	@if [ ! -d "$(M32_ARCH_TEST_ELF_DIR)" ]; then \
		echo "No generated ACT4 ELF directory: $(M32_ARCH_TEST_ELF_DIR)"; \
		exit 1; \
	fi
	@find "$(M32_ARCH_TEST_ELF_DIR)" -type f -name '*.elf' -print | sort

lint:
	@if ! grep -Eq '^[[:space:]]*[^#[:space:]]' "$(RTL_FILELIST)"; then \
		echo "No RTL sources listed in $(RTL_FILELIST); lint skipped for Milestone 0."; \
	else \
		PATH="$(TOOLS_PATH)" verilator --lint-only -Wall --top-module m32_soc_top -f "$(RTL_FILELIST)"; \
	fi

lint-debug:
	@if ! grep -Eq '^[[:space:]]*[^#[:space:]]' "$(RTL_FILELIST)"; then \
		echo "No RTL sources listed in $(RTL_FILELIST); lint skipped for Milestone 0."; \
	else \
		PATH="$(TOOLS_PATH)" verilator --lint-only -Wall -Wno-UNUSEDSIGNAL --top-module m32_soc_axi_top -GENABLE_DEBUG=1 -f "$(RTL_FILELIST)"; \
	fi

fpga-pynq-z2-bit: $(FPGA_ROM_INIT_HEX)
	@cd "$(SOC_ROOT)" && \
		M32_PYNQ_Z2_ROM_INIT_HEX="$(FPGA_ROM_INIT_HEX)" \
		M32_PYNQ_Z2_ENABLE_DEBUG="$(M32_PYNQ_Z2_ENABLE_DEBUG)" \
		PATH="$(TOOLS_PATH)" vivado -mode batch -source "$(PYNQ_Z2_BUILD_TCL)"

fpga-pynq-z2-debug-bit:
	@$(MAKE) fpga-pynq-z2-bit M32_PYNQ_Z2_ENABLE_DEBUG=1

$(PYNQ_Z2_ROM_MEM): $(FPGA_ROM_INIT_HEX)
	@mkdir -p "$(dir $@)"
	@cp "$<" "$@"

fpga-pynq-z2-update-rom: $(PYNQ_Z2_ROM_MEM)
	@if [ ! -f "$(PYNQ_Z2_BIT)" ]; then \
		echo "Missing base bitstream: $(PYNQ_Z2_BIT)"; \
		echo "Run: make -C soc fpga-pynq-z2-bit FPGA_FW=$(FPGA_FW)"; \
		exit 1; \
	fi
	@if [ ! -f "$(PYNQ_Z2_MMI)" ]; then \
		echo "Missing memory info file: $(PYNQ_Z2_MMI)"; \
		echo "The current inferred Boot ROM does not emit m32_pynq_z2.mmi;"; \
		echo "move it to an XPM/described memory before using this fast patch target."; \
		exit 1; \
	fi
	@cd "$(SOC_ROOT)" && \
		M32_PYNQ_Z2_MEMINFO="$(PYNQ_Z2_MMI)" \
		M32_PYNQ_Z2_DATA="$(PYNQ_Z2_ROM_MEM)" \
		M32_PYNQ_Z2_BIT_IN="$(PYNQ_Z2_BIT)" \
		M32_PYNQ_Z2_BIT_OUT="$(PYNQ_Z2_UPDATED_BIT)" \
		M32_PYNQ_Z2_PROC="$(PYNQ_Z2_UPDATEMEM_PROC)" \
		PATH="$(TOOLS_PATH)" vivado -mode batch -source "$(PYNQ_Z2_UPDATE_ROM_TCL)"

fpga-pynq-z2-program:
	@if [ ! -f "$(PYNQ_Z2_BIT)" ]; then \
		$(MAKE) fpga-pynq-z2-bit; \
	fi
	@cd "$(SOC_ROOT)" && \
		M32_PYNQ_Z2_BIT="$(PYNQ_Z2_BIT)" \
		PATH="$(TOOLS_PATH)" vivado -mode batch -source "$(PYNQ_Z2_PROGRAM_TCL)"

$(FLASH_PROGRAM_ELF): $(FLASH_PROGRAM_SRCS) $(FLASH_PROGRAM_LD)
	@mkdir -p "$(dir $@)"
	@PATH="$(TOOLS_PATH)" riscv-none-elf-gcc \
		-march=$(FW_MARCH) -mabi=ilp32 -Os \
		-ffreestanding -fno-builtin -nostdlib -nostartfiles \
		-Wl,-T"$(FLASH_PROGRAM_LD)" -Wl,--no-relax \
		-o "$@" $(FLASH_PROGRAM_SRCS)

$(FLASH_PROGRAM_BIN): $(FLASH_PROGRAM_ELF)
	@PATH="$(TOOLS_PATH)" riscv-none-elf-objcopy -O binary "$<" "$@"

fpga-flash-program: $(FLASH_PROGRAM_BIN)
	@if [ -z "$(FLASH_BIN)" ]; then \
		echo "Usage: make -C soc fpga-flash-program FLASH_BIN=path/to/image.bin FLASH_OFFSET=0x00100000"; \
		exit 1; \
	fi
	@if [ ! -f "$(FLASH_BIN)" ]; then \
		echo "Missing FLASH_BIN: $(FLASH_BIN)"; \
		exit 1; \
	fi
	@cd "$(PROJECT_ROOT)" && PATH="$(TOOLS_PATH)" python3 "$(SOC_ROOT)/scripts/m32_flash_program.py" \
		--openocd-cfg "$(FLASH_OPENOCD_CFG)" \
		--programmer "$(FLASH_PROGRAM_BIN)" \
		--bin "$(FLASH_BIN)" \
		--offset "$(FLASH_OFFSET)" \
		--chunk-size "$(FLASH_CHUNK_SIZE)"

list-core-tests:
	@echo "Core pass tests:"
	@for test in $(CORE_PASS_TESTS); do echo "  $$test"; done
	@echo "Core expected-trap tests:"
	@for test in $(CORE_TRAP_TESTS); do echo "  $$test"; done
	@echo "Core CSR/trap-handler tests:"
	@for test in $(CORE_CSR_TESTS); do echo "  $$test"; done
	@echo "Core RV32M tests:"
	@for test in $(CORE_M_TESTS); do echo "  $$test"; done
	@echo "Core RV32C tests:"
	@for test in $(CORE_C_TESTS); do echo "  $$test"; done

list-compliance-tests:
	@echo "Compliance-style tests:"
	@for test in $(COMPLIANCE_TESTS); do echo "  $$test"; done

test: test-unit

test-unit:
	@$(MAKE) test-retire-trace test-spike-retire-prefix test-spike-lockstep test-spike-lockstep-csr test-spike-lockstep-mc test-tcm test-ifetch test-ifetch-prefetch test-ifetch-axi test-core-wait test-core-debug test-core-irq test-core test-csr test-m test-c

test-retire-trace: $(BUILD_DIR)/tests/core_smoke.hex $(BUILD_DIR)/tests/core_trap_ecall.hex $(BUILD_DIR)/tb_m32_core_smoke.vvp $(BUILD_DIR)/verilator/Vtb_m32_core_smoke
	@mkdir -p "$(BUILD_DIR)/retire_trace"
	@hex="$(BUILD_DIR)/tests/core_smoke.hex"; \
	hex_words=$$(wc -l < "$$hex"); \
	echo "Icarus retire trace: core_smoke"; \
	cd "$(SOC_ROOT)" && PATH="$(TOOLS_PATH)" vvp "$(BUILD_DIR)/tb_m32_core_smoke.vvp" \
		+test=core_smoke +hex="$$hex" +hex_words=$$hex_words \
		+retire_trace="$(BUILD_DIR)/retire_trace/core_smoke.icarus.trace"; \
	echo "Verilator retire trace: core_smoke"; \
	cd "$(SOC_ROOT)" && "$(BUILD_DIR)/verilator/Vtb_m32_core_smoke" \
		+test=core_smoke +hex="$$hex" +hex_words=$$hex_words \
		+retire_trace="$(BUILD_DIR)/retire_trace/core_smoke.verilator.trace"; \
	python3 "$(SOC_ROOT)/scripts/compare_retire_traces.py" \
		"$(BUILD_DIR)/retire_trace/core_smoke.icarus.trace" \
		"$(BUILD_DIR)/retire_trace/core_smoke.verilator.trace"; \
	hex="$(BUILD_DIR)/tests/core_trap_ecall.hex"; \
	hex_words=$$(wc -l < "$$hex"); \
	echo "Icarus retire trace: core_trap_ecall"; \
	cd "$(SOC_ROOT)" && PATH="$(TOOLS_PATH)" vvp "$(BUILD_DIR)/tb_m32_core_smoke.vvp" \
		+test=core_trap_ecall +hex="$$hex" +hex_words=$$hex_words \
		+expect_trap=1 +expect_trap_cause=11 \
		+retire_trace="$(BUILD_DIR)/retire_trace/core_trap_ecall.icarus.trace"; \
	echo "Verilator retire trace: core_trap_ecall"; \
	cd "$(SOC_ROOT)" && "$(BUILD_DIR)/verilator/Vtb_m32_core_smoke" \
		+test=core_trap_ecall +hex="$$hex" +hex_words=$$hex_words \
		+expect_trap=1 +expect_trap_cause=11 \
		+retire_trace="$(BUILD_DIR)/retire_trace/core_trap_ecall.verilator.trace"; \
	python3 "$(SOC_ROOT)/scripts/compare_retire_traces.py" \
		"$(BUILD_DIR)/retire_trace/core_trap_ecall.icarus.trace" \
		"$(BUILD_DIR)/retire_trace/core_trap_ecall.verilator.trace"

test-spike-retire-prefix: $(BUILD_DIR)/tests/$(SPIKE_PREFIX_TEST).hex $(BUILD_DIR)/tb_m32_core_smoke.vvp $(SPIKE_REF_LD)
	@mkdir -p "$(BUILD_DIR)/retire_trace" "$(BUILD_DIR)/spike"
	@hex="$(BUILD_DIR)/tests/$(SPIKE_PREFIX_TEST).hex"; \
	hex_words=$$(wc -l < "$$hex"); \
	echo "Icarus retire trace: $(SPIKE_PREFIX_TEST)"; \
	cd "$(SOC_ROOT)" && PATH="$(TOOLS_PATH)" vvp "$(BUILD_DIR)/tb_m32_core_smoke.vvp" \
		+test=$(SPIKE_PREFIX_TEST) +hex="$$hex" +hex_words=$$hex_words \
		+retire_trace="$(BUILD_DIR)/retire_trace/$(SPIKE_PREFIX_TEST).icarus.trace"; \
	echo "Spike retire prefix: $(SPIKE_PREFIX_TEST)"; \
	PATH="$(TOOLS_PATH)" riscv-none-elf-gcc -x assembler-with-cpp \
		-march=rv32i_zifencei -mabi=ilp32 -nostdlib -nostartfiles \
		-Wl,-T,"$(SPIKE_REF_LD)" -Wl,--no-relax \
		-o "$(BUILD_DIR)/spike/$(SPIKE_PREFIX_TEST).elf" \
		"$(PROJECT_ROOT)/sw/tests/$(SPIKE_PREFIX_TEST).S"; \
	cd "$(SOC_ROOT)" && PATH="$(TOOLS_PATH)" spike --isa=RV32I_Zicsr_Zifencei --priv=m \
		-m$(SPIKE_TEXT_BASE):0x20000,0x10001000:0x1000 --pc=$(SPIKE_TEXT_BASE) \
		--log-commits -l --instructions=$(SPIKE_PREFIX_COUNT) \
		"$(BUILD_DIR)/spike/$(SPIKE_PREFIX_TEST).elf" \
		> "$(BUILD_DIR)/spike/$(SPIKE_PREFIX_TEST).log" 2>&1; \
	python3 "$(SOC_ROOT)/scripts/compare_spike_prefix.py" \
		--m32-trace "$(BUILD_DIR)/retire_trace/$(SPIKE_PREFIX_TEST).icarus.trace" \
		--spike-log "$(BUILD_DIR)/spike/$(SPIKE_PREFIX_TEST).log" \
		--count $(SPIKE_PREFIX_COUNT)

test-spike-lockstep: $(CORE_TEST_HEX) $(BUILD_DIR)/tb_m32_core_smoke.vvp $(SPIKE_REF_LD)
	@mkdir -p "$(BUILD_DIR)/retire_trace/lockstep" "$(BUILD_DIR)/spike/lockstep"
	@set -e; \
	for test in $(CORE_TESTS); do \
		hex="$(BUILD_DIR)/tests/$$test.hex"; \
		hex_words=$$(wc -l < "$$hex"); \
		trace="$(BUILD_DIR)/retire_trace/lockstep/$$test.icarus.trace"; \
		spike_elf="$(BUILD_DIR)/spike/lockstep/$$test.elf"; \
		spike_log="$(BUILD_DIR)/spike/lockstep/$$test.log"; \
		expect_args=""; \
		case "$$test" in \
			core_trap_instr_misaligned_*) expect_args="+expect_trap=1 +expect_trap_cause=0" ;; \
			core_trap_illegal|core_trap_csr_*) expect_args="+expect_trap=1 +expect_trap_cause=2" ;; \
			core_trap_ebreak) expect_args="+expect_trap=1 +expect_trap_cause=3" ;; \
			core_trap_misaligned_load|core_trap_misaligned_halfword) expect_args="+expect_trap=1 +expect_trap_cause=4" ;; \
			core_trap_misaligned_store*) expect_args="+expect_trap=1 +expect_trap_cause=6" ;; \
			core_trap_ecall) expect_args="+expect_trap=1 +expect_trap_cause=11" ;; \
		esac; \
		echo "Spike lockstep: $$test"; \
		cd "$(SOC_ROOT)" && PATH="$(TOOLS_PATH)" vvp "$(BUILD_DIR)/tb_m32_core_smoke.vvp" \
			+test=$$test +hex="$$hex" +hex_words=$$hex_words $$expect_args \
			+retire_trace="$$trace"; \
		PATH="$(TOOLS_PATH)" riscv-none-elf-gcc -x assembler-with-cpp \
			-march=rv32i_zifencei -mabi=ilp32 -nostdlib -nostartfiles \
			-Wl,-T,"$(SPIKE_REF_LD)" -Wl,--no-relax \
			-o "$$spike_elf" "$(PROJECT_ROOT)/sw/tests/$$test.S"; \
		trace_records=$$(wc -l < "$$trace"); \
		cd "$(SOC_ROOT)" && PATH="$(TOOLS_PATH)" spike --isa=RV32I_Zicsr_Zifencei --priv=m \
			-m$(SPIKE_TEXT_BASE):0x100000,0x10001000:0x1000 --pc=$(SPIKE_TEXT_BASE) \
			--log-commits -l --instructions=$$trace_records \
			"$$spike_elf" > "$$spike_log" 2>&1; \
		python3 "$(SOC_ROOT)/scripts/compare_spike_lockstep.py" \
			--m32-trace "$$trace" \
			--spike-log "$$spike_log" \
			--stop-at-store 0x10001010; \
	done

test-spike-lockstep-csr: $(CORE_CSR_HEX) $(BUILD_DIR)/tb_m32_core_csr.vvp $(SPIKE_REF_LD)
	@mkdir -p "$(BUILD_DIR)/retire_trace/lockstep-csr" "$(BUILD_DIR)/spike/lockstep-csr"
	@set -e; \
	for test in $(CORE_CSR_LOCKSTEP_TESTS); do \
		hex="$(BUILD_DIR)/tests/$$test.hex"; \
		hex_words=$$(wc -l < "$$hex"); \
		trace="$(BUILD_DIR)/retire_trace/lockstep-csr/$$test.icarus.trace"; \
		spike_elf="$(BUILD_DIR)/spike/lockstep-csr/$$test.elf"; \
		spike_log="$(BUILD_DIR)/spike/lockstep-csr/$$test.log"; \
		echo "Spike CSR lockstep: $$test"; \
		cd "$(SOC_ROOT)" && PATH="$(TOOLS_PATH)" vvp "$(BUILD_DIR)/tb_m32_core_csr.vvp" \
			+test=$$test +hex="$$hex" +hex_words=$$hex_words \
			+retire_trace="$$trace"; \
		PATH="$(TOOLS_PATH)" riscv-none-elf-gcc -x assembler-with-cpp \
			-march=rv32im_zicsr_zifencei -mabi=ilp32 -nostdlib -nostartfiles \
			-Wl,-T,"$(SPIKE_REF_LD)" -Wl,--no-relax \
			-o "$$spike_elf" "$(PROJECT_ROOT)/sw/tests/$$test.S"; \
		trace_records=$$(wc -l < "$$trace"); \
		cd "$(SOC_ROOT)" && PATH="$(TOOLS_PATH)" spike --isa=RV32IM_Zicsr_Zifencei --priv=m \
			-m$(SPIKE_TEXT_BASE):0x100000,0x10001000:0x1000 --pc=$(SPIKE_TEXT_BASE) \
			--log-commits -l --instructions=$$trace_records \
			"$$spike_elf" > "$$spike_log" 2>&1; \
		python3 "$(SOC_ROOT)/scripts/compare_spike_lockstep.py" \
			--m32-trace "$$trace" \
			--spike-log "$$spike_log" \
			--stop-at-store 0x10001010; \
	done

test-spike-lockstep-mc: $(CORE_M_HEX) $(CORE_C_HEX) $(CORE_C_TRAP_HEX) $(BUILD_DIR)/tb_m32_core_smoke.vvp $(BUILD_DIR)/tb_m32_core_c.vvp $(SPIKE_REF_LD)
	@mkdir -p "$(BUILD_DIR)/retire_trace/lockstep" "$(BUILD_DIR)/spike/lockstep"
	@set -e; \
	for test in $(CORE_M_TESTS); do \
		hex="$(BUILD_DIR)/tests/$$test.hex"; \
		hex_words=$$(wc -l < "$$hex"); \
		trace="$(BUILD_DIR)/retire_trace/lockstep/$$test.icarus.trace"; \
		spike_elf="$(BUILD_DIR)/spike/lockstep/$$test.elf"; \
		spike_log="$(BUILD_DIR)/spike/lockstep/$$test.log"; \
		echo "Spike lockstep RV32M: $$test"; \
		cd "$(SOC_ROOT)" && PATH="$(TOOLS_PATH)" vvp "$(BUILD_DIR)/tb_m32_core_smoke.vvp" \
			+test=$$test +hex="$$hex" +hex_words=$$hex_words \
			+retire_trace="$$trace"; \
		PATH="$(TOOLS_PATH)" riscv-none-elf-gcc -x assembler-with-cpp \
			-march=rv32im_zicsr_zifencei -mabi=ilp32 -nostdlib -nostartfiles \
			-Wl,-T,"$(SPIKE_REF_LD)" -Wl,--no-relax \
			-o "$$spike_elf" "$(PROJECT_ROOT)/sw/tests/$$test.S"; \
		trace_records=$$(wc -l < "$$trace"); \
		cd "$(SOC_ROOT)" && PATH="$(TOOLS_PATH)" spike --isa=RV32IM_Zicsr_Zifencei --priv=m \
			-m$(SPIKE_TEXT_BASE):0x100000,0x10001000:0x1000 --pc=$(SPIKE_TEXT_BASE) \
			--log-commits -l --instructions=$$trace_records \
			"$$spike_elf" > "$$spike_log" 2>&1; \
		python3 "$(SOC_ROOT)/scripts/compare_spike_lockstep.py" \
			--m32-trace "$$trace" \
			--spike-log "$$spike_log" \
			--stop-at-store 0x10001010; \
	done; \
	for test in $(CORE_C_TESTS); do \
		hex="$(BUILD_DIR)/tests/$$test.hex"; \
		hex_words=$$(wc -l < "$$hex"); \
		trace="$(BUILD_DIR)/retire_trace/lockstep/$$test.icarus.trace"; \
		spike_elf="$(BUILD_DIR)/spike/lockstep/$$test.elf"; \
		spike_log="$(BUILD_DIR)/spike/lockstep/$$test.log"; \
		echo "Spike lockstep RV32C: $$test"; \
		cd "$(SOC_ROOT)" && PATH="$(TOOLS_PATH)" vvp "$(BUILD_DIR)/tb_m32_core_c.vvp" \
			+test=$$test +hex="$$hex" +hex_words=$$hex_words \
			+retire_trace="$$trace"; \
		PATH="$(TOOLS_PATH)" riscv-none-elf-gcc -x assembler-with-cpp \
			-march=rv32im_zicsr_zifencei -mabi=ilp32 -nostdlib -nostartfiles \
			-Wl,-T,"$(SPIKE_REF_LD)" -Wl,--no-relax \
			-o "$$spike_elf" "$(PROJECT_ROOT)/sw/tests/$$test.S"; \
		trace_records=$$(wc -l < "$$trace"); \
		cd "$(SOC_ROOT)" && PATH="$(TOOLS_PATH)" spike --isa=RV32IMC_Zbb_Zcb_Zcmp_Zcmt_Zicsr_Zifencei --priv=m \
			-m$(SPIKE_TEXT_BASE):0x100000,0x10001000:0x1000 --pc=$(SPIKE_TEXT_BASE) \
			--log-commits -l --instructions=$$trace_records \
			"$$spike_elf" > "$$spike_log" 2>&1; \
		python3 "$(SOC_ROOT)/scripts/compare_spike_lockstep.py" \
			--m32-trace "$$trace" \
			--spike-log "$$spike_log" \
			--stop-at-store 0x10001010; \
	done; \
	for test in $(CORE_C_TRAP_TESTS); do \
		hex="$(BUILD_DIR)/tests/$$test.hex"; \
		hex_words=$$(wc -l < "$$hex"); \
		case "$$test" in \
			core_c_trap_ebreak) cause=3 ;; \
			*) cause=2 ;; \
		esac; \
		trace="$(BUILD_DIR)/retire_trace/lockstep/$$test.icarus.trace"; \
		spike_elf="$(BUILD_DIR)/spike/lockstep/$$test.elf"; \
		spike_log="$(BUILD_DIR)/spike/lockstep/$$test.log"; \
		echo "Spike lockstep RV32C trap: $$test"; \
		cd "$(SOC_ROOT)" && PATH="$(TOOLS_PATH)" vvp "$(BUILD_DIR)/tb_m32_core_c.vvp" \
			+test=$$test +hex="$$hex" +hex_words=$$hex_words \
			+expect_trap=1 +expect_trap_cause=$$cause \
			+retire_trace="$$trace"; \
		PATH="$(TOOLS_PATH)" riscv-none-elf-gcc -x assembler-with-cpp \
			-march=rv32im_zicsr_zifencei -mabi=ilp32 -nostdlib -nostartfiles \
			-Wl,-T,"$(SPIKE_REF_LD)" -Wl,--no-relax \
			-o "$$spike_elf" "$(PROJECT_ROOT)/sw/tests/$$test.S"; \
		trace_records=$$(wc -l < "$$trace"); \
		cd "$(SOC_ROOT)" && PATH="$(TOOLS_PATH)" spike --isa=RV32IMC_Zicsr_Zifencei --priv=m \
			-m$(SPIKE_TEXT_BASE):0x100000,0x10001000:0x1000 --pc=$(SPIKE_TEXT_BASE) \
			--log-commits -l --instructions=$$trace_records \
			"$$spike_elf" > "$$spike_log" 2>&1; \
		python3 "$(SOC_ROOT)/scripts/compare_spike_lockstep.py" \
			--m32-trace "$$trace" \
			--spike-log "$$spike_log" \
			--stop-at-store 0x10001010; \
	done

test-tcm: test-tcm-icarus test-tcm-verilator

test-tcm-icarus: $(BUILD_DIR)/tb_m32_tcm.vvp
	@cd "$(SOC_ROOT)" && PATH="$(TOOLS_PATH)" vvp "$(BUILD_DIR)/tb_m32_tcm.vvp"

test-tcm-verilator: $(BUILD_DIR)/verilator_tcm/Vtb_m32_tcm
	@cd "$(SOC_ROOT)" && "$(BUILD_DIR)/verilator_tcm/Vtb_m32_tcm"

test-ifetch: test-ifetch-icarus test-ifetch-verilator

test-ifetch-icarus: $(BUILD_DIR)/tb_m32_ifetch_buffer.vvp
	@cd "$(SOC_ROOT)" && PATH="$(TOOLS_PATH)" vvp "$(BUILD_DIR)/tb_m32_ifetch_buffer.vvp"

test-ifetch-verilator: $(BUILD_DIR)/verilator_ifetch/Vtb_m32_ifetch_buffer
	@cd "$(SOC_ROOT)" && "$(BUILD_DIR)/verilator_ifetch/Vtb_m32_ifetch_buffer"

test-ifetch-prefetch: test-ifetch-prefetch-icarus test-ifetch-prefetch-verilator

test-ifetch-prefetch-icarus: $(BUILD_DIR)/tb_m32_ifetch_prefetch_buffer.vvp
	@cd "$(SOC_ROOT)" && PATH="$(TOOLS_PATH)" vvp "$(BUILD_DIR)/tb_m32_ifetch_prefetch_buffer.vvp"

test-ifetch-prefetch-verilator: $(BUILD_DIR)/verilator_ifetch_prefetch/Vtb_m32_ifetch_prefetch_buffer
	@cd "$(SOC_ROOT)" && "$(BUILD_DIR)/verilator_ifetch_prefetch/Vtb_m32_ifetch_prefetch_buffer"

test-ifetch-axi: test-ifetch-axi-icarus test-ifetch-axi-verilator

test-ifetch-axi-icarus: $(BUILD_DIR)/tb_m32_ifetch_axi_adapter.vvp
	@cd "$(SOC_ROOT)" && PATH="$(TOOLS_PATH)" vvp "$(BUILD_DIR)/tb_m32_ifetch_axi_adapter.vvp"

test-ifetch-axi-verilator: $(BUILD_DIR)/verilator_ifetch_axi/Vtb_m32_ifetch_axi_adapter
	@cd "$(SOC_ROOT)" && "$(BUILD_DIR)/verilator_ifetch_axi/Vtb_m32_ifetch_axi_adapter"

test-core-wait: test-core-wait-icarus test-core-wait-verilator

test-core-wait-icarus: $(BUILD_DIR)/tb_m32_core_wait.vvp
	@cd "$(SOC_ROOT)" && PATH="$(TOOLS_PATH)" vvp "$(BUILD_DIR)/tb_m32_core_wait.vvp"

test-core-wait-verilator: $(BUILD_DIR)/verilator_core_wait/Vtb_m32_core_wait
	@cd "$(SOC_ROOT)" && "$(BUILD_DIR)/verilator_core_wait/Vtb_m32_core_wait"

test-core-debug: test-core-debug-icarus test-core-debug-drain-icarus test-core-debug-verilator test-core-debug-drain-verilator

test-core-debug-icarus: $(BUILD_DIR)/tb_m32_core_debug.vvp
	@cd "$(SOC_ROOT)" && PATH="$(TOOLS_PATH)" vvp "$(BUILD_DIR)/tb_m32_core_debug.vvp"

test-core-debug-drain-icarus: $(BUILD_DIR)/tb_m32_core_debug_drain.vvp
	@cd "$(SOC_ROOT)" && PATH="$(TOOLS_PATH)" vvp "$(BUILD_DIR)/tb_m32_core_debug_drain.vvp"

test-core-debug-verilator: $(BUILD_DIR)/verilator_core_debug/Vtb_m32_core_debug
	@cd "$(SOC_ROOT)" && "$(BUILD_DIR)/verilator_core_debug/Vtb_m32_core_debug"

test-core-debug-drain-verilator: $(BUILD_DIR)/verilator_core_debug_drain/Vtb_m32_core_debug_drain
	@cd "$(SOC_ROOT)" && "$(BUILD_DIR)/verilator_core_debug_drain/Vtb_m32_core_debug_drain"

test-core-irq: test-core-irq-icarus test-core-irq-verilator

test-core-irq-icarus: $(BUILD_DIR)/tb_m32_core_irq.vvp $(CORE_IRQ_VECTORED_HEX)
	@cd "$(SOC_ROOT)" && PATH="$(TOOLS_PATH)" vvp "$(BUILD_DIR)/tb_m32_core_irq.vvp" +vectored_hex="$(CORE_IRQ_VECTORED_HEX)"

test-core-irq-verilator: $(BUILD_DIR)/verilator_core_irq/Vtb_m32_core_irq $(CORE_IRQ_VECTORED_HEX)
	@cd "$(SOC_ROOT)" && "$(BUILD_DIR)/verilator_core_irq/Vtb_m32_core_irq" +vectored_hex="$(CORE_IRQ_VECTORED_HEX)"

$(CORE_IRQ_VECTORED_HEX): $(PROJECT_ROOT)/sw/tests/irq_vectored.S
	@mkdir -p "$(BUILD_DIR)/tests"
	@HEX_WORDS=256 PATH="$(TOOLS_PATH)" bash "$(SOC_ROOT)/scripts/asm_to_hex.sh" "$<" "$@"

$(BUILD_DIR)/tests/%.hex: $(PROJECT_ROOT)/sw/tests/%.S
	@mkdir -p "$(BUILD_DIR)"
	@PATH="$(TOOLS_PATH)" bash "$(SOC_ROOT)/scripts/asm_to_hex.sh" "$<" "$@"

$(BUILD_DIR)/compliance/%.hex: $(PROJECT_ROOT)/sw/compliance/%.S
	@mkdir -p "$(BUILD_DIR)"
	@PATH="$(TOOLS_PATH)" bash "$(SOC_ROOT)/scripts/asm_to_hex.sh" "$<" "$@"

$(BUILD_DIR)/sw/%.hex: $(PROJECT_ROOT)/sw/firmware/%.S $(SOC_ROOT)/scripts/asm_to_hex.sh
	@mkdir -p "$(BUILD_DIR)"
	@HEX_WORDS=2048 PATH="$(TOOLS_PATH)" bash "$(SOC_ROOT)/scripts/asm_to_hex.sh" "$<" "$@"

$(DHRYSTONE_FLASH_BOOT_ELF): $(DHRYSTONE_FLASH_BOOT_SRCS) $(DHRYSTONE_FLASH_BOOT_LD)
	@mkdir -p "$(dir $@)"
	@PATH="$(TOOLS_PATH)" riscv-none-elf-gcc \
		-march=$(FW_MARCH) -mabi=ilp32 -std=gnu99 -Os \
		-ffreestanding -fno-builtin -nostdlib -nostartfiles \
		-I"$(PROJECT_ROOT)/sw/include" -Wl,-T"$(DHRYSTONE_FLASH_BOOT_LD)" -Wl,--no-relax \
		-o "$@" $(DHRYSTONE_FLASH_BOOT_SRCS)

$(DHRYSTONE_FLASH_BOOT_HEX): $(DHRYSTONE_FLASH_BOOT_ELF) $(SOC_ROOT)/scripts/elf_to_hex.sh
	@HEX_WORDS=2048 PATH="$(TOOLS_PATH)" bash "$(SOC_ROOT)/scripts/elf_to_hex.sh" "$<" "$@"

$(CRC_FLASH_BOOT_ELF): $(CRC_FLASH_BOOT_SRCS) $(CRC_FLASH_BOOT_LD) $(PROJECT_ROOT)/sw/include/m32_crc32.h
	@mkdir -p "$(dir $@)"
	@PATH="$(TOOLS_PATH)" riscv-none-elf-gcc \
		-march=$(FW_MARCH) -mabi=ilp32 -std=gnu99 -Os \
		-ffreestanding -fno-builtin -nostdlib -nostartfiles \
		-I"$(PROJECT_ROOT)/sw/include" -Wl,-T"$(CRC_FLASH_BOOT_LD)" -Wl,--no-relax \
		-o "$@" $(CRC_FLASH_BOOT_SRCS)

$(CRC_FLASH_BOOT_HEX): $(CRC_FLASH_BOOT_ELF) $(SOC_ROOT)/scripts/elf_to_hex.sh
	@HEX_WORDS=2048 PATH="$(TOOLS_PATH)" bash "$(SOC_ROOT)/scripts/elf_to_hex.sh" "$<" "$@"

crc-flash-boot-hex: $(CRC_FLASH_BOOT_HEX)

test-crc32:
	@python3 "$(SOC_ROOT)/scripts/test_crc32_consistency.py"

$(CRC_BOOT_STUB_ELF): $(PROJECT_ROOT)/sw/sim/crc_boot_stub.S $(PROJECT_ROOT)/sw/sim/crc_boot_stub.ld
	@mkdir -p "$(dir $@)"
	@PATH="$(TOOLS_PATH)" riscv-none-elf-gcc \
		-march=$(FW_MARCH) -mabi=ilp32 -Os \
		-ffreestanding -fno-builtin -nostdlib -nostartfiles \
		-Wl,-T"$(PROJECT_ROOT)/sw/sim/crc_boot_stub.ld" -Wl,--no-relax \
		-o "$@" "$(PROJECT_ROOT)/sw/sim/crc_boot_stub.S"

$(CRC_BOOT_FLASH_BIN): $(CRC_BOOT_STUB_ELF) $(SOC_ROOT)/scripts/m32_make_flash_image.py
	@PATH="$(TOOLS_PATH)" python3 "$(SOC_ROOT)/scripts/m32_make_flash_image.py" \
		--copy-sections .text \
		--zero-section .sdk_no_zero_section \
		"$<" "$@"

$(CRC_BOOT_FLASH_BADCRC_BIN): $(CRC_BOOT_STUB_ELF) $(SOC_ROOT)/scripts/m32_make_flash_image.py
	@PATH="$(TOOLS_PATH)" python3 "$(SOC_ROOT)/scripts/m32_make_flash_image.py" \
		--copy-sections .text \
		--zero-section .sdk_no_zero_section \
		--no-crc \
		"$<" "$@"

$(CRC_BOOT_FLASH_HEX): $(CRC_BOOT_FLASH_BIN) $(SOC_ROOT)/scripts/bin_to_byte_hex.py
	@python3 "$(SOC_ROOT)/scripts/bin_to_byte_hex.py" "$<" "$@"

$(CRC_BOOT_FLASH_BADCRC_HEX): $(CRC_BOOT_FLASH_BADCRC_BIN) $(SOC_ROOT)/scripts/bin_to_byte_hex.py
	@python3 "$(SOC_ROOT)/scripts/bin_to_byte_hex.py" "$<" "$@"

$(XIP_EXEC_WORD_HEX): $(PROJECT_ROOT)/sw/tests/xip_exec.S $(SOC_ROOT)/scripts/asm_to_hex.sh
	@mkdir -p "$(dir $@)"
	@HEX_WORDS=16 PATH="$(TOOLS_PATH)" bash "$(SOC_ROOT)/scripts/asm_to_hex.sh" "$<" "$@"

$(XIP_EXEC_FLASH_HEX): $(XIP_EXEC_WORD_HEX)
	@awk '{ print substr($$0,7,2); print substr($$0,5,2); print substr($$0,3,2); print substr($$0,1,2) }' "$<" > "$@"

$(DHRYSTONE_ELF): $(DHRYSTONE_SRCS) $(BENCH_DIR)/dhrystone.h $(DHRYSTONE_LD)
	@mkdir -p "$(dir $@)"
	@PATH="$(TOOLS_PATH)" riscv-none-elf-gcc \
		-march=$(FW_MARCH) -mabi=ilp32 -std=gnu89 -Os \
		-ffreestanding -fno-builtin -nostdlib -nostartfiles \
		-Wno-implicit-int -Wno-implicit-function-declaration \
		-DDHRY_RUNS=$(DHRY_RUNS) -DDHRYSTONE_UART_PACE=0 \
		-I"$(BENCH_DIR)" -I"$(PROJECT_ROOT)/sw/include" -Wl,-T"$(DHRYSTONE_LD)" -Wl,--no-relax \
		-o "$@" $(DHRYSTONE_SRCS)

$(DHRYSTONE_TEXT_HEX): $(DHRYSTONE_ELF) $(SOC_ROOT)/scripts/elf_section_to_hex.sh
	@HEX_WORDS=$(DHRYSTONE_TEXT_HEX_WORDS) PATH="$(TOOLS_PATH)" bash "$(SOC_ROOT)/scripts/elf_section_to_hex.sh" "$<" "$@" $(DHRYSTONE_TEXT_SECTIONS)

$(DHRYSTONE_DATA_HEX): $(DHRYSTONE_ELF) $(SOC_ROOT)/scripts/elf_section_to_hex.sh
	@HEX_WORDS=$(DHRYSTONE_DATA_HEX_WORDS) PATH="$(TOOLS_PATH)" bash "$(SOC_ROOT)/scripts/elf_section_to_hex.sh" "$<" "$@" $(DHRYSTONE_DATA_SECTIONS)

$(DHRYSTONE_FLASH_ELF): $(DHRYSTONE_FLASH_SRCS) $(BENCH_DIR)/dhrystone.h $(DHRYSTONE_FLASH_LD)
	@mkdir -p "$(dir $@)"
	@PATH="$(TOOLS_PATH)" riscv-none-elf-gcc \
		-march=$(FW_MARCH) -mabi=ilp32 -std=gnu89 -Os \
		-ffreestanding -fno-builtin -nostdlib -nostartfiles \
		-Wno-implicit-int -Wno-implicit-function-declaration \
		-DDHRY_RUNS=$(DHRY_RUNS) \
		-I"$(BENCH_DIR)" -I"$(PROJECT_ROOT)/sw/include" -Wl,-T"$(DHRYSTONE_FLASH_LD)" -Wl,--no-relax \
		-o "$@" $(DHRYSTONE_FLASH_SRCS)

$(DHRYSTONE_FLASH_BIN): $(DHRYSTONE_FLASH_ELF) $(SOC_ROOT)/scripts/m32_make_flash_image.py
	@PATH="$(TOOLS_PATH)" python3 "$(SOC_ROOT)/scripts/m32_make_flash_image.py" \
		--copy-sections .text \
		--copy-sections .srodata,.rodata,.sdata,.data \
		--zero-section .bss \
		"$<" "$@"

fpga-dhrystone-flash-image: $(DHRYSTONE_FLASH_BOOT_HEX) $(DHRYSTONE_FLASH_BIN)

fpga-dhrystone-flash-program: $(DHRYSTONE_FLASH_BIN)
	@$(MAKE) fpga-flash-program FLASH_BIN="$(DHRYSTONE_FLASH_BIN)" FLASH_OFFSET="$(DHRYSTONE_FLASH_OFFSET)"

fpga-dhrystone-flash-bit: FPGA_ROM_INIT_HEX = $(DHRYSTONE_FLASH_BOOT_HEX)
fpga-dhrystone-flash-bit: $(DHRYSTONE_FLASH_BOOT_HEX) fpga-pynq-z2-bit

$(DHRYSTONE_MIXED_ELF): $(DHRYSTONE_SRCS) $(BENCH_DIR)/dhrystone.h $(DHRYSTONE_MIXED_LD)
	@mkdir -p "$(dir $@)"
	@PATH="$(TOOLS_PATH)" riscv-none-elf-gcc \
		-march=$(FW_MARCH) -mabi=ilp32 -std=gnu89 -Os \
		-ffreestanding -fno-builtin -nostdlib -nostartfiles \
		-Wno-implicit-int -Wno-implicit-function-declaration \
		-DDHRY_RUNS=$(DHRY_RUNS) \
		-I"$(BENCH_DIR)" -I"$(PROJECT_ROOT)/sw/include" -Wl,-T"$(DHRYSTONE_MIXED_LD)" -Wl,--no-relax \
		-o "$@" $(DHRYSTONE_SRCS)

$(DHRYSTONE_MIXED_ITCM_HEX): $(DHRYSTONE_MIXED_ELF) $(SOC_ROOT)/scripts/elf_section_to_hex.sh
	@HEX_WORDS=4096 PATH="$(TOOLS_PATH)" bash "$(SOC_ROOT)/scripts/elf_section_to_hex.sh" "$<" "$@" .vector

$(DHRYSTONE_MIXED_BRAM_HEX): $(DHRYSTONE_MIXED_ELF) $(SOC_ROOT)/scripts/elf_section_to_hex.sh
	@HEX_WORDS=14336 PATH="$(TOOLS_PATH)" bash "$(SOC_ROOT)/scripts/elf_section_to_hex.sh" "$<" "$@" .text .srodata .rodata

$(DHRYSTONE_MIXED_DTCM_HEX): $(DHRYSTONE_MIXED_ELF) $(SOC_ROOT)/scripts/elf_section_to_hex.sh
	@HEX_WORDS=4096 PATH="$(TOOLS_PATH)" bash "$(SOC_ROOT)/scripts/elf_section_to_hex.sh" "$<" "$@" .sdata .data

bench-dhrystone-mixed-axi-verilator: $(BUILD_DIR)/verilator_soc_axi/Vtb_m32_soc_axi_uart $(DHRYSTONE_MIXED_BOOT_HEX) $(DHRYSTONE_MIXED_ITCM_HEX) $(DHRYSTONE_MIXED_BRAM_HEX) $(DHRYSTONE_MIXED_DTCM_HEX)
	@cd "$(SOC_ROOT)" && "$(BUILD_DIR)/verilator_soc_axi/Vtb_m32_soc_axi_uart" \
		+test=dhrystone_mixed_axi \
		+hex="$(DHRYSTONE_MIXED_BOOT_HEX)" +hex_words=2048 \
		+itcm_hex="$(DHRYSTONE_MIXED_ITCM_HEX)" +itcm_hex_words=4096 +itcm_base_word=0 \
		+data_hex="$(DHRYSTONE_MIXED_BRAM_HEX)" +data_hex_words=14336 +data_base_word=2048 \
		+dtcm_hex="$(DHRYSTONE_MIXED_DTCM_HEX)" +dtcm_hex_words=4096 +dtcm_base_word=0 \
		+timeout_cycles=120000000

$(DHRYSTONE_ISR_ELF): $(DHRYSTONE_ISR_SRCS) $(BENCH_DIR)/dhrystone.h $(DHRYSTONE_ISR_LD)
	@mkdir -p "$(dir $@)"
	@PATH="$(TOOLS_PATH)" riscv-none-elf-gcc \
		-march=$(FW_MARCH) -mabi=ilp32 -std=gnu89 -Os \
		-ffreestanding -fno-builtin -nostdlib -nostartfiles \
		-Wno-implicit-int -Wno-implicit-function-declaration \
		-DDHRY_RUNS=$(DHRY_RUNS) -DDHRYSTONE_TIMER_ISR=1 \
		-I"$(BENCH_DIR)" -I"$(PROJECT_ROOT)/sw/include" -Wl,-T"$(DHRYSTONE_ISR_LD)" -Wl,--no-relax \
		-Wl,-Map="$(basename $@).map" \
		-o "$@" $(DHRYSTONE_ISR_SRCS)

$(DHRYSTONE_ISR_ITCM_HEX): $(DHRYSTONE_ISR_ELF) $(SOC_ROOT)/scripts/elf_section_to_hex.sh
	@HEX_WORDS=4096 PATH="$(TOOLS_PATH)" bash "$(SOC_ROOT)/scripts/elf_section_to_hex.sh" "$<" "$@" .vector

$(DHRYSTONE_ISR_DTCM_HEX): $(DHRYSTONE_ISR_ELF) $(SOC_ROOT)/scripts/elf_section_to_hex.sh
	@HEX_WORDS=4096 PATH="$(TOOLS_PATH)" bash "$(SOC_ROOT)/scripts/elf_section_to_hex.sh" "$<" "$@" .dtcm_data

$(DHRYSTONE_ISR_BRAM_HEX): $(DHRYSTONE_ISR_ELF) $(SOC_ROOT)/scripts/elf_section_to_hex.sh
	@HEX_WORDS=14336 PATH="$(TOOLS_PATH)" bash "$(SOC_ROOT)/scripts/elf_section_to_hex.sh" "$<" "$@" .text .srodata .rodata .sdata .data

bench-dhrystone-isr-axi-verilator: $(BUILD_DIR)/verilator_soc_axi/Vtb_m32_soc_axi_uart $(DHRYSTONE_MIXED_BOOT_HEX) $(DHRYSTONE_ISR_ITCM_HEX) $(DHRYSTONE_ISR_DTCM_HEX) $(DHRYSTONE_ISR_BRAM_HEX)
	@cd "$(SOC_ROOT)" && "$(BUILD_DIR)/verilator_soc_axi/Vtb_m32_soc_axi_uart" \
		+test=dhrystone_isr_axi \
		+hex="$(DHRYSTONE_MIXED_BOOT_HEX)" +hex_words=2048 \
		+itcm_hex="$(DHRYSTONE_ISR_ITCM_HEX)" +itcm_hex_words=4096 +itcm_base_word=0 \
		+dtcm_hex="$(DHRYSTONE_ISR_DTCM_HEX)" +dtcm_hex_words=4096 +dtcm_base_word=0 \
		+data_hex="$(DHRYSTONE_ISR_BRAM_HEX)" +data_hex_words=14336 +data_base_word=2048 \
		+timeout_cycles=180000000

$(FREERTOS_TICK_ELF): FORCE
	@PATH="$(TOOLS_PATH)" $(MAKE) -C "$(FREERTOS_TICK_APP_DIR)" build

$(FREERTOS_TICK_ITCM_HEX): $(FREERTOS_TICK_ELF) $(SOC_ROOT)/scripts/elf_section_to_hex.sh
	@HEX_WORDS=4096 PATH="$(TOOLS_PATH)" bash "$(SOC_ROOT)/scripts/elf_section_to_hex.sh" "$<" "$@" .vector

$(FREERTOS_TICK_DTCM_HEX): $(FREERTOS_TICK_ELF) $(SOC_ROOT)/scripts/elf_section_to_hex.sh
	@HEX_WORDS=4096 PATH="$(TOOLS_PATH)" bash "$(SOC_ROOT)/scripts/elf_section_to_hex.sh" "$<" "$@" .dtcm_data

$(FREERTOS_TICK_BRAM_HEX): $(FREERTOS_TICK_ELF) $(SOC_ROOT)/scripts/elf_section_to_hex.sh
	@HEX_WORDS=14336 PATH="$(TOOLS_PATH)" bash "$(SOC_ROOT)/scripts/elf_section_to_hex.sh" "$<" "$@" .text .srodata .rodata .sdata .data

bench-freertos-tick-verilator: $(BUILD_DIR)/verilator_soc_axi/Vtb_m32_soc_axi_uart $(FREERTOS_TICK_BOOT_HEX) $(FREERTOS_TICK_ITCM_HEX) $(FREERTOS_TICK_DTCM_HEX) $(FREERTOS_TICK_BRAM_HEX)
	@cd "$(SOC_ROOT)" && "$(BUILD_DIR)/verilator_soc_axi/Vtb_m32_soc_axi_uart" \
		+test=freertos_tick_axi \
		+hex="$(FREERTOS_TICK_BOOT_HEX)" +hex_words=2048 \
		+itcm_hex="$(FREERTOS_TICK_ITCM_HEX)" +itcm_hex_words=4096 +itcm_base_word=0 \
		+dtcm_hex="$(FREERTOS_TICK_DTCM_HEX)" +dtcm_hex_words=4096 +dtcm_base_word=0 \
		+data_hex="$(FREERTOS_TICK_BRAM_HEX)" +data_hex_words=14336 +data_base_word=2048 \
		+timeout_cycles=800000 \
		| awk '{ print } /\[tick\]/{ seen += 1 } seen >= 10 { exit 0 } END { if (seen < 10) exit 1 }'

$(FREERTOS_DEMO_ELF): FORCE
	@PATH="$(TOOLS_PATH)" $(MAKE) -C "$(FREERTOS_DEMO_APP_DIR)" build

$(FREERTOS_DEMO_FLASH_BIN): FORCE
	@PATH="$(TOOLS_PATH)" $(MAKE) -C "$(FREERTOS_DEMO_APP_DIR)" image

$(FREERTOS_DEMO_FLASH_BADCRC_BIN): FORCE
	@PATH="$(TOOLS_PATH)" $(MAKE) -C "$(FREERTOS_DEMO_APP_DIR)" image-badcrc

$(FREERTOS_DEMO_ITCM_HEX): $(FREERTOS_DEMO_ELF) $(SOC_ROOT)/scripts/elf_section_to_hex.sh
	@HEX_WORDS=4096 PATH="$(TOOLS_PATH)" bash "$(SOC_ROOT)/scripts/elf_section_to_hex.sh" "$<" "$@" .vector

$(FREERTOS_DEMO_DTCM_HEX): $(FREERTOS_DEMO_ELF) $(SOC_ROOT)/scripts/elf_section_to_hex.sh
	@HEX_WORDS=4096 PATH="$(TOOLS_PATH)" bash "$(SOC_ROOT)/scripts/elf_section_to_hex.sh" "$<" "$@" .dtcm_data

$(FREERTOS_DEMO_BRAM_HEX): $(FREERTOS_DEMO_ELF) $(SOC_ROOT)/scripts/elf_section_to_hex.sh
	@HEX_WORDS=14336 PATH="$(TOOLS_PATH)" bash "$(SOC_ROOT)/scripts/elf_section_to_hex.sh" "$<" "$@" .text .srodata .rodata .sdata .data

bench-freertos-demo-verilator: $(BUILD_DIR)/verilator_soc_axi/Vtb_m32_soc_axi_uart $(FREERTOS_DEMO_BOOT_HEX) $(FREERTOS_DEMO_ITCM_HEX) $(FREERTOS_DEMO_DTCM_HEX) $(FREERTOS_DEMO_BRAM_HEX)
	@cd "$(SOC_ROOT)" && "$(BUILD_DIR)/verilator_soc_axi/Vtb_m32_soc_axi_uart" \
		+test=freertos_demo_axi \
		+hex="$(FREERTOS_DEMO_BOOT_HEX)" +hex_words=2048 \
		+itcm_hex="$(FREERTOS_DEMO_ITCM_HEX)" +itcm_hex_words=4096 +itcm_base_word=0 \
		+dtcm_hex="$(FREERTOS_DEMO_DTCM_HEX)" +dtcm_hex_words=4096 +dtcm_base_word=0 \
		+data_hex="$(FREERTOS_DEMO_BRAM_HEX)" +data_hex_words=14336 +data_base_word=2048 \
		+uart_inject_only=1 +timeout_cycles=1200000 \
		| awk '{ print } /\[A\] tick/{ seen_a = 1 } /\[B\] rx=A/{ seen_ba = 1 } /\[B\] rx=5/{ seen_b5 = 1 } seen_a && seen_ba && seen_b5 { exit 0 } END { if (!(seen_a && seen_ba && seen_b5)) exit 1 }'

fpga-freertos-demo-flash-image: $(CRC_FLASH_BOOT_HEX) $(FREERTOS_DEMO_FLASH_BIN)

fpga-freertos-demo-flash-badcrc-image: $(FREERTOS_DEMO_FLASH_BADCRC_BIN)

fpga-freertos-demo-flash-program: $(FREERTOS_DEMO_FLASH_BIN)
	@$(MAKE) fpga-flash-program FLASH_BIN="$(FREERTOS_DEMO_FLASH_BIN)" FLASH_OFFSET=0x0

fpga-freertos-demo-flash-badcrc-program: $(FREERTOS_DEMO_FLASH_BADCRC_BIN)
	@$(MAKE) fpga-flash-program FLASH_BIN="$(FREERTOS_DEMO_FLASH_BADCRC_BIN)" FLASH_OFFSET=0x0

fpga-freertos-demo-flash-debug-bit: FPGA_ROM_INIT_HEX = $(CRC_FLASH_BOOT_HEX)
fpga-freertos-demo-flash-debug-bit: M32_PYNQ_Z2_ENABLE_DEBUG = 1
fpga-freertos-demo-flash-debug-bit: $(CRC_FLASH_BOOT_HEX) fpga-pynq-z2-bit

$(COREMARK_ELF): FORCE
	@PATH="$(TOOLS_PATH)" $(MAKE) -C "$(COREMARK_APP_DIR)" build ITERATIONS="$(COREMARK_ITERATIONS)" TOOLS_PATH="$(TOOLS_PATH)"

$(COREMARK_FLASH_BIN): FORCE
	@PATH="$(TOOLS_PATH)" $(MAKE) -C "$(COREMARK_APP_DIR)" clean image ITERATIONS="$(COREMARK_ITERATIONS)" TOOLS_PATH="$(TOOLS_PATH)"

$(COREMARK_TCM_ELF): FORCE $(COREMARK_TCM_LD)
	@PATH="$(TOOLS_PATH)" $(MAKE) -C "$(COREMARK_APP_DIR)" clean build ITERATIONS="$(COREMARK_ITERATIONS)" SDK_LD="$(COREMARK_TCM_LD)" TOOLS_PATH="$(TOOLS_PATH)"
	@cp "$(COREMARK_ELF)" "$@"

$(COREMARK_TCM_FLASH_BIN): $(COREMARK_TCM_ELF) $(SOC_ROOT)/scripts/m32_make_flash_image.py
	@PATH="$(TOOLS_PATH)" python3 "$(SOC_ROOT)/scripts/m32_make_flash_image.py" \
		--copy-sections .text \
		--copy-sections .srodata,.rodata \
		--copy-sections .sdata,.data \
		--zero-section .sdk_no_zero_section \
		"$<" "$@"

$(COREMARK_ITCM_HEX): $(COREMARK_ELF) $(SOC_ROOT)/scripts/elf_section_to_hex.sh
	@HEX_WORDS=4096 PATH="$(TOOLS_PATH)" bash "$(SOC_ROOT)/scripts/elf_section_to_hex.sh" "$<" "$@" .vector

$(COREMARK_DTCM_HEX): $(COREMARK_ELF) $(SOC_ROOT)/scripts/elf_section_to_hex.sh
	@HEX_WORDS=4096 PATH="$(TOOLS_PATH)" bash "$(SOC_ROOT)/scripts/elf_section_to_hex.sh" "$<" "$@" .dtcm_data

$(COREMARK_BRAM_HEX): $(COREMARK_ELF) $(SOC_ROOT)/scripts/elf_section_to_hex.sh
	@HEX_WORDS=14336 PATH="$(TOOLS_PATH)" bash "$(SOC_ROOT)/scripts/elf_section_to_hex.sh" "$<" "$@" .text .srodata .rodata .sdata .data

fpga-coremark-flash-image: $(CRC_FLASH_BOOT_HEX) $(COREMARK_FLASH_BIN)

fpga-coremark-flash-program: $(COREMARK_FLASH_BIN)
	@$(MAKE) fpga-flash-program FLASH_BIN="$(COREMARK_FLASH_BIN)" FLASH_OFFSET=0x0

fpga-coremark-tcm-flash-image: $(CRC_FLASH_BOOT_HEX) $(COREMARK_TCM_FLASH_BIN)

fpga-coremark-tcm-flash-program: $(COREMARK_TCM_FLASH_BIN)
	@$(MAKE) fpga-flash-program FLASH_BIN="$(COREMARK_TCM_FLASH_BIN)" FLASH_OFFSET=0x0

$(COREMARK_MIXED_ELF): FORCE $(COREMARK_MIXED_LD)
	@PATH="$(TOOLS_PATH)" $(MAKE) -C "$(COREMARK_APP_DIR)" clean build ITERATIONS="$(COREMARK_ITERATIONS)" SDK_LD="$(COREMARK_MIXED_LD)" TOOLS_PATH="$(TOOLS_PATH)"
	@cp "$(COREMARK_ELF)" "$@"

$(COREMARK_MIXED_FLASH_BIN): $(COREMARK_MIXED_ELF) $(SOC_ROOT)/scripts/m32_make_flash_image.py
	@PATH="$(TOOLS_PATH)" python3 "$(SOC_ROOT)/scripts/m32_make_flash_image.py" \
		--copy-sections .text \
		--copy-sections .srodata,.rodata \
		--copy-sections .sdata,.data \
		--zero-section .sdk_no_zero_section \
		"$<" "$@"

fpga-coremark-itcm-bram-flash-image: $(CRC_FLASH_BOOT_HEX) $(COREMARK_MIXED_FLASH_BIN)

fpga-coremark-itcm-bram-flash-program: $(COREMARK_MIXED_FLASH_BIN)
	@$(MAKE) fpga-flash-program FLASH_BIN="$(COREMARK_MIXED_FLASH_BIN)" FLASH_OFFSET=0x0

bench-coremark-smoke-verilator: $(BUILD_DIR)/verilator_soc_axi/Vtb_m32_soc_axi_uart $(COREMARK_BOOT_HEX)
	@PATH="$(TOOLS_PATH)" $(MAKE) -C "$(COREMARK_APP_DIR)" clean build ITERATIONS="$(COREMARK_SIM_ITERATIONS)" COREMARK_PORT_CFLAGS="-DCOREMARK_SIM_SMOKE" TOOLS_PATH="$(TOOLS_PATH)"
	@HEX_WORDS=4096 PATH="$(TOOLS_PATH)" bash "$(SOC_ROOT)/scripts/elf_section_to_hex.sh" "$(COREMARK_ELF)" "$(COREMARK_ITCM_HEX)" .vector
	@HEX_WORDS=4096 PATH="$(TOOLS_PATH)" bash "$(SOC_ROOT)/scripts/elf_section_to_hex.sh" "$(COREMARK_ELF)" "$(COREMARK_DTCM_HEX)" .dtcm_data
	@HEX_WORDS=14336 PATH="$(TOOLS_PATH)" bash "$(SOC_ROOT)/scripts/elf_section_to_hex.sh" "$(COREMARK_ELF)" "$(COREMARK_BRAM_HEX)" .text .srodata .rodata .sdata .data
	@cd "$(SOC_ROOT)" && "$(BUILD_DIR)/verilator_soc_axi/Vtb_m32_soc_axi_uart" \
		+test=coremark_smoke_axi \
		+hex="$(COREMARK_BOOT_HEX)" +hex_words=2048 \
		+itcm_hex="$(COREMARK_ITCM_HEX)" +itcm_hex_words=4096 +itcm_base_word=0 \
		+dtcm_hex="$(COREMARK_DTCM_HEX)" +dtcm_hex_words=4096 +dtcm_base_word=0 \
		+data_hex="$(COREMARK_BRAM_HEX)" +data_hex_words=14336 +data_base_word=2048 \
		+timeout_cycles=120000000 \
		| awk '{ print } /Correct operation validated/{ seen = 1 } seen { exit 0 } END { if (!seen) exit 1 }'

$(FAULT_TEST_ELF): FORCE
	@$(MAKE) -C "$(FAULT_TEST_APP_DIR)" build

$(FAULT_TEST_ITCM_HEX): $(FAULT_TEST_ELF) $(SOC_ROOT)/scripts/elf_section_to_hex.sh
	@HEX_WORDS=4096 PATH="$(TOOLS_PATH)" bash "$(SOC_ROOT)/scripts/elf_section_to_hex.sh" "$<" "$@" .vector

$(FAULT_TEST_DTCM_HEX): $(FAULT_TEST_ELF) $(SOC_ROOT)/scripts/elf_section_to_hex.sh
	@HEX_WORDS=4096 PATH="$(TOOLS_PATH)" bash "$(SOC_ROOT)/scripts/elf_section_to_hex.sh" "$<" "$@" .dtcm_data

$(FAULT_TEST_BRAM_HEX): $(FAULT_TEST_ELF) $(SOC_ROOT)/scripts/elf_section_to_hex.sh
	@HEX_WORDS=14336 PATH="$(TOOLS_PATH)" bash "$(SOC_ROOT)/scripts/elf_section_to_hex.sh" "$<" "$@" .text .srodata .rodata .sdata .data

bench-coredump-baremetal-verilator: $(BUILD_DIR)/verilator_soc_axi/Vtb_m32_soc_axi_uart $(FAULT_TEST_BOOT_HEX) $(FAULT_TEST_ITCM_HEX) $(FAULT_TEST_DTCM_HEX) $(FAULT_TEST_BRAM_HEX)
	@cd "$(SOC_ROOT)" && "$(BUILD_DIR)/verilator_soc_axi/Vtb_m32_soc_axi_uart" \
		+test=coredump_baremetal_axi \
		+hex="$(FAULT_TEST_BOOT_HEX)" +hex_words=2048 \
		+itcm_hex="$(FAULT_TEST_ITCM_HEX)" +itcm_hex_words=4096 +itcm_base_word=0 \
		+dtcm_hex="$(FAULT_TEST_DTCM_HEX)" +dtcm_hex_words=4096 +dtcm_base_word=0 \
		+data_hex="$(FAULT_TEST_BRAM_HEX)" +data_hex_words=14336 +data_base_word=2048 \
		+timeout_cycles=2000000 \
		| awk '{ print } /\*\*\* M32 EXCEPTION \*\*\*/{ seen = 1 } /mcause=0x00000002/{ cause = 1 } /\*\*\* HALT \*\*\*/ && seen && cause { exit 0 } END { if (!(seen && cause)) exit 1 }'

$(FREERTOS_FAULT_ELF): FORCE
	@PATH="$(TOOLS_PATH)" $(MAKE) -C "$(FREERTOS_FAULT_APP_DIR)" build

$(FREERTOS_FAULT_ITCM_HEX): $(FREERTOS_FAULT_ELF) $(SOC_ROOT)/scripts/elf_section_to_hex.sh
	@HEX_WORDS=4096 PATH="$(TOOLS_PATH)" bash "$(SOC_ROOT)/scripts/elf_section_to_hex.sh" "$<" "$@" .vector

$(FREERTOS_FAULT_DTCM_HEX): $(FREERTOS_FAULT_ELF) $(SOC_ROOT)/scripts/elf_section_to_hex.sh
	@HEX_WORDS=4096 PATH="$(TOOLS_PATH)" bash "$(SOC_ROOT)/scripts/elf_section_to_hex.sh" "$<" "$@" .dtcm_data

$(FREERTOS_FAULT_BRAM_HEX): $(FREERTOS_FAULT_ELF) $(SOC_ROOT)/scripts/elf_section_to_hex.sh
	@HEX_WORDS=14336 PATH="$(TOOLS_PATH)" bash "$(SOC_ROOT)/scripts/elf_section_to_hex.sh" "$<" "$@" .text .srodata .rodata .sdata .data

bench-coredump-freertos-verilator: $(BUILD_DIR)/verilator_soc_axi/Vtb_m32_soc_axi_uart $(FREERTOS_FAULT_BOOT_HEX) $(FREERTOS_FAULT_ITCM_HEX) $(FREERTOS_FAULT_DTCM_HEX) $(FREERTOS_FAULT_BRAM_HEX)
	@cd "$(SOC_ROOT)" && "$(BUILD_DIR)/verilator_soc_axi/Vtb_m32_soc_axi_uart" \
		+test=coredump_freertos_axi \
		+hex="$(FREERTOS_FAULT_BOOT_HEX)" +hex_words=2048 \
		+itcm_hex="$(FREERTOS_FAULT_ITCM_HEX)" +itcm_hex_words=4096 +itcm_base_word=0 \
		+dtcm_hex="$(FREERTOS_FAULT_DTCM_HEX)" +dtcm_hex_words=4096 +dtcm_base_word=0 \
		+data_hex="$(FREERTOS_FAULT_BRAM_HEX)" +data_hex_words=14336 +data_base_word=2048 \
		+timeout_cycles=2000000 \
		| awk '{ print } /\*\*\* M32 FreeRTOS EXCEPTION \*\*\*/{ seen = 1 } /mcause=0x00000002/{ cause = 1 } /\*\*\* HALT \*\*\*/ && seen && cause { exit 0 } END { if (!(seen && cause)) exit 1 }'

$(DHRYSTONE_ISR_FLASH_BIN): $(DHRYSTONE_ISR_ELF) $(SOC_ROOT)/scripts/m32_make_flash_image.py
	@PATH="$(TOOLS_PATH)" python3 "$(SOC_ROOT)/scripts/m32_make_flash_image.py" \
		--copy-sections .vector \
		--copy-sections .dtcm_data \
		--copy-sections .text,.srodata,.rodata,.sdata,.data \
		--zero-section .bss \
		"$<" "$@"

fpga-dhrystone-isr-flash-image: $(DHRYSTONE_FLASH_BOOT_HEX) $(DHRYSTONE_ISR_FLASH_BIN)

fpga-dhrystone-isr-flash-program: $(DHRYSTONE_ISR_FLASH_BIN)
	@$(MAKE) fpga-flash-program FLASH_BIN="$(DHRYSTONE_ISR_FLASH_BIN)" FLASH_OFFSET="$(DHRYSTONE_FLASH_OFFSET)"

fpga-dhrystone-isr-flash-debug-bit: FPGA_ROM_INIT_HEX = $(DHRYSTONE_FLASH_BOOT_HEX)
fpga-dhrystone-isr-flash-debug-bit: M32_PYNQ_Z2_ENABLE_DEBUG = 1
fpga-dhrystone-isr-flash-debug-bit: $(DHRYSTONE_FLASH_BOOT_HEX) fpga-pynq-z2-bit

$(DHRYSTONE_MIXED_FLASH_BIN): $(DHRYSTONE_MIXED_ELF) $(SOC_ROOT)/scripts/m32_make_flash_image.py
	@PATH="$(TOOLS_PATH)" python3 "$(SOC_ROOT)/scripts/m32_make_flash_image.py" \
		--copy-sections .vector \
		--copy-sections .text,.srodata,.rodata \
		--copy-sections .sdata,.data \
		--zero-section .bss \
		"$<" "$@"

fpga-dhrystone-mixed-flash-image: $(DHRYSTONE_FLASH_BOOT_HEX) $(DHRYSTONE_MIXED_FLASH_BIN)

fpga-dhrystone-mixed-flash-program: $(DHRYSTONE_MIXED_FLASH_BIN)
	@$(MAKE) fpga-flash-program FLASH_BIN="$(DHRYSTONE_MIXED_FLASH_BIN)" FLASH_OFFSET="$(DHRYSTONE_FLASH_OFFSET)"

fpga-dhrystone-mixed-flash-bit: FPGA_ROM_INIT_HEX = $(DHRYSTONE_FLASH_BOOT_HEX)
fpga-dhrystone-mixed-flash-bit: $(DHRYSTONE_FLASH_BOOT_HEX) fpga-pynq-z2-bit

$(M32_ARCH_TEST_HEX_DIR)/%.hex: $(M32_ARCH_TEST_ELF_DIR)/%.elf
	@mkdir -p "$(M32_ARCH_TEST_HEX_DIR)"
	@PATH="$(TOOLS_PATH)" bash "$(SOC_ROOT)/scripts/elf_to_hex.sh" "$<" "$@"

$(BUILD_DIR)/tb_m32_core_smoke.vvp: $(CORE_TB_SRCS)
	@mkdir -p "$(BUILD_DIR)"
	@PATH="$(TOOLS_PATH)" iverilog -g2005-sv -Wall \
		-o "$@" \
		$(CORE_TB_SRCS)

$(BUILD_DIR)/verilator/Vtb_m32_core_smoke: $(CORE_TB_SRCS)
	@mkdir -p "$(BUILD_DIR)/verilator"
	@CCACHE_DISABLE=1 PATH="$(TOOLS_PATH)" verilator --binary --timing -Wall \
		-Wno-UNOPTFLAT -Wno-UNUSEDSIGNAL \
		--top-module tb_m32_core_smoke \
		--Mdir "$(BUILD_DIR)/verilator" \
		$(CORE_TB_SRCS)

$(BUILD_DIR)/tb_m32_core_csr.vvp: $(CORE_TB_SRCS)
	@mkdir -p "$(BUILD_DIR)"
	@PATH="$(TOOLS_PATH)" iverilog -g2005-sv -Wall -DM32_TRAP_TO_HANDLER \
		-o "$@" \
		$(CORE_TB_SRCS)

$(BUILD_DIR)/verilator_core_csr/Vtb_m32_core_smoke: $(CORE_TB_SRCS)
	@mkdir -p "$(BUILD_DIR)/verilator_core_csr"
	@CCACHE_DISABLE=1 PATH="$(TOOLS_PATH)" verilator --binary --timing -Wall \
		-Wno-UNOPTFLAT -Wno-UNUSEDSIGNAL -DM32_TRAP_TO_HANDLER \
		--top-module tb_m32_core_smoke \
		--Mdir "$(BUILD_DIR)/verilator_core_csr" \
		$(CORE_TB_SRCS)

$(BUILD_DIR)/tb_m32_core_c.vvp: $(CORE_TB_SRCS)
	@mkdir -p "$(BUILD_DIR)"
	@PATH="$(TOOLS_PATH)" iverilog -g2005-sv -Wall -DM32_ENABLE_RVC \
		-o "$@" \
		$(CORE_TB_SRCS)

$(BUILD_DIR)/verilator_core_c/Vtb_m32_core_smoke: $(CORE_TB_SRCS)
	@mkdir -p "$(BUILD_DIR)/verilator_core_c"
	@CCACHE_DISABLE=1 PATH="$(TOOLS_PATH)" verilator --binary --timing -Wall \
		-Wno-UNOPTFLAT -Wno-UNUSEDSIGNAL -DM32_ENABLE_RVC \
		--top-module tb_m32_core_smoke \
		--Mdir "$(BUILD_DIR)/verilator_core_c" \
		$(CORE_TB_SRCS)

$(BUILD_DIR)/tb_m32_core_wait.vvp: $(CORE_WAIT_TB_SRCS)
	@mkdir -p "$(BUILD_DIR)"
	@PATH="$(TOOLS_PATH)" iverilog -g2005-sv -Wall \
		-o "$@" \
		$(CORE_WAIT_TB_SRCS)

$(BUILD_DIR)/verilator_core_wait/Vtb_m32_core_wait: $(CORE_WAIT_TB_SRCS)
	@mkdir -p "$(BUILD_DIR)/verilator_core_wait"
	@CCACHE_DISABLE=1 PATH="$(TOOLS_PATH)" verilator --binary --timing -Wall \
		-Wno-UNOPTFLAT -Wno-UNUSEDSIGNAL \
		--top-module tb_m32_core_wait \
		--Mdir "$(BUILD_DIR)/verilator_core_wait" \
		$(CORE_WAIT_TB_SRCS)

$(BUILD_DIR)/tb_m32_core_debug.vvp: $(CORE_DEBUG_TB_SRCS)
	@mkdir -p "$(BUILD_DIR)"
	@PATH="$(TOOLS_PATH)" iverilog -g2005-sv -Wall \
		-o "$@" \
		$(CORE_DEBUG_TB_SRCS)

$(BUILD_DIR)/verilator_core_debug/Vtb_m32_core_debug: $(CORE_DEBUG_TB_SRCS)
	@mkdir -p "$(BUILD_DIR)/verilator_core_debug"
	@CCACHE_DISABLE=1 PATH="$(TOOLS_PATH)" verilator --binary --timing -Wall \
		-Wno-UNOPTFLAT -Wno-UNUSEDSIGNAL \
		--top-module tb_m32_core_debug \
		--Mdir "$(BUILD_DIR)/verilator_core_debug" \
		$(CORE_DEBUG_TB_SRCS)

$(BUILD_DIR)/tb_m32_core_debug_drain.vvp: $(CORE_DEBUG_DRAIN_TB_SRCS)
	@mkdir -p "$(BUILD_DIR)"
	@PATH="$(TOOLS_PATH)" iverilog -g2005-sv -Wall \
		-o "$@" \
		$(CORE_DEBUG_DRAIN_TB_SRCS)

$(BUILD_DIR)/verilator_core_debug_drain/Vtb_m32_core_debug_drain: $(CORE_DEBUG_DRAIN_TB_SRCS)
	@mkdir -p "$(BUILD_DIR)/verilator_core_debug_drain"
	@CCACHE_DISABLE=1 PATH="$(TOOLS_PATH)" verilator --binary --timing -Wall \
		-Wno-UNOPTFLAT -Wno-UNUSEDSIGNAL \
		--top-module tb_m32_core_debug_drain \
		--Mdir "$(BUILD_DIR)/verilator_core_debug_drain" \
		$(CORE_DEBUG_DRAIN_TB_SRCS)

$(BUILD_DIR)/tb_m32_core_irq.vvp: $(CORE_IRQ_TB_SRCS)
	@mkdir -p "$(BUILD_DIR)"
	@PATH="$(TOOLS_PATH)" iverilog -g2005-sv -Wall \
		-o "$@" \
		$(CORE_IRQ_TB_SRCS)

$(BUILD_DIR)/verilator_core_irq/Vtb_m32_core_irq: $(CORE_IRQ_TB_SRCS)
	@mkdir -p "$(BUILD_DIR)/verilator_core_irq"
	@CCACHE_DISABLE=1 PATH="$(TOOLS_PATH)" verilator --binary --timing -Wall \
		-Wno-UNOPTFLAT -Wno-UNUSEDSIGNAL \
		--top-module tb_m32_core_irq \
		--Mdir "$(BUILD_DIR)/verilator_core_irq" \
		$(CORE_IRQ_TB_SRCS)

$(BUILD_DIR)/tb_m32_tcm.vvp: $(TCM_TB_SRCS)
	@mkdir -p "$(BUILD_DIR)"
	@PATH="$(TOOLS_PATH)" iverilog -g2005-sv -Wall \
		-o "$@" \
		$(TCM_TB_SRCS)

$(BUILD_DIR)/verilator_tcm/Vtb_m32_tcm: $(TCM_TB_SRCS)
	@mkdir -p "$(BUILD_DIR)/verilator_tcm"
	@CCACHE_DISABLE=1 PATH="$(TOOLS_PATH)" verilator --binary --timing -Wall \
		--top-module tb_m32_tcm \
		--Mdir "$(BUILD_DIR)/verilator_tcm" \
		$(TCM_TB_SRCS)

$(BUILD_DIR)/tb_m32_ifetch_buffer.vvp: $(IFETCH_TB_SRCS)
	@mkdir -p "$(BUILD_DIR)"
	@PATH="$(TOOLS_PATH)" iverilog -g2005-sv -Wall \
		-o "$@" \
		$(IFETCH_TB_SRCS)

$(BUILD_DIR)/verilator_ifetch/Vtb_m32_ifetch_buffer: $(IFETCH_TB_SRCS)
	@mkdir -p "$(BUILD_DIR)/verilator_ifetch"
	@CCACHE_DISABLE=1 PATH="$(TOOLS_PATH)" verilator --binary --timing -Wall \
		--top-module tb_m32_ifetch_buffer \
		--Mdir "$(BUILD_DIR)/verilator_ifetch" \
		$(IFETCH_TB_SRCS)

$(BUILD_DIR)/tb_m32_ifetch_prefetch_buffer.vvp: $(IFETCH_PREFETCH_TB_SRCS)
	@mkdir -p "$(BUILD_DIR)"
	@PATH="$(TOOLS_PATH)" iverilog -g2005-sv -Wall \
		-o "$@" \
		$(IFETCH_PREFETCH_TB_SRCS)

$(BUILD_DIR)/verilator_ifetch_prefetch/Vtb_m32_ifetch_prefetch_buffer: $(IFETCH_PREFETCH_TB_SRCS)
	@mkdir -p "$(BUILD_DIR)/verilator_ifetch_prefetch"
	@CCACHE_DISABLE=1 PATH="$(TOOLS_PATH)" verilator --binary --timing -Wall \
		--top-module tb_m32_ifetch_prefetch_buffer \
		--Mdir "$(BUILD_DIR)/verilator_ifetch_prefetch" \
		$(IFETCH_PREFETCH_TB_SRCS)

$(BUILD_DIR)/tb_m32_ifetch_axi_adapter.vvp: $(IFETCH_AXI_TB_SRCS)
	@mkdir -p "$(BUILD_DIR)"
	@PATH="$(TOOLS_PATH)" iverilog -g2005-sv -Wall \
		-o "$@" \
		$(IFETCH_AXI_TB_SRCS)

$(BUILD_DIR)/verilator_ifetch_axi/Vtb_m32_ifetch_axi_adapter: $(IFETCH_AXI_TB_SRCS)
	@mkdir -p "$(BUILD_DIR)/verilator_ifetch_axi"
	@CCACHE_DISABLE=1 PATH="$(TOOLS_PATH)" verilator --binary --timing -Wall \
		--top-module tb_m32_ifetch_axi_adapter \
		--Mdir "$(BUILD_DIR)/verilator_ifetch_axi" \
		$(IFETCH_AXI_TB_SRCS)

$(BUILD_DIR)/tb_m32_soc_uart.vvp: $(SOC_TB_SRCS)
	@mkdir -p "$(BUILD_DIR)"
	@PATH="$(TOOLS_PATH)" iverilog -g2005-sv -Wall \
		-o "$@" \
		$(SOC_TB_SRCS)

$(BUILD_DIR)/verilator/Vtb_m32_soc_uart: $(SOC_TB_SRCS)
	@mkdir -p "$(BUILD_DIR)/verilator"
	@CCACHE_DISABLE=1 PATH="$(TOOLS_PATH)" verilator --binary --timing -Wall \
		-Wno-UNOPTFLAT -Wno-UNUSEDSIGNAL \
		--top-module tb_m32_soc_uart \
		--Mdir "$(BUILD_DIR)/verilator" \
		$(SOC_TB_SRCS)

$(BUILD_DIR)/verilator_trace/Vtb_m32_soc_uart: $(SOC_TB_SRCS)
	@mkdir -p "$(BUILD_DIR)/verilator_trace"
	@CCACHE_DISABLE=1 PATH="$(TOOLS_PATH)" verilator --binary --timing --trace -Wall \
		-Wno-UNOPTFLAT -Wno-UNUSEDSIGNAL \
		--top-module tb_m32_soc_uart \
		--Mdir "$(BUILD_DIR)/verilator_trace" \
		$(SOC_TB_SRCS)

$(BUILD_DIR)/tb_m32_soc_axi_uart.vvp: $(SOC_AXI_TB_SRCS)
	@mkdir -p "$(BUILD_DIR)"
	@PATH="$(TOOLS_PATH)" iverilog -g2005-sv -Wall \
		-o "$@" \
		$(SOC_AXI_TB_SRCS)

$(BUILD_DIR)/verilator_soc_axi/Vtb_m32_soc_axi_uart: $(SOC_AXI_TB_SRCS)
	@mkdir -p "$(BUILD_DIR)/verilator_soc_axi"
	@CCACHE_DISABLE=1 PATH="$(TOOLS_PATH)" verilator --binary --timing -Wall \
		-Wno-UNOPTFLAT -Wno-UNUSEDSIGNAL \
		--top-module tb_m32_soc_axi_uart \
		--Mdir "$(BUILD_DIR)/verilator_soc_axi" \
		$(SOC_AXI_TB_SRCS)

$(BUILD_DIR)/tb_m32_crc_boot.vvp: $(CRC_BOOT_TB_SRCS)
	@mkdir -p "$(BUILD_DIR)"
	@PATH="$(TOOLS_PATH)" iverilog -g2005-sv -Wall \
		-o "$@" \
		$(CRC_BOOT_TB_SRCS)

$(BUILD_DIR)/verilator_crc_boot/Vtb_m32_crc_boot: $(CRC_BOOT_TB_SRCS)
	@mkdir -p "$(BUILD_DIR)/verilator_crc_boot"
	@CCACHE_DISABLE=1 PATH="$(TOOLS_PATH)" verilator --binary --timing -Wall \
		-Wno-UNOPTFLAT -Wno-UNUSEDSIGNAL \
		--top-module tb_m32_crc_boot \
		--Mdir "$(BUILD_DIR)/verilator_crc_boot" \
		$(CRC_BOOT_TB_SRCS)

$(BUILD_DIR)/tb_m32_soc_axi_debug.vvp: $(SOC_DEBUG_TB_SRCS)
	@mkdir -p "$(BUILD_DIR)"
	@PATH="$(TOOLS_PATH)" iverilog -g2012 -Wall \
		-o "$@" \
		$(SOC_DEBUG_TB_SRCS)

$(BUILD_DIR)/verilator_soc_debug/Vtb_m32_soc_axi_debug: $(SOC_DEBUG_TB_SRCS)
	@mkdir -p "$(BUILD_DIR)/verilator_soc_debug"
	@CCACHE_DISABLE=1 PATH="$(TOOLS_PATH)" verilator --binary --timing -Wall \
		-Wno-UNOPTFLAT -Wno-UNUSEDSIGNAL \
		--top-module tb_m32_soc_axi_debug \
		--Mdir "$(BUILD_DIR)/verilator_soc_debug" \
		$(SOC_DEBUG_TB_SRCS)

$(BUILD_DIR)/tb_m32_uart_axi.vvp: $(AXI_TB_SRCS)
	@mkdir -p "$(BUILD_DIR)"
	@PATH="$(TOOLS_PATH)" iverilog -g2005-sv -Wall \
		-o "$@" \
		$(AXI_TB_SRCS)

$(BUILD_DIR)/verilator/Vtb_m32_uart_axi: $(AXI_TB_SRCS)
	@mkdir -p "$(BUILD_DIR)/verilator"
	@CCACHE_DISABLE=1 PATH="$(TOOLS_PATH)" verilator --binary --timing -Wall \
		-Wno-UNOPTFLAT -Wno-UNUSEDSIGNAL \
		--top-module tb_m32_uart_axi \
		--Mdir "$(BUILD_DIR)/verilator" \
		$(AXI_TB_SRCS)

$(BUILD_DIR)/tb_m32_uart16550.vvp: $(UART16550_TB_SRCS)
	@mkdir -p "$(BUILD_DIR)"
	@PATH="$(TOOLS_PATH)" iverilog -g2005-sv -Wall \
		-o "$@" \
		$(UART16550_TB_SRCS)

$(BUILD_DIR)/verilator_uart16550/Vtb_m32_uart16550: $(UART16550_TB_SRCS)
	@mkdir -p "$(BUILD_DIR)/verilator_uart16550"
	@CCACHE_DISABLE=1 PATH="$(TOOLS_PATH)" verilator --binary --timing -Wall \
		-Wno-UNOPTFLAT -Wno-UNUSEDSIGNAL \
		--top-module tb_m32_uart16550 \
		--Mdir "$(BUILD_DIR)/verilator_uart16550" \
		$(UART16550_TB_SRCS)

$(BUILD_DIR)/tb_m32_gpio_axi.vvp: $(GPIO_AXI_TB_SRCS)
	@mkdir -p "$(BUILD_DIR)"
	@PATH="$(TOOLS_PATH)" iverilog -g2005-sv -Wall \
		-o "$@" \
		$(GPIO_AXI_TB_SRCS)

$(BUILD_DIR)/verilator_gpio_axi/Vtb_m32_gpio_axi: $(GPIO_AXI_TB_SRCS)
	@mkdir -p "$(BUILD_DIR)/verilator_gpio_axi"
	@CCACHE_DISABLE=1 PATH="$(TOOLS_PATH)" verilator --binary --timing -Wall \
		-Wno-UNOPTFLAT -Wno-UNUSEDSIGNAL \
		--top-module tb_m32_gpio_axi \
		--Mdir "$(BUILD_DIR)/verilator_gpio_axi" \
		$(GPIO_AXI_TB_SRCS)

$(BUILD_DIR)/tb_m32_axi_bram.vvp: $(AXI_BRAM_TB_SRCS)
	@mkdir -p "$(BUILD_DIR)"
	@PATH="$(TOOLS_PATH)" iverilog -g2005-sv -Wall \
		-o "$@" \
		$(AXI_BRAM_TB_SRCS)

$(BUILD_DIR)/verilator_axi_bram/Vtb_m32_axi_bram: $(AXI_BRAM_TB_SRCS)
	@mkdir -p "$(BUILD_DIR)/verilator_axi_bram"
	@CCACHE_DISABLE=1 PATH="$(TOOLS_PATH)" verilator --binary --timing -Wall \
		-Wno-UNOPTFLAT -Wno-UNUSEDSIGNAL \
		--top-module tb_m32_axi_bram \
		--Mdir "$(BUILD_DIR)/verilator_axi_bram" \
		$(AXI_BRAM_TB_SRCS)

$(BUILD_DIR)/tb_m32_clint_axi.vvp: $(CLINT_AXI_TB_SRCS)
	@mkdir -p "$(BUILD_DIR)"
	@PATH="$(TOOLS_PATH)" iverilog -g2005-sv -Wall \
		-o "$@" \
		$(CLINT_AXI_TB_SRCS)

$(BUILD_DIR)/verilator_clint_axi/Vtb_m32_clint_axi: $(CLINT_AXI_TB_SRCS)
	@mkdir -p "$(BUILD_DIR)/verilator_clint_axi"
	@CCACHE_DISABLE=1 PATH="$(TOOLS_PATH)" verilator --binary --timing -Wall \
		-Wno-UNOPTFLAT -Wno-UNUSEDSIGNAL \
		--top-module tb_m32_clint_axi \
		--Mdir "$(BUILD_DIR)/verilator_clint_axi" \
		$(CLINT_AXI_TB_SRCS)

$(BUILD_DIR)/tb_m32_plic_axi.vvp: $(PLIC_AXI_TB_SRCS)
	@mkdir -p "$(BUILD_DIR)"
	@PATH="$(TOOLS_PATH)" iverilog -g2005-sv -Wall \
		-o "$@" \
		$(PLIC_AXI_TB_SRCS)

$(BUILD_DIR)/verilator_plic_axi/Vtb_m32_plic_axi: $(PLIC_AXI_TB_SRCS)
	@mkdir -p "$(BUILD_DIR)/verilator_plic_axi"
	@CCACHE_DISABLE=1 PATH="$(TOOLS_PATH)" verilator --binary --timing -Wall \
		-Wno-UNOPTFLAT -Wno-UNUSEDSIGNAL \
		--top-module tb_m32_plic_axi \
		--Mdir "$(BUILD_DIR)/verilator_plic_axi" \
		$(PLIC_AXI_TB_SRCS)

$(BUILD_DIR)/tb_m32_axi_rom.vvp: $(AXI_ROM_TB_SRCS)
	@mkdir -p "$(BUILD_DIR)"
	@PATH="$(TOOLS_PATH)" iverilog -g2005-sv -Wall \
		-o "$@" \
		$(AXI_ROM_TB_SRCS)

$(BUILD_DIR)/verilator_axi_rom/Vtb_m32_axi_rom: $(AXI_ROM_TB_SRCS)
	@mkdir -p "$(BUILD_DIR)/verilator_axi_rom"
	@CCACHE_DISABLE=1 PATH="$(TOOLS_PATH)" verilator --binary --timing -Wall \
		-Wno-UNOPTFLAT -Wno-UNUSEDSIGNAL \
		--top-module tb_m32_axi_rom \
		--Mdir "$(BUILD_DIR)/verilator_axi_rom" \
		$(AXI_ROM_TB_SRCS)

$(BUILD_DIR)/tb_m32_axi_read_arbiter_2x1.vvp: $(AXI_READ_ARB_TB_SRCS)
	@mkdir -p "$(BUILD_DIR)"
	@PATH="$(TOOLS_PATH)" iverilog -g2005-sv -Wall \
		-o "$@" \
		$(AXI_READ_ARB_TB_SRCS)

$(BUILD_DIR)/verilator_axi_read_arb/Vtb_m32_axi_read_arbiter_2x1: $(AXI_READ_ARB_TB_SRCS)
	@mkdir -p "$(BUILD_DIR)/verilator_axi_read_arb"
	@CCACHE_DISABLE=1 PATH="$(TOOLS_PATH)" verilator --binary --timing -Wall \
		-Wno-UNOPTFLAT -Wno-UNUSEDSIGNAL \
		--top-module tb_m32_axi_read_arbiter_2x1 \
		--Mdir "$(BUILD_DIR)/verilator_axi_read_arb" \
		$(AXI_READ_ARB_TB_SRCS)

$(BUILD_DIR)/tb_m32_debug_module_axi.vvp: $(DEBUG_DM_TB_SRCS)
	@mkdir -p "$(BUILD_DIR)"
	@PATH="$(TOOLS_PATH)" iverilog -g2005-sv -Wall \
		-o "$@" \
		$(DEBUG_DM_TB_SRCS)

$(BUILD_DIR)/verilator_debug_dm/Vtb_m32_debug_module_axi: $(DEBUG_DM_TB_SRCS)
	@mkdir -p "$(BUILD_DIR)/verilator_debug_dm"
	@CCACHE_DISABLE=1 PATH="$(TOOLS_PATH)" verilator --binary --timing -Wall \
		-Wno-UNOPTFLAT -Wno-UNUSEDSIGNAL \
		--top-module tb_m32_debug_module_axi \
		--Mdir "$(BUILD_DIR)/verilator_debug_dm" \
		$(DEBUG_DM_TB_SRCS)

$(BUILD_DIR)/tb_m32_lsu_axi_adapter.vvp: $(AXI_LSU_TB_SRCS)
	@mkdir -p "$(BUILD_DIR)"
	@PATH="$(TOOLS_PATH)" iverilog -g2005-sv -Wall \
		-o "$@" \
		$(AXI_LSU_TB_SRCS)

$(BUILD_DIR)/verilator_lsu_axi/Vtb_m32_lsu_axi_adapter: $(AXI_LSU_TB_SRCS)
	@mkdir -p "$(BUILD_DIR)/verilator_lsu_axi"
	@CCACHE_DISABLE=1 PATH="$(TOOLS_PATH)" verilator --binary --timing -Wall \
		-Wno-UNOPTFLAT -Wno-UNUSEDSIGNAL \
		--top-module tb_m32_lsu_axi_adapter \
		--Mdir "$(BUILD_DIR)/verilator_lsu_axi" \
		$(AXI_LSU_TB_SRCS)

$(BUILD_DIR)/tb_m32_axi_interconnect_2x1_priority.vvp: $(AXI_2X1_PRIORITY_TB_SRCS)
	@mkdir -p "$(BUILD_DIR)"
	@PATH="$(TOOLS_PATH)" iverilog -g2005-sv -Wall \
		-o "$@" \
		$(AXI_2X1_PRIORITY_TB_SRCS)

$(BUILD_DIR)/verilator_axi_2x1_priority/Vtb_m32_axi_interconnect_2x1_priority: $(AXI_2X1_PRIORITY_TB_SRCS)
	@mkdir -p "$(BUILD_DIR)/verilator_axi_2x1_priority"
	@CCACHE_DISABLE=1 PATH="$(TOOLS_PATH)" verilator --binary --timing -Wall \
		-Wno-UNOPTFLAT -Wno-UNUSEDSIGNAL \
		--top-module tb_m32_axi_interconnect_2x1_priority \
		--Mdir "$(BUILD_DIR)/verilator_axi_2x1_priority" \
		$(AXI_2X1_PRIORITY_TB_SRCS)

$(BUILD_DIR)/tb_m32_axi_subsystem.vvp: $(AXI_SUBSYSTEM_TB_SRCS)
	@mkdir -p "$(BUILD_DIR)"
	@PATH="$(TOOLS_PATH)" iverilog -g2005-sv -Wall \
		-o "$@" \
		$(AXI_SUBSYSTEM_TB_SRCS)

$(BUILD_DIR)/verilator_axi_subsystem/Vtb_m32_axi_subsystem: $(AXI_SUBSYSTEM_TB_SRCS)
	@mkdir -p "$(BUILD_DIR)/verilator_axi_subsystem"
	@CCACHE_DISABLE=1 PATH="$(TOOLS_PATH)" verilator --binary --timing -Wall \
		-Wno-UNOPTFLAT -Wno-UNUSEDSIGNAL \
		--top-module tb_m32_axi_subsystem \
		--Mdir "$(BUILD_DIR)/verilator_axi_subsystem" \
		$(AXI_SUBSYSTEM_TB_SRCS)

$(BUILD_DIR)/tb_m32_axi_subsystem_3x1.vvp: $(AXI_SUBSYSTEM_3X1_TB_SRCS)
	@mkdir -p "$(BUILD_DIR)"
	@PATH="$(TOOLS_PATH)" iverilog -g2005-sv -Wall \
		-o "$@" \
		$(AXI_SUBSYSTEM_3X1_TB_SRCS)

$(BUILD_DIR)/verilator_axi_subsystem_3x1/Vtb_m32_axi_subsystem_3x1: $(AXI_SUBSYSTEM_3X1_TB_SRCS)
	@mkdir -p "$(BUILD_DIR)/verilator_axi_subsystem_3x1"
	@CCACHE_DISABLE=1 PATH="$(TOOLS_PATH)" verilator --binary --timing -Wall \
		-Wno-UNOPTFLAT -Wno-UNUSEDSIGNAL \
		--top-module tb_m32_axi_subsystem_3x1 \
		--Mdir "$(BUILD_DIR)/verilator_axi_subsystem_3x1" \
		$(AXI_SUBSYSTEM_3X1_TB_SRCS)

$(BUILD_DIR)/tb_m32_axi_xbar_demo.vvp: $(AXI_XBAR_DEMO_TB_SRCS)
	@mkdir -p "$(BUILD_DIR)"
	@PATH="$(TOOLS_PATH)" iverilog -g2005-sv -Wall \
		-o "$@" \
		$(AXI_XBAR_DEMO_TB_SRCS)

$(BUILD_DIR)/verilator_axi_xbar_demo/Vtb_m32_axi_xbar_demo: $(AXI_XBAR_DEMO_TB_SRCS)
	@mkdir -p "$(BUILD_DIR)/verilator_axi_xbar_demo"
	@CCACHE_DISABLE=1 PATH="$(TOOLS_PATH)" verilator --binary --timing -Wall \
		-Wno-UNOPTFLAT -Wno-UNUSEDSIGNAL \
		--top-module tb_m32_axi_xbar_demo \
		--Mdir "$(BUILD_DIR)/verilator_axi_xbar_demo" \
		$(AXI_XBAR_DEMO_TB_SRCS)

# Every (spec -> generated module) pair; extend here when a spec is added.
AXI_XBAR_SPECS := m32_axi_xbar_demo m32_axi_bus

# Regenerate all checked-in crossbars from their YAML specs.
gen-axi-xbar-demo:
	@for name in $(AXI_XBAR_SPECS); do \
		mod=$$(sed -n 's/^module:[[:space:]]*//p' "$(SOC_ROOT)/scripts/examples/$$name.yaml"); \
		python3 "$(AXI_XBAR_GEN)" "$(SOC_ROOT)/scripts/examples/$$name.yaml" \
			"$(SOC_ROOT)/rtl/axi/gen/$$mod.v"; \
	done

# Fail if any checked-in crossbar is stale w.r.t. its YAML spec.
check-axi-xbar-gen:
	@mkdir -p "$(BUILD_DIR)"; \
	for name in $(AXI_XBAR_SPECS); do \
		mod=$$(sed -n 's/^module:[[:space:]]*//p' "$(SOC_ROOT)/scripts/examples/$$name.yaml"); \
		python3 "$(AXI_XBAR_GEN)" "$(SOC_ROOT)/scripts/examples/$$name.yaml" \
			"$(BUILD_DIR)/$$mod.gen.v" >/dev/null; \
		diff -u "$(SOC_ROOT)/rtl/axi/gen/$$mod.v" "$(BUILD_DIR)/$$mod.gen.v" \
			|| { echo "check-axi-xbar-gen: $$mod STALE - run 'make gen-axi-xbar-demo'"; exit 1; }; \
	done; \
	echo "check-axi-xbar-gen: up to date"

test-core: test-core-icarus test-core-verilator

test-core-icarus: $(CORE_TEST_HEX) $(BUILD_DIR)/tb_m32_core_smoke.vvp
	@set -e; \
	for test in $(CORE_PASS_TESTS); do \
		hex="$(BUILD_DIR)/tests/$$test.hex"; \
		hex_words=$$(wc -l < "$$hex"); \
		echo "Icarus: $$test"; \
		cd "$(SOC_ROOT)" && PATH="$(TOOLS_PATH)" vvp "$(BUILD_DIR)/tb_m32_core_smoke.vvp" \
			+test=$$test +hex="$$hex" +hex_words=$$hex_words; \
	done; \
	for test in $(CORE_TRAP_TESTS); do \
		hex="$(BUILD_DIR)/tests/$$test.hex"; \
		hex_words=$$(wc -l < "$$hex"); \
		echo "Icarus: $$test"; \
		case "$$test" in \
			core_trap_instr_misaligned_*) cause=0 ;; \
			core_trap_illegal|core_trap_csr_*) cause=2 ;; \
			core_trap_ebreak) cause=3 ;; \
			core_trap_misaligned_load|core_trap_misaligned_halfword) cause=4 ;; \
			core_trap_misaligned_store*) cause=6 ;; \
			core_trap_ecall) cause=11 ;; \
			*) echo "No expected trap cause mapping for $$test"; exit 1 ;; \
		esac; \
		cd "$(SOC_ROOT)" && PATH="$(TOOLS_PATH)" vvp "$(BUILD_DIR)/tb_m32_core_smoke.vvp" \
			+test=$$test +hex="$$hex" +hex_words=$$hex_words +expect_trap=1 +expect_trap_cause=$$cause; \
	done

test-core-verilator: $(CORE_TEST_HEX) $(BUILD_DIR)/verilator/Vtb_m32_core_smoke
	@set -e; \
	for test in $(CORE_PASS_TESTS); do \
		hex="$(BUILD_DIR)/tests/$$test.hex"; \
		hex_words=$$(wc -l < "$$hex"); \
		echo "Verilator: $$test"; \
		cd "$(SOC_ROOT)" && "$(BUILD_DIR)/verilator/Vtb_m32_core_smoke" \
			+test=$$test +hex="$$hex" +hex_words=$$hex_words; \
	done; \
	for test in $(CORE_TRAP_TESTS); do \
		hex="$(BUILD_DIR)/tests/$$test.hex"; \
		hex_words=$$(wc -l < "$$hex"); \
		echo "Verilator: $$test"; \
		case "$$test" in \
			core_trap_instr_misaligned_*) cause=0 ;; \
			core_trap_illegal|core_trap_csr_*) cause=2 ;; \
			core_trap_ebreak) cause=3 ;; \
			core_trap_misaligned_load|core_trap_misaligned_halfword) cause=4 ;; \
			core_trap_misaligned_store*) cause=6 ;; \
			core_trap_ecall) cause=11 ;; \
			*) echo "No expected trap cause mapping for $$test"; exit 1 ;; \
		esac; \
		cd "$(SOC_ROOT)" && "$(BUILD_DIR)/verilator/Vtb_m32_core_smoke" \
			+test=$$test +hex="$$hex" +hex_words=$$hex_words +expect_trap=1 +expect_trap_cause=$$cause; \
	done

test-csr: test-csr-icarus test-csr-verilator

test-csr-icarus: $(CORE_CSR_HEX) $(BUILD_DIR)/tb_m32_core_csr.vvp
	@set -e; \
	for test in $(CORE_CSR_TESTS); do \
		hex="$(BUILD_DIR)/tests/$$test.hex"; \
		hex_words=$$(wc -l < "$$hex"); \
		extra_args=""; \
		case "$$test" in \
			core_csr_timer_interrupt) extra_args="+timer_irq_cycle=12" ;; \
		esac; \
		echo "Icarus CSR: $$test"; \
		cd "$(SOC_ROOT)" && PATH="$(TOOLS_PATH)" vvp "$(BUILD_DIR)/tb_m32_core_csr.vvp" \
			+test=$$test +hex="$$hex" +hex_words=$$hex_words $$extra_args; \
	done

test-csr-verilator: $(CORE_CSR_HEX) $(BUILD_DIR)/verilator_core_csr/Vtb_m32_core_smoke
	@set -e; \
	for test in $(CORE_CSR_TESTS); do \
		hex="$(BUILD_DIR)/tests/$$test.hex"; \
		hex_words=$$(wc -l < "$$hex"); \
		extra_args=""; \
		case "$$test" in \
			core_csr_timer_interrupt) extra_args="+timer_irq_cycle=12" ;; \
		esac; \
		echo "Verilator CSR: $$test"; \
		cd "$(SOC_ROOT)" && "$(BUILD_DIR)/verilator_core_csr/Vtb_m32_core_smoke" \
			+test=$$test +hex="$$hex" +hex_words=$$hex_words $$extra_args; \
	done

test-m: test-m-icarus test-m-verilator

test-m-icarus: $(CORE_M_HEX) $(BUILD_DIR)/tb_m32_core_smoke.vvp
	@set -e; \
	for test in $(CORE_M_TESTS); do \
		hex="$(BUILD_DIR)/tests/$$test.hex"; \
		hex_words=$$(wc -l < "$$hex"); \
		echo "Icarus RV32M: $$test"; \
		cd "$(SOC_ROOT)" && PATH="$(TOOLS_PATH)" vvp "$(BUILD_DIR)/tb_m32_core_smoke.vvp" \
			+test=$$test +hex="$$hex" +hex_words=$$hex_words; \
	done

test-m-verilator: $(CORE_M_HEX) $(BUILD_DIR)/verilator/Vtb_m32_core_smoke
	@set -e; \
	for test in $(CORE_M_TESTS); do \
		hex="$(BUILD_DIR)/tests/$$test.hex"; \
		hex_words=$$(wc -l < "$$hex"); \
		echo "Verilator RV32M: $$test"; \
		cd "$(SOC_ROOT)" && "$(BUILD_DIR)/verilator/Vtb_m32_core_smoke" \
			+test=$$test +hex="$$hex" +hex_words=$$hex_words; \
	done

test-c: test-c-icarus test-c-verilator

test-c-icarus: $(CORE_C_HEX) $(CORE_C_TRAP_HEX) $(BUILD_DIR)/tb_m32_core_c.vvp
	@set -e; \
	for test in $(CORE_C_TESTS); do \
		hex="$(BUILD_DIR)/tests/$$test.hex"; \
		hex_words=$$(wc -l < "$$hex"); \
		echo "Icarus RV32C: $$test"; \
		cd "$(SOC_ROOT)" && PATH="$(TOOLS_PATH)" vvp "$(BUILD_DIR)/tb_m32_core_c.vvp" \
			+test=$$test +hex="$$hex" +hex_words=$$hex_words; \
	done; \
	for test in $(CORE_C_TRAP_TESTS); do \
		hex="$(BUILD_DIR)/tests/$$test.hex"; \
		hex_words=$$(wc -l < "$$hex"); \
		case "$$test" in \
			core_c_trap_ebreak) cause=3 ;; \
			*) cause=2 ;; \
		esac; \
		echo "Icarus RV32C trap: $$test"; \
		cd "$(SOC_ROOT)" && PATH="$(TOOLS_PATH)" vvp "$(BUILD_DIR)/tb_m32_core_c.vvp" \
			+test=$$test +hex="$$hex" +hex_words=$$hex_words \
			+expect_trap=1 +expect_trap_cause=$$cause; \
	done

test-c-verilator: $(CORE_C_HEX) $(CORE_C_TRAP_HEX) $(BUILD_DIR)/verilator_core_c/Vtb_m32_core_smoke
	@set -e; \
	for test in $(CORE_C_TESTS); do \
		hex="$(BUILD_DIR)/tests/$$test.hex"; \
		hex_words=$$(wc -l < "$$hex"); \
		echo "Verilator RV32C: $$test"; \
		cd "$(SOC_ROOT)" && "$(BUILD_DIR)/verilator_core_c/Vtb_m32_core_smoke" \
			+test=$$test +hex="$$hex" +hex_words=$$hex_words; \
	done; \
	for test in $(CORE_C_TRAP_TESTS); do \
		hex="$(BUILD_DIR)/tests/$$test.hex"; \
		hex_words=$$(wc -l < "$$hex"); \
		case "$$test" in \
			core_c_trap_ebreak) cause=3 ;; \
			*) cause=2 ;; \
		esac; \
		echo "Verilator RV32C trap: $$test"; \
		cd "$(SOC_ROOT)" && "$(BUILD_DIR)/verilator_core_c/Vtb_m32_core_smoke" \
			+test=$$test +hex="$$hex" +hex_words=$$hex_words \
			+expect_trap=1 +expect_trap_cause=$$cause; \
	done

test-compliance: test-compliance-icarus test-compliance-verilator

test-compliance-icarus: $(COMPLIANCE_TEST_HEX) $(BUILD_DIR)/tb_m32_core_smoke.vvp $(BUILD_DIR)/tb_m32_core_c.vvp
	@set -e; \
	for test in $(COMPLIANCE_TESTS); do \
		hex="$(BUILD_DIR)/compliance/$$test.hex"; \
		hex_words=$$(wc -l < "$$hex"); \
		echo "Icarus compliance: $$test"; \
		tb="$(BUILD_DIR)/tb_m32_core_smoke.vvp"; \
		case "$$test" in rv32c/*) tb="$(BUILD_DIR)/tb_m32_core_c.vvp" ;; esac; \
		cd "$(SOC_ROOT)" && PATH="$(TOOLS_PATH)" vvp "$$tb" \
			+test=$$test +hex="$$hex" +hex_words=$$hex_words; \
	done

test-compliance-verilator: $(COMPLIANCE_TEST_HEX) $(BUILD_DIR)/verilator/Vtb_m32_core_smoke $(BUILD_DIR)/verilator_core_c/Vtb_m32_core_smoke
	@set -e; \
	for test in $(COMPLIANCE_TESTS); do \
		hex="$(BUILD_DIR)/compliance/$$test.hex"; \
		hex_words=$$(wc -l < "$$hex"); \
		echo "Verilator compliance: $$test"; \
		tb="$(BUILD_DIR)/verilator/Vtb_m32_core_smoke"; \
		case "$$test" in rv32c/*) tb="$(BUILD_DIR)/verilator_core_c/Vtb_m32_core_smoke" ;; esac; \
		cd "$(SOC_ROOT)" && "$$tb" \
			+test=$$test +hex="$$hex" +hex_words=$$hex_words; \
	done

test-arch-generated: generate-arch-tests test-arch-generated-icarus test-arch-generated-verilator

test-arch-generated-icarus: $(BUILD_DIR)/tb_m32_core_c.vvp
	@if [ ! -d "$(M32_ARCH_TEST_ELF_DIR)" ]; then \
		echo "No generated ACT4 ELF directory: $(M32_ARCH_TEST_ELF_DIR)"; \
		echo "Run make -C soc arch-test-plan for the generation command."; \
		exit 1; \
	fi
	@set -e; \
	found=0; \
	for elf in $$(find "$(M32_ARCH_TEST_ELF_DIR)" -type f -name '*.elf' | sort); do \
		found=1; \
		test=$$(basename "$$elf" .elf); \
		hex="$(M32_ARCH_TEST_HEX_DIR)/$$test.hex"; \
		echo "Icarus arch-test: $$test"; \
		PATH="$(TOOLS_PATH)" bash "$(SOC_ROOT)/scripts/elf_to_hex.sh" "$$elf" "$$hex"; \
		hex_words=$$(wc -l < "$$hex"); \
		cd "$(SOC_ROOT)" && PATH="$(TOOLS_PATH)" vvp "$(BUILD_DIR)/tb_m32_core_c.vvp" \
			+test=$$test +hex="$$hex" +data_hex="$$hex" +hex_words=$$hex_words; \
	done; \
	if [ "$$found" -eq 0 ]; then \
		echo "No generated ACT4 ELF files in $(M32_ARCH_TEST_ELF_DIR)"; \
		exit 1; \
	fi

test-arch-generated-verilator: $(BUILD_DIR)/verilator_core_c/Vtb_m32_core_smoke
	@if [ ! -d "$(M32_ARCH_TEST_ELF_DIR)" ]; then \
		echo "No generated ACT4 ELF directory: $(M32_ARCH_TEST_ELF_DIR)"; \
		echo "Run make -C soc arch-test-plan for the generation command."; \
		exit 1; \
	fi
	@set -e; \
	found=0; \
	for elf in $$(find "$(M32_ARCH_TEST_ELF_DIR)" -type f -name '*.elf' | sort); do \
		found=1; \
		test=$$(basename "$$elf" .elf); \
		hex="$(M32_ARCH_TEST_HEX_DIR)/$$test.hex"; \
		echo "Verilator arch-test: $$test"; \
		PATH="$(TOOLS_PATH)" bash "$(SOC_ROOT)/scripts/elf_to_hex.sh" "$$elf" "$$hex"; \
		hex_words=$$(wc -l < "$$hex"); \
		cd "$(SOC_ROOT)" && "$(BUILD_DIR)/verilator_core_c/Vtb_m32_core_smoke" \
			+test=$$test +hex="$$hex" +data_hex="$$hex" +hex_words=$$hex_words; \
	done; \
	if [ "$$found" -eq 0 ]; then \
		echo "No generated ACT4 ELF files in $(M32_ARCH_TEST_ELF_DIR)"; \
		exit 1; \
	fi

test-axi: test-axi-icarus test-axi-verilator test-debug-dm test-soc-debug test-plic-axi test-uart16550

test-clint-axi: test-clint-axi-icarus test-clint-axi-verilator

test-clint-axi-icarus: $(BUILD_DIR)/tb_m32_clint_axi.vvp
	@cd "$(SOC_ROOT)" && PATH="$(TOOLS_PATH)" vvp "$(BUILD_DIR)/tb_m32_clint_axi.vvp"

test-clint-axi-verilator: $(BUILD_DIR)/verilator_clint_axi/Vtb_m32_clint_axi
	@cd "$(SOC_ROOT)" && "$(BUILD_DIR)/verilator_clint_axi/Vtb_m32_clint_axi"

test-plic-axi: test-plic-axi-icarus test-plic-axi-verilator

test-plic-axi-icarus: $(BUILD_DIR)/tb_m32_plic_axi.vvp
	@cd "$(SOC_ROOT)" && PATH="$(TOOLS_PATH)" vvp "$(BUILD_DIR)/tb_m32_plic_axi.vvp"

test-plic-axi-verilator: $(BUILD_DIR)/verilator_plic_axi/Vtb_m32_plic_axi
	@cd "$(SOC_ROOT)" && "$(BUILD_DIR)/verilator_plic_axi/Vtb_m32_plic_axi"

test-uart16550: test-uart16550-icarus test-uart16550-verilator

test-uart16550-icarus: $(BUILD_DIR)/tb_m32_uart16550.vvp
	@cd "$(SOC_ROOT)" && PATH="$(TOOLS_PATH)" vvp "$(BUILD_DIR)/tb_m32_uart16550.vvp"

test-uart16550-verilator: $(BUILD_DIR)/verilator_uart16550/Vtb_m32_uart16550
	@cd "$(SOC_ROOT)" && "$(BUILD_DIR)/verilator_uart16550/Vtb_m32_uart16550"

test-gpio-axi: test-gpio-axi-icarus test-gpio-axi-verilator

test-gpio-axi-icarus: $(BUILD_DIR)/tb_m32_gpio_axi.vvp
	@cd "$(SOC_ROOT)" && PATH="$(TOOLS_PATH)" vvp "$(BUILD_DIR)/tb_m32_gpio_axi.vvp"

test-gpio-axi-verilator: $(BUILD_DIR)/verilator_gpio_axi/Vtb_m32_gpio_axi
	@cd "$(SOC_ROOT)" && "$(BUILD_DIR)/verilator_gpio_axi/Vtb_m32_gpio_axi"

test-debug-dm: test-debug-dm-icarus test-debug-dm-verilator

test-debug-dm-icarus: $(BUILD_DIR)/tb_m32_debug_module_axi.vvp
	@cd "$(SOC_ROOT)" && PATH="$(TOOLS_PATH)" vvp "$(BUILD_DIR)/tb_m32_debug_module_axi.vvp"

test-debug-dm-verilator: $(BUILD_DIR)/verilator_debug_dm/Vtb_m32_debug_module_axi
	@cd "$(SOC_ROOT)" && "$(BUILD_DIR)/verilator_debug_dm/Vtb_m32_debug_module_axi"

test-soc-debug: test-soc-debug-icarus test-soc-debug-verilator

test-soc-debug-icarus: $(BUILD_DIR)/tb_m32_soc_axi_debug.vvp
	@cd "$(SOC_ROOT)" && PATH="$(TOOLS_PATH)" vvp "$(BUILD_DIR)/tb_m32_soc_axi_debug.vvp"

test-soc-debug-verilator: $(BUILD_DIR)/verilator_soc_debug/Vtb_m32_soc_axi_debug
	@cd "$(SOC_ROOT)" && "$(BUILD_DIR)/verilator_soc_debug/Vtb_m32_soc_axi_debug"

test-axi-icarus: $(BUILD_DIR)/tb_m32_uart_axi.vvp $(BUILD_DIR)/tb_m32_gpio_axi.vvp $(BUILD_DIR)/tb_m32_axi_bram.vvp $(BUILD_DIR)/tb_m32_clint_axi.vvp $(BUILD_DIR)/tb_m32_plic_axi.vvp $(BUILD_DIR)/tb_m32_axi_rom.vvp $(BUILD_DIR)/tb_m32_axi_read_arbiter_2x1.vvp $(BUILD_DIR)/tb_m32_lsu_axi_adapter.vvp $(BUILD_DIR)/tb_m32_axi_interconnect_2x1_priority.vvp $(BUILD_DIR)/tb_m32_axi_subsystem.vvp $(BUILD_DIR)/tb_m32_axi_subsystem_3x1.vvp $(BUILD_DIR)/tb_m32_axi_xbar_demo.vvp $(BUILD_DIR)/tb_m32_debug_module_axi.vvp $(BUILD_DIR)/tb_m32_soc_axi_debug.vvp
	@cd "$(SOC_ROOT)" && PATH="$(TOOLS_PATH)" vvp "$(BUILD_DIR)/tb_m32_uart_axi.vvp"
	@cd "$(SOC_ROOT)" && PATH="$(TOOLS_PATH)" vvp "$(BUILD_DIR)/tb_m32_gpio_axi.vvp"
	@cd "$(SOC_ROOT)" && PATH="$(TOOLS_PATH)" vvp "$(BUILD_DIR)/tb_m32_axi_bram.vvp"
	@cd "$(SOC_ROOT)" && PATH="$(TOOLS_PATH)" vvp "$(BUILD_DIR)/tb_m32_clint_axi.vvp"
	@cd "$(SOC_ROOT)" && PATH="$(TOOLS_PATH)" vvp "$(BUILD_DIR)/tb_m32_plic_axi.vvp"
	@cd "$(SOC_ROOT)" && PATH="$(TOOLS_PATH)" vvp "$(BUILD_DIR)/tb_m32_axi_rom.vvp"
	@cd "$(SOC_ROOT)" && PATH="$(TOOLS_PATH)" vvp "$(BUILD_DIR)/tb_m32_axi_read_arbiter_2x1.vvp"
	@cd "$(SOC_ROOT)" && PATH="$(TOOLS_PATH)" vvp "$(BUILD_DIR)/tb_m32_lsu_axi_adapter.vvp"
	@cd "$(SOC_ROOT)" && PATH="$(TOOLS_PATH)" vvp "$(BUILD_DIR)/tb_m32_axi_interconnect_2x1_priority.vvp"
	@cd "$(SOC_ROOT)" && PATH="$(TOOLS_PATH)" vvp "$(BUILD_DIR)/tb_m32_axi_subsystem.vvp"
	@cd "$(SOC_ROOT)" && PATH="$(TOOLS_PATH)" vvp "$(BUILD_DIR)/tb_m32_axi_subsystem_3x1.vvp"
	@cd "$(SOC_ROOT)" && PATH="$(TOOLS_PATH)" vvp "$(BUILD_DIR)/tb_m32_axi_xbar_demo.vvp"
	@cd "$(SOC_ROOT)" && PATH="$(TOOLS_PATH)" vvp "$(BUILD_DIR)/tb_m32_debug_module_axi.vvp"
	@cd "$(SOC_ROOT)" && PATH="$(TOOLS_PATH)" vvp "$(BUILD_DIR)/tb_m32_soc_axi_debug.vvp"

test-axi-verilator: $(BUILD_DIR)/verilator/Vtb_m32_uart_axi $(BUILD_DIR)/verilator_gpio_axi/Vtb_m32_gpio_axi $(BUILD_DIR)/verilator_axi_bram/Vtb_m32_axi_bram $(BUILD_DIR)/verilator_clint_axi/Vtb_m32_clint_axi $(BUILD_DIR)/verilator_plic_axi/Vtb_m32_plic_axi $(BUILD_DIR)/verilator_axi_rom/Vtb_m32_axi_rom $(BUILD_DIR)/verilator_axi_read_arb/Vtb_m32_axi_read_arbiter_2x1 $(BUILD_DIR)/verilator_lsu_axi/Vtb_m32_lsu_axi_adapter $(BUILD_DIR)/verilator_axi_2x1_priority/Vtb_m32_axi_interconnect_2x1_priority $(BUILD_DIR)/verilator_axi_subsystem/Vtb_m32_axi_subsystem $(BUILD_DIR)/verilator_axi_subsystem_3x1/Vtb_m32_axi_subsystem_3x1 $(BUILD_DIR)/verilator_axi_xbar_demo/Vtb_m32_axi_xbar_demo $(BUILD_DIR)/verilator_debug_dm/Vtb_m32_debug_module_axi $(BUILD_DIR)/verilator_soc_debug/Vtb_m32_soc_axi_debug
	@cd "$(SOC_ROOT)" && "$(BUILD_DIR)/verilator/Vtb_m32_uart_axi"
	@cd "$(SOC_ROOT)" && "$(BUILD_DIR)/verilator_gpio_axi/Vtb_m32_gpio_axi"
	@cd "$(SOC_ROOT)" && "$(BUILD_DIR)/verilator_axi_bram/Vtb_m32_axi_bram"
	@cd "$(SOC_ROOT)" && "$(BUILD_DIR)/verilator_clint_axi/Vtb_m32_clint_axi"
	@cd "$(SOC_ROOT)" && "$(BUILD_DIR)/verilator_plic_axi/Vtb_m32_plic_axi"
	@cd "$(SOC_ROOT)" && "$(BUILD_DIR)/verilator_axi_rom/Vtb_m32_axi_rom"
	@cd "$(SOC_ROOT)" && "$(BUILD_DIR)/verilator_axi_read_arb/Vtb_m32_axi_read_arbiter_2x1"
	@cd "$(SOC_ROOT)" && "$(BUILD_DIR)/verilator_lsu_axi/Vtb_m32_lsu_axi_adapter"
	@cd "$(SOC_ROOT)" && "$(BUILD_DIR)/verilator_axi_2x1_priority/Vtb_m32_axi_interconnect_2x1_priority"
	@cd "$(SOC_ROOT)" && "$(BUILD_DIR)/verilator_axi_subsystem/Vtb_m32_axi_subsystem"
	@cd "$(SOC_ROOT)" && "$(BUILD_DIR)/verilator_axi_subsystem_3x1/Vtb_m32_axi_subsystem_3x1"
	@cd "$(SOC_ROOT)" && "$(BUILD_DIR)/verilator_axi_xbar_demo/Vtb_m32_axi_xbar_demo"
	@cd "$(SOC_ROOT)" && "$(BUILD_DIR)/verilator_debug_dm/Vtb_m32_debug_module_axi"
	@cd "$(SOC_ROOT)" && "$(BUILD_DIR)/verilator_soc_debug/Vtb_m32_soc_axi_debug"

test-sw: test-sw-icarus test-sw-verilator

test-sw-icarus: $(FW_TEST_HEX) $(BUILD_DIR)/tb_m32_soc_uart.vvp
	@set -e; \
	for test in $(FW_DIRECT_TESTS); do \
		hex="$(BUILD_DIR)/sw/$$test.hex"; \
		hex_words=$$(wc -l < "$$hex"); \
		echo "Icarus firmware: $$test"; \
		cd "$(SOC_ROOT)" && PATH="$(TOOLS_PATH)" vvp "$(BUILD_DIR)/tb_m32_soc_uart.vvp" \
			+test=$$test +hex="$$hex" +hex_words=$$hex_words +max_cycles=$(SOC_DIRECT_FW_MAX_CYCLES); \
	done

test-sw-verilator: $(FW_TEST_HEX) $(BUILD_DIR)/verilator/Vtb_m32_soc_uart
	@set -e; \
	for test in $(FW_DIRECT_TESTS); do \
		hex="$(BUILD_DIR)/sw/$$test.hex"; \
		hex_words=$$(wc -l < "$$hex"); \
		echo "Verilator firmware: $$test"; \
		cd "$(SOC_ROOT)" && "$(BUILD_DIR)/verilator/Vtb_m32_soc_uart" \
			+test=$$test +hex="$$hex" +hex_words=$$hex_words +max_cycles=$(SOC_DIRECT_FW_MAX_CYCLES); \
	done

test-sw-vcd: $(FW_TEST_HEX) $(BUILD_DIR)/tb_m32_soc_uart.vvp
	@mkdir -p "$(BUILD_DIR)/waves"
	@hex="$(BUILD_DIR)/sw/uart_hello.hex"; \
	hex_words=$$(wc -l < "$$hex"); \
	echo "Icarus firmware VCD: uart_hello"; \
	cd "$(SOC_ROOT)" && PATH="$(TOOLS_PATH)" vvp "$(BUILD_DIR)/tb_m32_soc_uart.vvp" \
		+test=uart_hello +hex="$$hex" +hex_words=$$hex_words \
		+max_cycles=$(SOC_DIRECT_FW_MAX_CYCLES) +vcd="$(BUILD_DIR)/waves/uart_hello.vcd"

bench-dhrystone: bench-dhrystone-icarus bench-dhrystone-verilator

bench-dhrystone-icarus bench-dhrystone-verilator bench-dhrystone-vcd: DHRYSTONE_LD = $(BENCH_DIR)/m32_bench_tcm.ld
bench-dhrystone-icarus bench-dhrystone-verilator bench-dhrystone-vcd: DHRYSTONE_TEXT_SECTIONS = .text
bench-dhrystone-icarus bench-dhrystone-verilator bench-dhrystone-vcd: DHRYSTONE_DATA_SECTIONS = .rodata .data
bench-dhrystone-icarus bench-dhrystone-verilator bench-dhrystone-vcd: DHRYSTONE_TEXT_HEX_WORDS = 4096
bench-dhrystone-icarus bench-dhrystone-verilator bench-dhrystone-vcd: DHRYSTONE_DATA_HEX_WORDS = 4096

bench-dhrystone-icarus: $(DHRYSTONE_TEXT_HEX) $(DHRYSTONE_DATA_HEX) $(BUILD_DIR)/tb_m32_soc_uart.vvp
	@text_words=$$(wc -l < "$(DHRYSTONE_TEXT_HEX)"); \
	data_words=$$(wc -l < "$(DHRYSTONE_DATA_HEX)"); \
	echo "Icarus benchmark: dhrystone"; \
	cd "$(SOC_ROOT)" && PATH="$(TOOLS_PATH)" vvp "$(BUILD_DIR)/tb_m32_soc_uart.vvp" \
		+test=dhrystone +hex="$(DHRYSTONE_TEXT_HEX)" +hex_words=$$text_words \
		+data_hex="$(DHRYSTONE_DATA_HEX)" +data_hex_words=$$data_words \
		+data_base_word=$(DHRYSTONE_DIRECT_DATA_BASE_WORD) +timeout_cycles=$(BENCH_TIMEOUT_CYCLES)

bench-dhrystone-verilator: $(DHRYSTONE_TEXT_HEX) $(DHRYSTONE_DATA_HEX) $(BUILD_DIR)/verilator/Vtb_m32_soc_uart
	@text_words=$$(wc -l < "$(DHRYSTONE_TEXT_HEX)"); \
	data_words=$$(wc -l < "$(DHRYSTONE_DATA_HEX)"); \
	echo "Verilator benchmark: dhrystone"; \
	cd "$(SOC_ROOT)" && "$(BUILD_DIR)/verilator/Vtb_m32_soc_uart" \
		+test=dhrystone +hex="$(DHRYSTONE_TEXT_HEX)" +hex_words=$$text_words \
		+data_hex="$(DHRYSTONE_DATA_HEX)" +data_hex_words=$$data_words \
		+data_base_word=$(DHRYSTONE_DIRECT_DATA_BASE_WORD) +timeout_cycles=$(BENCH_TIMEOUT_CYCLES)

bench-dhrystone-axi-verilator: DHRYSTONE_LD = $(BENCH_DIR)/m32_bench.ld
bench-dhrystone-axi-verilator: DHRYSTONE_TEXT_SECTIONS = .vector
bench-dhrystone-axi-verilator: DHRYSTONE_DATA_SECTIONS = .text .rodata .data
bench-dhrystone-axi-verilator: DHRYSTONE_TEXT_HEX_WORDS = 2048
bench-dhrystone-axi-verilator: DHRYSTONE_DATA_HEX_WORDS = 16384

bench-dhrystone-axi-verilator: $(DHRYSTONE_TEXT_HEX) $(DHRYSTONE_DATA_HEX) $(BUILD_DIR)/verilator_soc_axi/Vtb_m32_soc_axi_uart
	@text_words=$$(wc -l < "$(DHRYSTONE_TEXT_HEX)"); \
	data_words=$$(wc -l < "$(DHRYSTONE_DATA_HEX)"); \
	echo "Verilator AXI benchmark: dhrystone"; \
	cd "$(SOC_ROOT)" && "$(BUILD_DIR)/verilator_soc_axi/Vtb_m32_soc_axi_uart" \
		+test=dhrystone_axi +hex="$(DHRYSTONE_TEXT_HEX)" +hex_words=$$text_words \
		+data_hex="$(DHRYSTONE_DATA_HEX)" +data_hex_words=$$data_words \
		+data_base_word=$(DHRYSTONE_AXI_DATA_BASE_WORD) +timeout_cycles=$(BENCH_TIMEOUT_CYCLES)

bench-dhrystone-vcd: $(DHRYSTONE_TEXT_HEX) $(DHRYSTONE_DATA_HEX) $(BUILD_DIR)/verilator_trace/Vtb_m32_soc_uart
	@mkdir -p "$(BUILD_DIR)/waves"
	@text_words=$$(wc -l < "$(DHRYSTONE_TEXT_HEX)"); \
	data_words=$$(wc -l < "$(DHRYSTONE_DATA_HEX)"); \
	echo "Verilator benchmark VCD: dhrystone"; \
	cd "$(SOC_ROOT)" && "$(BUILD_DIR)/verilator_trace/Vtb_m32_soc_uart" \
		+test=dhrystone +hex="$(DHRYSTONE_TEXT_HEX)" +hex_words=$$text_words \
		+data_hex="$(DHRYSTONE_DATA_HEX)" +data_hex_words=$$data_words \
		+data_base_word=$(DHRYSTONE_DIRECT_DATA_BASE_WORD) +timeout_cycles=$(BENCH_TIMEOUT_CYCLES) \
		+vcd="$(BUILD_DIR)/waves/dhrystone_iter1.vcd"

test-sw-axi: test-sw-axi-icarus test-sw-axi-verilator test-uart-isr

test-sw-axi-icarus: $(FW_TEST_HEX) $(BUILD_DIR)/tb_m32_soc_axi_uart.vvp
	@set -e; \
	for test in $(FW_AXI_TESTS); do \
		hex="$(BUILD_DIR)/sw/$$test.hex"; \
		hex_words=$$(wc -l < "$$hex"); \
		max_cycles="$(SOC_AXI_FW_MAX_CYCLES)"; \
		if [ "$$test" != "uart_hello" ]; then max_cycles="$(SOC_AXI_IRQ_FW_MAX_CYCLES)"; fi; \
		echo "Icarus AXI firmware: $$test"; \
		cd "$(SOC_ROOT)" && PATH="$(TOOLS_PATH)" vvp "$(BUILD_DIR)/tb_m32_soc_axi_uart.vvp" \
			+test=$$test +hex="$$hex" +hex_words=$$hex_words +max_cycles=$$max_cycles; \
	done

test-sw-axi-verilator: $(FW_TEST_HEX) $(BUILD_DIR)/verilator_soc_axi/Vtb_m32_soc_axi_uart
	@set -e; \
	for test in $(FW_AXI_TESTS); do \
		hex="$(BUILD_DIR)/sw/$$test.hex"; \
		hex_words=$$(wc -l < "$$hex"); \
		max_cycles="$(SOC_AXI_FW_MAX_CYCLES)"; \
		if [ "$$test" != "uart_hello" ]; then max_cycles="$(SOC_AXI_IRQ_FW_MAX_CYCLES)"; fi; \
		echo "Verilator AXI firmware: $$test"; \
		cd "$(SOC_ROOT)" && "$(BUILD_DIR)/verilator_soc_axi/Vtb_m32_soc_axi_uart" \
			+test=$$test +hex="$$hex" +hex_words=$$hex_words +max_cycles=$$max_cycles; \
	done

test-uart-isr: test-uart-isr-icarus test-uart-isr-verilator

test-uart-isr-icarus: $(UART_IRQ_HEX) $(BUILD_DIR)/tb_m32_soc_axi_uart.vvp
	@hex_words=$$(wc -l < "$(UART_IRQ_HEX)"); \
	echo "Icarus AXI firmware: uart_irq_echo"; \
	cd "$(SOC_ROOT)" && PATH="$(TOOLS_PATH)" vvp "$(BUILD_DIR)/tb_m32_soc_axi_uart.vvp" \
		+test=uart_irq_echo +hex="$(UART_IRQ_HEX)" +hex_words=$$hex_words \
		+uart_irq_test=1 +timeout_cycles=5000

test-uart-isr-verilator: $(UART_IRQ_HEX) $(BUILD_DIR)/verilator_soc_axi/Vtb_m32_soc_axi_uart
	@hex_words=$$(wc -l < "$(UART_IRQ_HEX)"); \
	echo "Verilator AXI firmware: uart_irq_echo"; \
	cd "$(SOC_ROOT)" && "$(BUILD_DIR)/verilator_soc_axi/Vtb_m32_soc_axi_uart" \
		+test=uart_irq_echo +hex="$(UART_IRQ_HEX)" +hex_words=$$hex_words \
		+uart_irq_test=1 +timeout_cycles=5000

test-crc-boot-verilator: $(BUILD_DIR)/verilator_crc_boot/Vtb_m32_crc_boot $(CRC_FLASH_BOOT_HEX) $(CRC_BOOT_FLASH_HEX) $(CRC_BOOT_FLASH_BADCRC_HEX)
	@hex_words=$$(wc -l < "$(CRC_FLASH_BOOT_HEX)"); \
	echo "Verilator CRC boot: valid image"; \
	cd "$(SOC_ROOT)" && "$(BUILD_DIR)/verilator_crc_boot/Vtb_m32_crc_boot" \
		+test=crc_boot_valid +hex="$(CRC_FLASH_BOOT_HEX)" +hex_words=$$hex_words \
		+flash_hex="$(CRC_BOOT_FLASH_HEX)" +timeout_cycles=8000000 \
		| awk '{ print } /BOOT: XIP x4/{ xip4 = 1 } /BOOT: CRC OK/{ ok = 1 } /CRC_BOOT_MARKER: 0x00000001/{ marker = 1 } /PASS: crc_boot_valid/{ pass = 1 } END { if (!(xip4 && ok && marker && pass)) exit 1 }'; \
	echo "Verilator CRC boot: bad CRC image"; \
	cd "$(SOC_ROOT)" && "$(BUILD_DIR)/verilator_crc_boot/Vtb_m32_crc_boot" \
		+test=crc_boot_badcrc +hex="$(CRC_FLASH_BOOT_HEX)" +hex_words=$$hex_words \
		+flash_hex="$(CRC_BOOT_FLASH_BADCRC_HEX)" +expect_badcrc=1 +timeout_cycles=8000000 \
		| awk '{ print } /BOOT: XIP x4/{ xip4 = 1 } /BOOT: CRC FAIL/{ fail = 1 } /CRC_BOOT_MARKER: 0xdead0004/{ marker = 1 } /PASS: crc_boot_badcrc/{ pass = 1 } END { if (!(xip4 && fail && marker && pass)) exit 1 }'

test-crc-boot-icarus: $(BUILD_DIR)/tb_m32_crc_boot.vvp $(CRC_FLASH_BOOT_HEX) $(CRC_BOOT_FLASH_HEX) $(CRC_BOOT_FLASH_BADCRC_HEX)
	@hex_words=$$(wc -l < "$(CRC_FLASH_BOOT_HEX)"); \
	echo "Icarus CRC boot: valid image"; \
	cd "$(SOC_ROOT)" && PATH="$(TOOLS_PATH)" vvp "$(BUILD_DIR)/tb_m32_crc_boot.vvp" \
		+test=crc_boot_valid +hex="$(CRC_FLASH_BOOT_HEX)" +hex_words=$$hex_words \
		+flash_hex="$(CRC_BOOT_FLASH_HEX)" +timeout_cycles=8000000 \
		| awk '{ print } /BOOT: XIP x4/{ xip4 = 1 } /BOOT: CRC OK/{ ok = 1 } /CRC_BOOT_MARKER: 0x00000001/{ marker = 1 } /PASS: crc_boot_valid/{ pass = 1 } END { if (!(xip4 && ok && marker && pass)) exit 1 }'; \
	echo "Icarus CRC boot: bad CRC image"; \
	cd "$(SOC_ROOT)" && PATH="$(TOOLS_PATH)" vvp "$(BUILD_DIR)/tb_m32_crc_boot.vvp" \
		+test=crc_boot_badcrc +hex="$(CRC_FLASH_BOOT_HEX)" +hex_words=$$hex_words \
		+flash_hex="$(CRC_BOOT_FLASH_BADCRC_HEX)" +expect_badcrc=1 +timeout_cycles=8000000 \
		| awk '{ print } /BOOT: XIP x4/{ xip4 = 1 } /BOOT: CRC FAIL/{ fail = 1 } /CRC_BOOT_MARKER: 0xdead0004/{ marker = 1 } /PASS: crc_boot_badcrc/{ pass = 1 } END { if (!(xip4 && fail && marker && pass)) exit 1 }'

test-xip-exec-verilator: $(BUILD_DIR)/verilator_crc_boot/Vtb_m32_crc_boot $(XIP_EXEC_BOOT_HEX) $(XIP_EXEC_FLASH_HEX)
	@hex_words=$$(wc -l < "$(XIP_EXEC_BOOT_HEX)"); \
	echo "Verilator XIP execute"; \
	cd "$(SOC_ROOT)" && "$(BUILD_DIR)/verilator_crc_boot/Vtb_m32_crc_boot" \
		+test=xip_exec +hex="$(XIP_EXEC_BOOT_HEX)" +hex_words=$$hex_words \
		+flash_hex="$(XIP_EXEC_FLASH_HEX)" +timeout_cycles=1000000 \
		| awk '{ print } /XIP_EXEC_MARKER: 0x00000001/{ marker = 1 } /PASS: xip_exec/{ pass = 1 } /FAIL: trap/{ trap = 1 } END { if (!(marker && pass) || trap) exit 1 }'

test-xip-exec-icarus: $(BUILD_DIR)/tb_m32_crc_boot.vvp $(XIP_EXEC_BOOT_HEX) $(XIP_EXEC_FLASH_HEX)
	@hex_words=$$(wc -l < "$(XIP_EXEC_BOOT_HEX)"); \
	echo "Icarus XIP execute"; \
	cd "$(SOC_ROOT)" && PATH="$(TOOLS_PATH)" vvp "$(BUILD_DIR)/tb_m32_crc_boot.vvp" \
		+test=xip_exec +hex="$(XIP_EXEC_BOOT_HEX)" +hex_words=$$hex_words \
		+flash_hex="$(XIP_EXEC_FLASH_HEX)" +timeout_cycles=1000000 \
		| awk '{ print } /XIP_EXEC_MARKER: 0x00000001/{ marker = 1 } /PASS: xip_exec/{ pass = 1 } /FAIL: trap/{ trap = 1 } END { if (!(marker && pass) || trap) exit 1 }'

regress: lint check-axi-xbar-gen test-unit test-compliance test-arch-generated test-axi test-sw test-sw-axi test-crc-boot-verilator test-xip-exec-verilator
	@echo "Regression completed."

clean:
	@rm -rf "$(BUILD_DIR)"
