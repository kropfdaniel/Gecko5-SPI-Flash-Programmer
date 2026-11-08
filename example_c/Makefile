BUILD_DIR ?= build
CROSS_COMPILE ?= riscv64-unknown-elf-
CC := $(CROSS_COMPILE)gcc
OBJCOPY := $(CROSS_COMPILE)objcopy

CFLAGS ?= -march=rv32i -mabi=ilp32 -O2 -ffreestanding -nostartfiles -nostdlib
LDFLAGS ?= -T linker.ld

ELF := $(BUILD_DIR)/firmware.elf
BIN := $(BUILD_DIR)/firmware.bin

.PHONY: all elf bin clean

all: bin

$(BUILD_DIR):
	mkdir -p $@

$(ELF): start.S main.c linker.ld | $(BUILD_DIR)
	$(CC) $(CFLAGS) $(LDFLAGS) start.S main.c -o $@

$(BIN): $(ELF)
	$(OBJCOPY) -O binary $< $@

elf: $(ELF)
bin: $(BIN)

clean:
	rm -rf $(BUILD_DIR)
