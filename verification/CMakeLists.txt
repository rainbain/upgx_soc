cmake_minimum_required(VERSION 3.15)
project(SoCVerification C CXX)

find_package(verilator HINTS $ENV{VERILATOR_ROOT})
add_executable(verification main.cpp spi.cpp)

set(RTL ${CMAKE_CURRENT_SOURCE_DIR}/../rtl)

set(SV_SOURCES ${RTL}/top_level_sim.sv)

verilate(verification INCLUDE_DIRS 
    ${RTL}/cpu
    ${RTL}/soc
    ${RTL}/sim
 SOURCES ${SV_SOURCES} TRACE)