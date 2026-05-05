#include <stdio.h>

#include "verilated.h"
#include "verilated_vcd_c.h"
#include "Vtop_level_sim.h"

#include "spi_sim.h"
#include "spi_server.h"

#include <csignal>
#include <atomic>

std::atomic<bool> running(true);

void signal_handler(int) {
    running = false;
}

Vtop_level_sim* top;
VerilatedVcdC* tfp;
SpiSim* spi;
SpiServer* server;

uint64_t main_time = 0;

void step() {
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

    spi = new SpiSim(top);
    server = new SpiServer(spi, "tcp://*:5555");

    top->trace(tfp, 2);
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

    int gpio = 0;

    // Clock forever until Ctrl-C
    while (running) {
        top->clk = 1;

        step();

        int new_gpio = top->gpio_out;
        if(new_gpio != gpio) {
            printf("GPIO: %d\n", new_gpio);
        }
        gpio = new_gpio;

        spi->posedge();

        top->clk = 0;
        step();

        usleep(10);
    }

    // Clean shutdown
    tfp->close();
    spi->close();
    server->close();

    delete tfp;
    delete top;

    printf("Exit Clean.\n");
    return 0;
}