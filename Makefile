#
# Tool definitions
#

IVERILOG = iverilog
VVP = vvp
YOSYS    = yosys
NEXTPNR  = nextpnr-ice40
ICEPACK  = icepack

#
# Project
#

TOP = top_level
DEVICE     = up5k
PACKAGE    = sg48

#
# Directory Structure
#

SRC_DIR = rtl
TB_DIR = tb
BUILD_DIR = build
CONSTR = constraints/up5k.pcf


#
# Source file collection
#

SRCS = \
	$(wildcard $(SRC_DIR)/*.sv) \
	$(wildcard $(SRC_DIR)/cpu/*.sv) \
	$(wildcard $(SRC_DIR)/soc/*.sv)
TB   = $(TB_DIR)/test_adder_tb.sv

#
# Outputs
#
SIM_OUT   = $(BUILD_DIR)/sim.out
JSON_OUT  = $(BUILD_DIR)/$(TOP).json
ASC_OUT   = $(BUILD_DIR)/$(TOP).asc
BIN_OUT   = $(BUILD_DIR)/$(TOP).bin

all: $(BIN_OUT)

#
# Simulation rule
#
sim: $(SIM_OUT)
	$(VVP) $(SIM_OUT)

$(SIM_OUT): $(SRCS) $(TB) | $(BUILD_DIR)
	$(IVERILOG) -g2012 -o $@ $(TB) $(SRCS)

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
# Place n route (headless)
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

.PHONY: all sim clean gui


flash: $(BIN_OUT)
	iceprog -S $(BIN_OUT)