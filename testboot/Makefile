# Toolchain
CC      = riscv32-unknown-elf-gcc
OBJCOPY = riscv32-unknown-elf-objcopy
OBJDUMP = riscv32-unknown-elf-objdump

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
SRCS    = start.S syscalls.c main.c spi_dbg.c  # add your C files here

all: $(TARGET).bin

$(TARGET).elf: $(SRCS)
	$(CC) $(CFLAGS) $(SRCS) -o $@ $(LDFLAGS)

$(TARGET).bin: $(TARGET).elf
	$(OBJCOPY) -O binary $< $@

disasm: $(TARGET).elf
	$(OBJDUMP) -d $<

clean:
	rm -f *.elf *.bin *.mem
