# RV32I bare-metal build using clang + lld

TARGET  := start
BUILD   := build

ARCH    := rv32i
ABI     := ilp32

CC      := clang
OBJCOPY := llvm-objcopy
OBJDUMP := llvm-objdump
PYTHON  := python3

ELF     := $(BUILD)/$(TARGET).elf
BIN     := $(BUILD)/$(TARGET).bin
MEM     := $(BUILD)/$(TARGET).mem
MAP     := $(BUILD)/$(TARGET).map

CFLAGS := \
	-target riscv32-unknown-elf \
	-march=$(ARCH) \
	-mabi=$(ABI) \
	-nostdlib \
	-Wall -Wextra

LDFLAGS := \
	-fuse-ld=lld \
	-Wl,-T,link.ld \
	-Wl,-Map=$(MAP)

all: $(MEM)

$(BUILD):
	mkdir -p $(BUILD)

$(ELF): $(TARGET).S | $(BUILD)
	$(CC) $(CFLAGS) $(LDFLAGS) -o $@ $<

$(BIN): $(ELF)
	$(OBJCOPY) -O binary $< $@

# Generate Verilog .mem for a 16-bit memory
# (2 bytes per line, little-endian)
$(MEM): $(BIN)
	$(PYTHON) bin2mem.py $< $@ --bytes 2

disasm: $(ELF)
	$(OBJDUMP) -d -M no-aliases $<

clean:
	rm -rf $(BUILD)

.PHONY: all clean disasm