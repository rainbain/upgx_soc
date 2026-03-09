# Specify the target system name and processor
set(CMAKE_SYSTEM_NAME Generic)
set(CMAKE_SYSTEM_PROCESSOR riscv32)

# Specify cross compiler
set(CMAKE_C_COMPILER   riscv64-unknown-elf-gcc)
set(CMAKE_CXX_COMPILER riscv64-unknown-elf-g++)
set(CMAKE_ASM_COMPILER riscv64-unknown-elf-gcc)

# Specify compiler flags
set(CMAKE_C_FLAGS        "-march=rv32i -mabi=ilp32 -O2 -Wall -Wextra")
set(CMAKE_CXX_FLAGS      "-march=rv32i -mabi=ilp32 -O2 -Wall -Wextra")
set(CMAKE_ASM_FLAGS      "-march=rv32i -mabi=ilp32")

# Specify linker flags (baremetal, static)
set(CMAKE_EXE_LINKER_FLAGS "-nostartfiles -static")

# Where to find picolibc includes (optional if building picolibc itself)
# set(PICOLIBC_INCLUDE_DIR /path/to/picolibc/include)
# set(PICOLIBC_LIBRARY_DIR /path/to/picolibc/lib)
