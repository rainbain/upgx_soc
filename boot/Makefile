# Toolchain

CC      = riscv32-unknown-elf-gcc
OBJCOPY = riscv32-unknown-elf-objcopy
OBJDUMP = riscv32-unknown-elf-objdump
PYTHON = python3
BIN2MEM = ./bin2mem.py

# CPU settings

ARCH    = rv32i
ABI     = ilp32

CFLAGS  = -march=$(ARCH) -mabi=$(ABI) -nostdlib -nostartfiles -ffreestanding -O2 -Wall -Wextra

LDFLAGS = -T linker.ld -nostdlib -nostartfiles

TARGET  = bootrom
SRCS    = start.S

all: $(TARGET).bin $(TARGET).mem

$(TARGET).elf: $(SRCS)
	$(CC) $(CFLAGS) $(SRCS) -o $@ $(LDFLAGS)

$(TARGET).bin: $(TARGET).elf
	$(OBJCOPY) -O binary $< $@

$(TARGET).mem: $(TARGET).bin
	$(PYTHON) $(BIN2MEM) $< $@ --bytes 2

disasm: $(TARGET).elf
	$(OBJDUMP) -d $<

clean:
	rm -f *.elf *.bin *.mem
