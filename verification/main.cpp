#include <stdio.h>

#include "verilated.h"
#include "verilated_vcd_c.h"
#include "Vtop_level_sim.h"

Vtop_level_sim* top;
VerilatedVcdC* tfp;

uint64_t main_time = 0;

void step() {
    top->eval();
    tfp->dump(main_time);
    main_time++;
}

int main(int argc, char** argv) {
    Verilated::commandArgs(argc, argv);
    Verilated::traceEverOn(true);

    // Instantiate the model
    top = new Vtop_level_sim;

    tfp = new VerilatedVcdC;
    top->trace(tfp, 99);
    tfp->open("simulation.vcd");

    // Reset
    top->clk = 0;
    top->rst_n = 0;
    step();

    top->clk = 1;
    step();

    top->clk = 0;
    step();

    top->clk = 1;
    step();

    top->clk = 0;
    top->rst_n = 1;
    step();

    uint8_t gpio_old = 0x0;

    // Clock it
    for(int i = 0; i < 250; i++) {
        top->clk = 1;
        if(top->gpio != gpio_old) {
            gpio_old = top->gpio;
            printf("GPIO: %x\n", gpio_old);
        }

        printf("MOSI: %X\n", top->spi_mosi);

        step();

        top->clk = 0;
        step();
    }

    tfp->close();

    delete tfp;
    delete top;
    return 0;
}