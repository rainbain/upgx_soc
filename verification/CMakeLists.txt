cmake_minimum_required(VERSION 3.15)
project(SoCVerification C CXX)

find_package(verilator HINTS $ENV{VERILATOR_ROOT})
add_executable(verification main.cpp)

set(RTL ${CMAKE_CURRENT_SOURCE_DIR}/../rtl)

verilate(verification SOURCES 
    ${RTL}/top_level_sim.sv
    ${RTL}/soc/soc_top.sv
    ${RTL}/soc/soc_cpu.sv
    ${RTL}/soc/soc_cpu_cache.sv
    ${RTL}/cpu/VexRiscv.sv
    ${RTL}/sim/mem_hyper.sv TRACE)