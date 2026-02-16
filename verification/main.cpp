#include <stdio.h>

#include "verilated.h"
#include "verilated_vcd_c.h"
#include "Vtop_level_sim.h"

#include "spi.h"

#include <csignal>
#include <atomic>

std::atomic<bool> running(true);

void signal_handler(int) {
    running = false;
}

Vtop_level_sim* top;
VerilatedVcdC* tfp;
Spi* spi;

uint64_t main_time = 0;

void step() {
    spi->eval();
    top->eval();
    tfp->dump(main_time);
    main_time++;
}

int main(int argc, char** argv) {
    std::signal(SIGINT, signal_handler);

    Verilated::commandArgs(argc, argv);
    Verilated::traceEverOn(true);

    // Instantiate the model
    top = new Vtop_level_sim;

    tfp = new VerilatedVcdC;
    top->trace(tfp, 2);
    tfp->open("simulation.vcd");

    spi = new Spi(top);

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

    bool led = 0;

    // Clock forever until Ctrl-C
    while (running) {
        top->clk = 1;
        if(top->gpio_led != led) {
            printf("LED: %s\n", top->gpio_led ? "ON" : "OFF");
            led = top->gpio_led;
        }

        step();

        top->clk = 0;
        step();

        usleep(10);
    }

    // Clean shutdown
    spi->stop();
    tfp->close();

    delete tfp;
    delete top;

    printf("Exit Clean.\n");
    return 0;
}