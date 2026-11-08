TOP ?= flash_programmer
BUILD_DIR ?= build
LPF ?= gecko5.lpf
THREADS ?= 7
GHDL_FLAGS ?= --std=08

VHDL_DIR ?= vhdl
VHDL_FILES := $(addprefix $(VHDL_DIR)/,edgeDetector.vhdl genClockDiv.vhdl firmware_pkg.vhdl flash_programmer.vhdl)

JSON := $(BUILD_DIR)/$(TOP).json
CONFIG := $(BUILD_DIR)/$(TOP).config
BIT := $(BUILD_DIR)/$(TOP).bit

.PHONY: all synth pnr bit prog info timing clean

all: bit

$(BUILD_DIR):
	mkdir -p $@

$(JSON): $(VHDL_FILES) | $(BUILD_DIR)
	rm -f $(BUILD_DIR)/work-obj08.cf
	ghdl -i $(GHDL_FLAGS) --workdir=$(BUILD_DIR) $(VHDL_FILES)
	ghdl -m $(GHDL_FLAGS) --workdir=$(BUILD_DIR) -o $(BUILD_DIR)/$(TOP) $(TOP)
	yosys -m ghdl.so -p "ghdl $(GHDL_FLAGS) --workdir=$(BUILD_DIR) $(TOP); synth_ecp5 -top $(TOP) -json $@"

$(CONFIG): $(JSON) $(LPF)
	nextpnr-ecp5 --threads $(THREADS) --timing-allow-fail --85k --package CABGA381 \
		--json $< --lpf $(LPF) --textcfg $@ --log $(BUILD_DIR)/nextpnr.log

$(BIT): $(CONFIG)
	ecppack --compress --freq 62.0 --input $< --bit $@

synth: $(JSON)
pnr: $(CONFIG)
bit: $(BIT)

prog: $(BIT)
	openFPGALoader $<

timing:
	@if test -f $(BUILD_DIR)/nextpnr.log; then \
		grep -E 'Max frequency for clock' $(BUILD_DIR)/nextpnr.log | tail -n 1; \
		grep -E 'Total LUT4s:|Total DFFs:|DP16KD:|MULT18X18D:' $(BUILD_DIR)/nextpnr.log | head -n 4 | sed 's/^Info: *//' || true; \
	else \
		echo "run 'make' first"; \
	fi

clean:
	rm -rf $(BUILD_DIR)
