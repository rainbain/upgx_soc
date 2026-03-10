# Toolchain
CC      = riscv32-unknown-elf-gcc
OBJCOPY = riscv32-unknown-elf-objcopy
OBJDUMP = riscv32-unknown-elf-objdump
PYTHON = python3
BIN2MEM = ./bin2mem.py

# CPU settings
ARCH    = rv32i
ABI     = ilp32

# picolibc paths (local)
PICOLIBC_INC = libc/include
PICOLIBC_LIB = libc/lib

# Compiler flags
CFLAGS  = -march=$(ARCH) -mabi=$(ABI) -O2 -Wall -Wextra -I$(PICOLIBC_INC)

# Linker flags
LDFLAGS = -T linker.ld -nostartfiles -static -L$(PICOLIBC_LIB) -lc -lm

TARGET  = testboot
SRCS    = start.S syscalls.c main.c spi_dbg.c

all: $(TARGET).bin $(TARGET).mem

$(TARGET).elf: $(SRCS)
	$(CC) $(CFLAGS) $(SRCS) -o $@ $(LDFLAGS)

$(TARGET).bin: $(TARGET).elf
	$(OBJCOPY) -O binary $< $@

$(TARGET).mem: $(TARGET).bin
	$(PYTHON) $(BIN2MEM) --bytes 2 $< $@

disasm: $(TARGET).elf
	$(OBJDUMP) -d $<

clean:
	rm -f *.elf *.bin *.mem
