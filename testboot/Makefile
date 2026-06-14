# Toolchain
CC      = riscv32-unknown-elf-gcc
OBJCOPY = riscv32-unknown-elf-objcopy
OBJDUMP = riscv32-unknown-elf-objdump
PYTHON  = python3
BIN2MEM = ./bin2mem.py

# CPU settings
ARCH    = rv32i
ABI     = ilp32

# picolibc paths (local)
PICOLIBC_INC = libc/include
PICOLIBC_LIB = libc/lib

# Compiler flags
CFLAGS  = -march=$(ARCH) -mabi=$(ABI) -O2 -Wall -Wextra \
          -I$(PICOLIBC_INC) \
          -ffunction-sections -fdata-sections

# Linker flags — order matters: -lc before -lgcc
LDFLAGS = -T linker.ld \
          -nostartfiles \
          -static \
          -L$(PICOLIBC_LIB) \
          -lc -lm -lgcc \
          -Wl,--gc-sections

BUILD   = build
TARGET  = $(BUILD)/testboot
SRCS    = start.S syscalls.c main.c spi.c

all: $(BUILD) $(TARGET).bin $(TARGET).mem

$(BUILD):
	mkdir -p $(BUILD)

$(TARGET).elf: $(SRCS)
	$(CC) $(CFLAGS) $(SRCS) -o $@ $(LDFLAGS)

$(TARGET).bin: $(TARGET).elf
	$(OBJCOPY) -O binary $< $@

$(TARGET).mem: $(TARGET).bin
	$(PYTHON) $(BIN2MEM) --bytes 2 $< $@

disasm: $(TARGET).elf
	$(OBJDUMP) -d $(TARGET).elf

clean:
	rm -rf $(BUILD)