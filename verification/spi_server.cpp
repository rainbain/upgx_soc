#include "spi_server.h"

#include <zmq.hpp>
#include <thread>

void SpiServer::worker_thread() {
    while(this->running) {
        zmq::message_t tx_msg;
        zmq::message_t rxsize_msg;

        if(!socket.recv(tx_msg))
            continue;
        
        if(!socket.recv(rxsize_msg))
            continue;
        
        if(!running)
            break;
        
        size_t tx_len = tx_msg.size();
        uint32_t rx_size = 0;

        if(rxsize_msg.size() == sizeof(uint32_t))
            memcpy(&rx_size, rxsize_msg.data(), sizeof(uint32_t));
        
        size_t total = tx_len + rx_size;

        std::vector<uint8_t> tx(total, 0);
        std::vector<uint8_t> rx(total, 0);

        memcpy(tx.data(), tx_msg.data(), tx_len);
        
        SpiSim::Result rst = spi->transfer(tx.data(), rx.data(), total);
        if(rst == SpiSim::Result::CANCELLED) {
            socket.send(zmq::buffer("",0), zmq::send_flags::none);
            break;
        }

        std::vector<uint8_t> resp(rx.begin() + tx_len, rx.end());

        socket.send(zmq::buffer(resp), zmq::send_flags::none);
    }
}

SpiServer::SpiServer(SpiSim* spi, const std::string& endpoint)
    : context(1),
      socket(context, ZMQ_REP),
      running(true),
      bound_endpoint(endpoint) {
    this->spi = spi;
    socket.set(zmq::sockopt::rcvtimeo, 100);
    socket.bind(endpoint);
    worker = std::thread(&SpiServer::worker_thread, this);
}

void SpiServer::close() {
    if(!running)
        return;
    
    running = false;

    if(worker.joinable())
        worker.join();
    
    socket.close();
    context.close();
}