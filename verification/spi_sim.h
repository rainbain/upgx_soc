#pragma once

#include "Vtop_level_sim.h"

#include <mutex>
#include <condition_variable>
#include <vector>

class SpiSim {
    Vtop_level_sim* top_level;

    size_t clock_divider;
    bool dump_hex;

    std::mutex transfer_mtx;
    bool transfer_pending;
    uint8_t* transfer_rx;
    uint8_t* transfer_tx;
    size_t   transfer_len;
    size_t   transfer_current;
    bool     transfer_duplex;
    bool     request_cancled;
    std::condition_variable cv_done;

    public:
        enum class Result {
            OK,
            CANCELLED
        };

        SpiSim(Vtop_level_sim* top_level);

        void posedge();

        Result transfer(uint8_t* tx, uint8_t* rx, size_t len);

        void close();
};