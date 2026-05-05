#include "spi_sim.h"

#include <iostream>

SpiSim::SpiSim(Vtop_level_sim* top_level) {
    this->top_level = top_level;
    this->transfer_pending = false;
    this->clock_divider = 0;
    this->dump_hex = true;
}

void SpiSim::posedge() {
    this->top_level->spi_sim_transfer = false;

    // clk / 32
    this->clock_divider++;
    if(clock_divider == 128) {
        this->clock_divider = 0;
    } else {
        return;
    }

    std::unique_lock lock(transfer_mtx);

    // If no request, then your done
    if(!this->transfer_pending)
        return;
    
    // Transfer
    if(this->transfer_current < this->transfer_len) {
        this->top_level->spi_sim_transfer = true;
        this->top_level->spi_sim_rx = this->transfer_tx[this->transfer_current];
        this->transfer_rx[this->transfer_current] = this->top_level->spi_sim_tx;
        this->transfer_current++;
    }

    if(transfer_current >= this->transfer_len) {
        this->transfer_pending = false;
        this->cv_done.notify_all();
    }
}

SpiSim::Result SpiSim::transfer(uint8_t* tx, uint8_t* rx, size_t len) {
    std::unique_lock lock(transfer_mtx);

    // Wait for previous request to finish
    cv_done.wait(lock, [this] { return !this->transfer_pending; });

    // Set up this transfer
    this->transfer_pending = true;
    this->transfer_rx = rx;
    this->transfer_tx = tx;
    this->transfer_len = len;
    this->transfer_current = 0;
    this->transfer_duplex = false;

    // Wait for the hardware thread to finish this transfer
    cv_done.wait(lock, [this] { return !this->transfer_pending; });

    // If requested, dump TX/RX in hex
    if (dump_hex) {
        std::cout << "[SPI Transfer] TX:";
        for (size_t i = 0; i < len; ++i)
            std::cout << " " << std::hex << std::uppercase
                      << static_cast<int>(tx[i]);
        std::cout << "\n";

        std::cout << "[SPI Transfer] RX:";
        for (size_t i = 0; i < len; ++i)
            std::cout << " " << std::hex << std::uppercase
                      << static_cast<int>(rx[i]);
        std::cout << "\n";
    }

    if (this->request_cancled)
        return Result::CANCELLED;
    else
        return Result::OK;
}

void SpiSim::close() {
    this->request_cancled = true;
    cv_done.notify_all();
}