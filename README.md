# upgx_soc

Verilator and this verification does not work on Msys, use linux.

# Msys nextpnr setup

1. Follow Github README

cmake .. -DARCH=ice40 -DICESTORM_INSTALL_PREFIX="/mingw64" -DUSE_IPO=OFF -DCMAKE_INSTALL_PREFIX=/mingw64 -DPython3_EXECUTABLE=/mingw64/bin/python3.14.exe -DPython3_LIBRARY=/mingw64/lib/libpython3.14.dll.a -DPython3_INCLUDE_DIR=/mingw64/include/python3.14 -DBUILD_GUI=ON -G "Ninja"# upgx_soc


# VexRISCV Generation
```
# Copy your GenSmallest.scala into the VexRiscv source tree
cp GenUpgx.scala VexRiscv/src/main/scala/vexriscv/demo/GenUpgx.scala

# Run the generator
cd VexRiscv
sbt "runMain vexriscv.demo.GenUpgx"

# This produces cpu0.yaml and VexRiscv.v in the VexRiscv/ directory
# Copy the result to your rtl location
cp VexRiscv.v ../rtl/soc/cpu/VexRiscv.sv
```