#pragma once

#include <zmq.hpp>
#include <string>
#include <atomic>

#include "spi_sim.h"

class SpiServer{
    SpiSim* spi;

    zmq::context_t context;
    zmq::socket_t socket;
    std::thread worker;
    std::atomic<bool> running;
    std::string bound_endpoint;

    void worker_thread();

public:
    SpiServer(SpiSim* spi, const std::string& endpoint);

    void close();
};