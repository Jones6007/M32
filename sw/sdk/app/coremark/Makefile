APP := coremark

COREMARK_DIR := coremark
PORT_DIR := port

SRCS := \
	$(COREMARK_DIR)/core_main.c \
	$(COREMARK_DIR)/core_list_join.c \
	$(COREMARK_DIR)/core_matrix.c \
	$(COREMARK_DIR)/core_state.c \
	$(COREMARK_DIR)/core_util.c \
	$(PORT_DIR)/core_portme.c \
	$(PORT_DIR)/ee_printf.c \
	$(PORT_DIR)/cvt.c \
	../../bsp/src/freertos_runtime.c

INCLUDES := -I$(COREMARK_DIR) -I$(PORT_DIR)
SDK_CFLAGS := -std=gnu99 -O3 -fno-inline-functions -DFLAGS_STR=\"-O3\ -fno-inline-functions\" $(if $(ITERATIONS),-DITERATIONS=$(ITERATIONS),) $(COREMARK_PORT_CFLAGS)
M32_SDK := $(abspath ../..)

include $(M32_SDK)/mk/m32_sdk.mk
