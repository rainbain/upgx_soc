.section .text.start
.global _start
.extern main
.extern __libc_init_array
.extern __libc_fini_array

_start:
    /* Stack pointer */
    la   sp, __stack_top

    /* Global pointer — must be set before ANY gp-relative access */
.option push
.option norelax
    la   gp, __global_pointer$
.option pop

    /* Clear .bss */
    la   t0, _bss_start
    la   t1, _bss_end
bss_clear:
    bgeu t0, t1, bss_done
    sw   zero, 0(t0)
    addi t0, t0, 4
    j    bss_clear

bss_done:
    /* picolibc constructors (printf internals, malloc init, etc.) */
    call __libc_init_array

    call main

    /* picolibc destructors */
    call __libc_fini_array

hang:
    j hang

# spi_asm.S
#
# C signatures:
#   uint8_t spi_transfer(uint8_t tx);
#   void    spi_transfer_buf(const uint8_t *tx, uint8_t *rx, uint32_t len);
#
# ABI: rv32i / ilp32
#   a0       = first arg / return value
#   a1, a2   = further args
#   t0       = caller-saved scratch (status poll)
#   a1 (spi_transfer) = SPI_BASE, passed in by caller — but for a clean C
#   interface we hard-code the base inside the function using a3 as a
#   private scratch so the C caller only passes the data byte.

.global spi_transfer
.global spi_transfer_buf

#define SPI_BASE  0x80000600
#define SPI_SR    (0b1100 << 1)
#define SPI_TXDR  (0b1101 << 1)
#define SPI_RXDR  (0b1110 << 1)
#define SPI_SR_TRDY (1 << 4)
#define SPI_SR_RRDY (1 << 3)
#define SPI_SR_TIP  (1 << 7)

# -----------------------------------------------------------------------
# uint8_t spi_transfer(uint8_t tx)
#
# Registers (all caller-saved, no stack frame needed):
#   a0  — tx byte in, rx byte out
#   a1  — SPI_BASE
#   t0  — status scratch
# -----------------------------------------------------------------------
spi_transfer:
    li   a1, SPI_BASE

    # Wait for TRDY
.Ltrdy_wait:
    lbu  t0, SPI_SR(a1)
    andi t0, t0, SPI_SR_TRDY
    beq  t0, x0, .Ltrdy_wait

    # Write TX byte
    sb   a0, SPI_TXDR(a1)

    # Wait for RRDY
.Lrrdy_wait:
    lbu  t0, SPI_SR(a1)
    andi t0, t0, SPI_SR_RRDY
    beq  t0, x0, .Lrrdy_wait

    # Read RX byte into return register
    lbu  a0, SPI_RXDR(a1)

    # Wait for TIP to clear
.Ltip_wait:
    lbu  t0, SPI_SR(a1)
    andi t0, t0, SPI_SR_TIP
    bne  t0, x0, .Ltip_wait

    ret

# -----------------------------------------------------------------------
# void spi_transfer_buf(const uint8_t *tx, uint8_t *rx, uint32_t len)
#
# If rx is NULL, received bytes are discarded.
# If tx is NULL, 0x00 is sent for each byte.
#
# Registers:
#   a0  — tx pointer (or NULL)
#   a1  — rx pointer (or NULL)
#   a2  — length
#   a3  — SPI_BASE
#   a4  — current tx byte / received byte
#   t0  — status scratch
#   t1  — saved a0/a1 across the loop (we need them as pointers)
# -----------------------------------------------------------------------
spi_transfer_buf:
    beq  a2, x0, .Lbuf_done     # nothing to do if len == 0
    li   a3, SPI_BASE

.Lbuf_loop:
    # Load tx byte (or 0x00 if tx is NULL)
    beq  a0, x0, .Lload_zero
    lbu  a4, 0(a0)
    addi a0, a0, 1
    j    .Ltrdy_wait_buf
.Lload_zero:
    li   a4, 0

    # Wait for TRDY
.Ltrdy_wait_buf:
    lbu  t0, SPI_SR(a3)
    andi t0, t0, SPI_SR_TRDY
    beq  t0, x0, .Ltrdy_wait_buf

    # Write TX
    sb   a4, SPI_TXDR(a3)

    # Wait for RRDY
.Lrrdy_wait_buf:
    lbu  t0, SPI_SR(a3)
    andi t0, t0, SPI_SR_RRDY
    beq  t0, x0, .Lrrdy_wait_buf

    # Read RX, store if rx != NULL
    lbu  a4, SPI_RXDR(a3)
    beq  a1, x0, .Ltip_wait_buf
    sb   a4, 0(a1)
    addi a1, a1, 1

    # Wait for TIP to clear
.Ltip_wait_buf:
    lbu  t0, SPI_SR(a3)
    andi t0, t0, SPI_SR_TIP
    bne  t0, x0, .Ltip_wait_buf

    addi a2, a2, -1
    bne  a2, x0, .Lbuf_loop

.Lbuf_done:
    ret

# -----------------------------------------------------------------------
# void spi_init(void)
#
# Mirrors the bootrom SPI configuration sequence exactly.
# Registers:
#   a0  — SPI_BASE
#   a1  — config scratch
# -----------------------------------------------------------------------

#define SPI_BASE  0x80000600
#define SPI_CR0   (0b1000 << 1)
#define SPI_CR1   (0b1001 << 1)
#define SPI_CR2   (0b1010 << 1)
#define SPI_BR    (0b1011 << 1)
#define SPI_CSR   (0b1111 << 1)
#define SPI_CR1_SPE (1 << 7)

.global spi_init
spi_init:
    li   a0, SPI_BASE

    li   a1, 0             # CONFIG_SPI_CR0 = 0
    sb   a1, SPI_CR0(a0)

    li   a1, SPI_CR1_SPE   # CONFIG_SPI_CR1 = SPE only
    sb   a1, SPI_CR1(a0)

    li   a1, 0             # CONFIG_SPI_CR2 = 0
    sb   a1, SPI_CR2(a0)

    li   a1, 0             # CONFIG_SPI_BR  = 0
    sb   a1, SPI_BR(a0)

    li   a1, 0             # CONFIG_SPI_CSR = 0
    sb   a1, SPI_CSR(a0)

    ret