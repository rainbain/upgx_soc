#include "spi.h"

#include <arpa/inet.h>
#include <fcntl.h>
#include <netinet/in.h>
#include <sys/epoll.h>
#include <sys/socket.h>
#include <unistd.h>

#include <stdexcept>
#include <thread>

constexpr int PORT = 9000;

struct SpiNetHeader {
    uint16_t tx_size;
    uint16_t rx_size;
} __attribute__((packed));

void Spi::server_rx(void* buf, size_t len) {
    uint8_t* p = (uint8_t*)buf;
    size_t total = 0;

    while(total < len) {
        ssize_t n = recv(this->server_client, p + total, len - total, 0);
        if(n < 0) {
            throw std::runtime_error("Spi: recv failed.");
        }

        if(n == 0) {
            throw std::runtime_error("Spi: client disconnect.");
        }

        total += n;
    }
}

void Spi::server_tx(const void* buf, size_t len) {
    const uint8_t* p = (uint8_t*)buf;
    size_t total = 0;

    while(total < len) {
        ssize_t n = send(this->server_client, p + total, len - total, 0);

        if(n < 0)
            throw std::runtime_error("Spi: send failed.");
        
            total += n;
    }
}

void Spi::server_loop() {
    try {
        this->server_socket = socket(AF_INET, SOCK_STREAM, 0);
        if(this->server_socket < 0) {
            throw std::runtime_error("Spi: Create socket failed.");
        }

        int opt = 1;
        if(setsockopt(server_socket, SOL_SOCKET, SO_REUSEADDR, &opt, sizeof(opt)) < 0 ){
            throw std::runtime_error("Spi: setsockopt");
        }

        sockaddr_in addr{};
        addr.sin_family = AF_INET;
        addr.sin_addr.s_addr = INADDR_ANY;
        addr.sin_port = htons(PORT);

        if(bind(this->server_socket, (sockaddr*)&addr, sizeof(sockaddr)) < 0) {
            throw std::runtime_error("Spi: Bind socket failed.");
        }

        if(listen(this->server_socket, SOMAXCONN) < 0) {
            throw std::runtime_error("Spi: Listen socket failed.");
        }

        printf("SPI server started on port: %d\n", PORT);

        this->server_client = accept(server_socket, nullptr, nullptr);
        if (server_client < 0) {
            throw std::runtime_error("accept failed");
        }
        printf("SPI server client connected.\n");

        while(this->server_running) {
            SpiNetHeader header;
            this->server_rx(&header, sizeof(header));

            uint32_t tx_length = ntohs(header.tx_size);
            uint32_t rx_length = ntohs(header.rx_size);

            if(tx_length > server_data.size() || rx_length > server_data.size()) {
                throw std::runtime_error("Spi: Network packet over 65535. Not accepting.");
            }

            // Begin TX if needed
            if(tx_length > 0) {
                this->server_rx(server_data.data(), tx_length);

                std::unique_lock<std::mutex> lock(mutex);
                cv.wait(lock, [&] { return (!tx_running && !rx_running) || !server_running; });
                if(!server_running) break;

                server_data_size = tx_length;
                tx_running = true;

                cv.notify_all();
                cv.wait(lock, [&] { return (!tx_running && !rx_running) || !server_running; });
                if(!server_running) break;
            }

            // Run RX if needed
            if(rx_length > 0) {
                // Fake the RX padding
                uint8_t v = 0;
                server_tx(&v, 1);

                rx_length--;
                if(rx_length > 0) {
                    std::unique_lock<std::mutex> lock(mutex);
                    cv.wait(lock, [&] { return (!tx_running && !rx_running) || !server_running; });
                    if(!server_running) break;

                    server_data_size = rx_length;
                    rx_running = true;

                    cv.notify_all();

                    cv.wait(lock, [&] { return (!tx_running && !rx_running) || !server_running; });
                    if(!server_running) break;
                    server_tx(server_data.data(), rx_length);
                }
            }
        }
    }
    catch (const std::exception& e) {
        fprintf(stderr, "SPI server error: %s\n", e.what());
    }
    catch (...) {
        fprintf(stderr, "SPI server error: unknown exception\n");
    }
}

Spi::Spi(Vtop_level_sim* top_level) {
    this->top = top_level;
    this->last_clk = top->clk;
    this->tx_running = false;
    this->rx_running = false;
    this->sck_divider = 0;
    server_data.resize(65535);

    this->server_running = true;
    this->server_thread = std::thread(&Spi::server_loop, this);
}

void Spi::eval() {
    if(!top->rst_n) {
        this->sck_divider = 0;
        this->last_clk = top->clk;
        return;
    }

    // Only do the following logic on the postitive edge
    bool last_clk_old = top->clk;
    this->last_clk = top->clk;
    if((!last_clk_old && top->clk)) {
        return;
    }

    // If no action hold in a reset state
    std::unique_lock<std::mutex> lock(mutex);
    if((!rx_running && !tx_running) || reset_engine) {
        top->spi_mosi = 0;
        top->spi_sck = 1;
        top->spi_cs = 1;
        this->sck_divider = 0;
        this->current = 0;
        this->reset_engine = 0;
        this->counter = 0;
        return;
    } else {
        this->top->spi_cs = 0;
    }

    // Tick SCLK
    this->sck_divider++;
    if(sck_divider < 128) {
        return;
    }
    this->sck_divider = 0;

    top->spi_sck ^= 1;

    if(counter < 16) {
        if((counter & 1) == 0) {
            // Negative Edge, TX
            if(tx_running)
                this->top->spi_mosi = (this->server_data[this->current] >> (7 - (counter/2))) & 1;
        } else {
            // Posative Edge, RX
            if(rx_running) {
                uint8_t bit = 0x80 >> (counter/2);
                uint8_t* v = &this->server_data[this->current];
                *v = this->top->spi_miso ? *v | bit : *v & ~bit;
            }

            // Exit condition
            if(counter == 15) {
                current++;
                if(current < server_data_size) {
                    counter = -1;
                }
            }
        }
    } else {
        this->reset_engine = true;
        this->tx_running = false;
        this->rx_running = false;
        top->spi_sck = 1;
        this->cv.notify_all();
    }
    this->counter++;
}

void Spi::stop() {
    {
        std::unique_lock<std::mutex> lock(mutex);
        server_running = false;
        cv.notify_all();
    }

    // Force any blocking socket calls to return
    if (server_client >= 0) {
        shutdown(server_client, SHUT_RDWR);
        close(server_client);
        server_client = -1;
    }

    if (server_socket >= 0) {
        shutdown(server_socket, SHUT_RDWR);
        close(server_socket);
        server_socket = -1;
    }

    if(server_thread.joinable())
        server_thread.join();
}
