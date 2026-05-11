#
# Tool definitions
#

VERILATOR = verilator
YOSYS     = yosys
NEXTPNR   = nextpnr-ice40
ICEPACK   = icepack

#
# Project
#

TOP        = top_level
DEVICE     = up5k
PACKAGE    = sg48

#
# Directory Structure
#

SRC_DIR    = rtl
TB_DIR     = tb
BUILD_DIR  = build
OBJ_DIR    = $(BUILD_DIR)/obj_dir
CONSTR     = constraints/up5k.pcf

#
# Source file collection
#

SRCS = \
	$(wildcard $(SRC_DIR)/*.sv) \
	$(wildcard $(SRC_DIR)/soc/cpu/*.sv) \
	$(wildcard $(SRC_DIR)/soc/perf/*.sv) \
	$(wildcard $(SRC_DIR)/soc/*.sv) \
	$(wildcard $(SRC_DIR)/memory_interface/*.sv)

SIM_SRCS = \
	$(wildcard $(SRC_DIR)/soc/cpu/*.sv) \
	$(wildcard $(SRC_DIR)/soc/perf/*.sv) \
	$(wildcard $(SRC_DIR)/soc/*.sv) \
	$(wildcard $(SRC_DIR)/sim/*.sv)

#
# Outputs
#

JSON_OUT  = $(BUILD_DIR)/$(TOP).json
ASC_OUT   = $(BUILD_DIR)/$(TOP).asc
BIN_OUT   = $(BUILD_DIR)/$(TOP).bin

all: $(BIN_OUT)

#
# Simulation (Verilator)
#

sim: | $(BUILD_DIR)
ifndef MODULE
	$(error Usage: make sim MODULE=<testbench_name>  e.g. make sim MODULE=soc_cpu_cache)
endif
	$(eval SIM_TOP := $(MODULE)_tb)
	$(eval SIM_EXE := $(OBJ_DIR)/V$(SIM_TOP))
	$(VERILATOR) \
		--cc \
		--binary \
		--trace \
		--build \
		--assert \
		--sv \
		-Wall \
		--timing \
		-CFLAGS "-fcoroutines" \
		-j 4 \
		-top-module $(SIM_TOP) \
		-Mdir $(OBJ_DIR) \
		$(TB_DIR)/$(SIM_TOP).sv $(SIM_SRCS)
	$(OBJ_DIR)/V$(SIM_TOP)

#
# Synthesis
#
$(JSON_OUT): $(SRCS) | $(BUILD_DIR)
	$(YOSYS) -p "synth_ice40 -top $(TOP) -json $@" $(SRCS)

report:
	$(YOSYS) -p " \
		read_verilog -sv $(SRCS); \
		synth_ice40 -top $(TOP) -noflatten; \
		stat; \
	"

#
# Place n route
#
$(ASC_OUT): $(JSON_OUT) $(CONSTR)
	$(NEXTPNR) \
		--$(DEVICE) \
		--package $(PACKAGE) \
		--json $< \
		--pcf $(CONSTR) \
		--asc $@

#
# Bitstream
#
$(BIN_OUT): $(ASC_OUT)
	$(ICEPACK) $< $@

#
# GUI Place n Route
#
gui: $(JSON_OUT)
	$(NEXTPNR) \
		--$(DEVICE) \
		--package $(PACKAGE) \
		--json $(JSON_OUT) \
		--pcf $(CONSTR) \
		--gui

#
# Utils
#

$(BUILD_DIR):
	mkdir -p $(BUILD_DIR)

clean:
	rm -rf $(BUILD_DIR)

.PHONY: all sim clean gui flash

flash: $(BIN_OUT)
	iceprog -S $(BIN_OUT)