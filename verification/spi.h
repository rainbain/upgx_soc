#pragma once

#include <atomic>
#include <thread>
#include <condition_variable>
#include <mutex>
#include <vector>

#include "Vtop_level_sim.h"

class Spi {
    Vtop_level_sim* top;

    bool last_clk;

    int sck_divider;
    int counter;
    size_t current;
    bool reset_engine;

    void start_server(int port = 9000);
    void server_rx(void* buf, size_t len);
    void server_tx(const void* buf, size_t len);
    void server_loop();
    std::atomic<bool> server_running;
    std::thread server_thread;

    bool tx_running;
    int server_socket;
    int server_client;
    bool rx_running;
    std::vector<uint8_t> server_data;
    size_t server_data_size;
    std::condition_variable cv;
    std::mutex mutex;


    
public:
    Spi(Vtop_level_sim* top_level);

    void eval();
    void stop();
};