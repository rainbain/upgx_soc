# Setup

## Toolchain Setup
Clone the RISCV Toolchain:
```shell
git clone https://github.com/riscv/riscv-gnu-toolchain
```

Install prerequisites:
```shell
sudo apt-get install autoconf automake autotools-dev curl python3 python3-pip python3-tomli libmpc-dev libmpfr-dev libgmp-dev gawk build-essential bison flex texinfo gperf libtool patchutils bc zlib1g-dev libexpat-dev ninja-build git cmake libglib2.0-dev libslirp-dev libncurses-dev
```

Inside the toolchain folder, configure.
```
./configure \
  --prefix=/opt/riscv \
  --with-arch=rv32imac \
  --with-abi=ilp32 \
  --enable-multilib
```

Install it:
```
sudo make -j$(nproc)
```

Now when you use it, put it in the path:
```
export PATH=/opt/riscv/bin:$PATH
```

## picolibc setup
git clone https://github.com/picolibc/picolibc.git

cmake .. -DCMAKE_TOOLCHAIN_FILE=../../riscv32-unknown-elf.cmake -DCMAKE_INSTALL_PREFIX=../../libc/
