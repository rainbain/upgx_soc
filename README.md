# upgx_soc

Verilator and this verification does not work on Msys, use linux.

# Msys nextpnr setup

1. Follow Github README

cmake .. -DARCH=ice40 -DICESTORM_INSTALL_PREFIX="/mingw64" -DUSE_IPO=OFF -DCMAKE_INSTALL_PREFIX=/mingw64 -DPython3_EXECUTABLE=/mingw64/bin/python3.14.exe -DPython3_LIBRARY=/mingw64/lib/libpython3.14.dll.a -DPython3_INCLUDE_DIR=/mingw64/include/python3.14 -DBUILD_GUI=ON -G "Ninja"# upgx_soc
