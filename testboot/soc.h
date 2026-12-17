#pragma once

#include <stdint.h>

/* ============================================================
 * Base Addresses
 * ============================================================ */

#define SPI_BASE            (0x80000600UL)
#define GPIO_BASE           (0x80000400UL)
#define FRONTEND_MMIO_BASE  (0x80000800UL)  /* TODO: confirm base address */

/* ============================================================
 * SPI Peripheral
 * ============================================================ */

typedef struct
{
    volatile uint16_t RESERVED0[6]; /* 0x00–0x17 */
    volatile uint16_t IRQ;          /* 0x18 */
    volatile uint16_t IRQEN;        /* 0x1C */
    volatile uint16_t CR0;          /* 0x20 */
    volatile uint16_t CR1;          /* 0x24 */
    volatile uint16_t CR2;          /* 0x28 */
    volatile uint16_t BR;           /* 0x2C */
    volatile uint16_t SR;           /* 0x30 */
    volatile uint16_t TXDR;         /* 0x34 */
    volatile uint16_t RXDR;         /* 0x38 */
    volatile uint16_t CSR;          /* 0x3C */
} SPI_TypeDef;


/* SPI instance */
#define SPI    ((SPI_TypeDef *) SPI_BASE)


/* ============================================================
 * SPI Register Bit Definitions
 * ============================================================ */

/* ---------- CR0 ---------- */
#define SPI_CR0_TLEAD_Pos        0U
#define SPI_CR0_TLEAD_Msk        (0x7UL << SPI_CR0_TLEAD_Pos)
#define SPI_CR0_TLEAD(x)         (((x) & 0x7UL) << SPI_CR0_TLEAD_Pos)

#define SPI_CR0_TTRAIL_Pos       3U
#define SPI_CR0_TTRAIL_Msk       (0x7UL << SPI_CR0_TTRAIL_Pos)
#define SPI_CR0_TTRAIL(x)        (((x) & 0x7UL) << SPI_CR0_TTRAIL_Pos)

#define SPI_CR0_TIDLE_Pos        6U
#define SPI_CR0_TIDLE_Msk        (0x3UL << SPI_CR0_TIDLE_Pos)
#define SPI_CR0_TIDLE(x)         (((x) & 0x3UL) << SPI_CR0_TIDLE_Pos)


/* ---------- CR1 ---------- */
#define SPI_CR1_SPE              (1UL << 7)
#define SPI_CR1_WKUPEN_USR       (1UL << 6)
#define SPI_CR1_WKUPEN_CFG       (1UL << 5)
#define SPI_CR1_TXEDGE           (1UL << 4)


/* ---------- CR2 ---------- */
#define SPI_CR2_MSTRSPI          (1UL << 7)
#define SPI_CR2_MCSHSPI          (1UL << 6)
#define SPI_CR2_SDBRE            (1UL << 5)
#define SPI_CR2_CPOLSPI          (1UL << 2)
#define SPI_CR2_CPHSPI           (1UL << 1)
#define SPI_CR2_LSB              (1UL << 0)


/* ---------- BR ---------- */
#define SPI_BR_DIV_Pos           0U
#define SPI_BR_DIV_Msk           (0x3FUL << SPI_BR_DIV_Pos)
#define SPI_BR_DIV(x)            (((x) & 0x3FUL) << SPI_BR_DIV_Pos)


/* ---------- CSR ---------- */
#define SPI_CSR_CSN_Pos          0U
#define SPI_CSR_CSN_Msk          (0xFUL << SPI_CSR_CSN_Pos)
#define SPI_CSR_CSN(x)           (((x) & 0xFUL) << SPI_CSR_CSN_Pos)


/* ---------- SR ---------- */
#define SPI_SR_TIP               (1UL << 7)
#define SPI_SR_BUSY              (1UL << 6)
#define SPI_SR_TRDY              (1UL << 4)
#define SPI_SR_RRDY              (1UL << 3)
#define SPI_SR_ROE               (1UL << 1)
#define SPI_SR_MDF               (1UL << 0)


/* ============================================================
 * GPIO Peripheral
 * ============================================================ */

typedef struct
{
    volatile uint16_t DIR;      /* 0x00 */
    volatile uint16_t IN;       /* 0x04 */  /* padding word per perf_address stride */
    volatile uint16_t OUT;      /* 0x08 */
} GPIO_TypeDef;


/* GPIO instance */
#define GPIO   ((GPIO_TypeDef *) GPIO_BASE)


/* ============================================================
 * Frontend MMIO
 * ============================================================
 *
 *   perf_address   Byte offset   Register              Access
 *   0x00           0x00          CTRL                  R/W
 *   0x01           0x02          DEBUG_MEM_REQ         W
 *   0x02           0x04          DEBUG_MEM_DATA_LOW    R/W
 *   0x03           0x06          DEBUG_MEM_DATA_HIGH   R/W
 *
 * ============================================================ */

typedef struct
{
    volatile uint16_t CTRL;             /* 0x00 — control / status */
    volatile uint16_t DEBUG_MEM_REQ;    /* 0x02 — debug memory request */
    volatile uint16_t DEBUG_MEM_LOW;    /* 0x04 — debug memory data [15:0] */
    volatile uint16_t DEBUG_MEM_HIGH;   /* 0x06 — debug memory data [31:16] */
} FRONTEND_MMIO_TypeDef;

/* Frontend MMIO instance */
#define FRONTEND_MMIO  ((FRONTEND_MMIO_TypeDef *) FRONTEND_MMIO_BASE)


/* ============================================================
 * Frontend MMIO Register Bit Definitions
 * ============================================================ */

/* ---------- CTRL (0x00) ----------
 *
 *  Write:
 *    [0]  local_rst_n — 0 = hold GPU frontend in reset, 1 = release
 *
 *  Read:
 *    [0]  local_rst_n — current reset state
 *    [1]  ls_halted   — load/store unit has halted
 */
#define FRONTEND_CTRL_RST_N_Pos      0U
#define FRONTEND_CTRL_RST_N          (1UL << FRONTEND_CTRL_RST_N_Pos)

#define FRONTEND_CTRL_LS_HALTED_Pos  1U
#define FRONTEND_CTRL_LS_HALTED      (1UL << FRONTEND_CTRL_LS_HALTED_Pos)


/* ---------- DEBUG_MEM_REQ (0x02) — write only ----------
 *
 *  [7:0]  addr   — debug memory address
 *  [8]    wren   — 0 = read, 1 = write
 *
 *  Writing this register triggers a debug memory transaction.
 *  For writes, preload DEBUG_MEM_LOW / DEBUG_MEM_HIGH first.
 *  For reads, poll DEBUG_MEM_LOW / DEBUG_MEM_HIGH after.
 */
#define FRONTEND_DEBUG_MEM_ADDR_Pos  0U
#define FRONTEND_DEBUG_MEM_ADDR_Msk  (0xFFUL << FRONTEND_DEBUG_MEM_ADDR_Pos)
#define FRONTEND_DEBUG_MEM_ADDR(x)   (((x) & 0xFFUL) << FRONTEND_DEBUG_MEM_ADDR_Pos)

#define FRONTEND_DEBUG_MEM_WREN_Pos  8U
#define FRONTEND_DEBUG_MEM_WREN      (1UL << FRONTEND_DEBUG_MEM_WREN_Pos)


/* ---------- DEBUG_MEM_LOW / DEBUG_MEM_HIGH (0x04 / 0x06) ----------
 *
 *  Together these form a 32-bit debug memory data word.
 *  Write both halves before issuing a write request.
 *  Read both halves after issuing a read request.
 *
 *  Helper macro to compose / decompose the full 32-bit value:
 */
#define FRONTEND_DEBUG_MEM_DATA(hi, lo)  ((((uint32_t)(hi)) << 16) | ((uint32_t)(lo)))