import struct
import struct
 
# DSP Operations
class DSP:
    NOP           = 0b000
    MUL           = 0b001      # R  +=  A * B (signed)
    MULU          = 0b010      # R  =  A * B (unsigned)
    MULPREA       = 0b011      # R  =  A * B + (A << 31)
    MULPREB       = 0b100      # R  =  A * B + (B << 16)
    RECIPIDXS1616 = 0b101      # I  = 1 / R
    RECIPIDXS32   = 0b110      # I  = 1 / R
    MINMAX        = 0b111
 
class RFmt:
    LOWER32       = 0b00
    UPPER32       = 0b01
    RECIPROCAL    = 0b10
    SPECIAL       = 0b11
 
# Matrix Inputs to DSP
class Mat:
    G0 = 0b00
    G1 = 0b01
    G2 = 0b10
    G3 = 0b11
 
# Vector Inputs to DSP
class Vec:
    X = 0b00
    Y = 0b01
    Z = 0b10
    W = 0b11
 
# Load Store Engine Opcodes
class LS:
    CTRL = 0b000   # FMT3 control operations
    LDM  = 0b001   # Matrix load   FMT0  G[R] = MEM[MTX_BASE | A]
    LDV  = 0b010   # Vector load   FMT0  V[R] = MEM[VTX_BASE | A]
    ST   = 0b011   # Store         FMT2  MEM[VTX_BASE | A] = FORMAT(R)
    SETM = 0b100   # Set MTX_BASE  FMT1
    SETV = 0b101   # Set VTX_BASE  FMT1
    SETS = 0b110   # Set STORE_BASE FMT1
    LDR  = 0b111   # Load with result  FMT4  V[R]=FORMAT(R) or G[R]=FORMAT(R)
 
# Functions
class LSFunc:
    NOP  = 0b000
    HALT = 0b001
 
# Vector or matrix register field (RR, 2-bit) — used by FMT0
class Reg:
    XYP0 = 0b00
    ZWP0 = 0b01
    XYP1 = 0b10
    ZWP1 = 0b11
    
    G0 = 0b00
    G1 = 0b01
    G2 = 0b10
    G3 = 0b11
 
 
def _dsp_byte(op: int, clear: int, aa: int, bb: int) -> int:
    assert 0 <= op    <= 0b111,  f"DSP opcode out of range: {op}"
    assert 0 <= clear <= 1,      f"DSP clear flag out of range: {clear}"
    assert 0 <= aa    <= 0b11,   f"DSP aa field out of range: {aa}"
    assert 0 <= bb    <= 0b11,   f"DSP bb field out of range: {bb}"
    return (op << 5) | (clear << 4) | (aa << 2) | bb
 
def _ls_fmt0(op: int, addr: int, reg: int) -> int:
    assert 0 <= op   <= 0b111, f"LS opcode out of range: {op}"
    assert 0 <= addr <= 0b111, f"FMT0 address out of range (3-bit): {addr}"
    assert 0 <= reg  <= 0b11,  f"FMT0 register out of range: {reg}"
    return (op << 5) | (addr << 2) | reg
 
def _ls_fmt1(op: int, addr: int) -> int:
    assert 0 <= op   <= 0b111,   f"LS opcode out of range: {op}"
    assert 0 <= addr <= 0b11111, f"FMT1 address out of range (5-bit): {addr}"
    return (op << 5) | addr
 
def _ls_fmt2(op: int, addr: int, fmt: int) -> int:
    assert 0 <= op   <= 0b111, f"LS opcode out of range: {op}"
    assert 0 <= addr <= 0b111, f"FMT2 address out of range (3-bit): {addr}"
    assert 0 <= fmt  <= 0b11,  f"FMT2 format out of range: {fmt}"
    return (op << 5) | (addr << 2) | fmt
 
def _ls_fmt3(op: int, func: int, reg: int) -> int:
    assert 0 <= op   <= 0b111, f"LS opcode out of range: {op}"
    assert 0 <= func <= 0b111, f"FMT3 function out of range (3-bit): {func}"
    assert 0 <= reg  <= 0b11,  f"FMT3 register out of range: {reg}"
    return (op << 5) | (func << 2) | reg
 
def _ls_fmt4(op: int, is_matrix: int, reg: int, fmt: int) -> int:
    """FMT4: OOOFRR FF  — flag selects vector (0) or matrix (1), RR is register, FF is format."""
    assert 0 <= op        <= 0b111, f"LS opcode out of range: {op}"
    assert 0 <= is_matrix <= 1,     f"FMT4 is_matrix flag out of range: {is_matrix}"
    assert 0 <= reg       <= 0b11,  f"FMT4 register out of range: {reg}"
    assert 0 <= fmt       <= 0b11,  f"FMT4 format out of range: {fmt}"
    return (op << 5) | (is_matrix << 4) | (reg << 2) | fmt
 
def _word(dsp_byte: int, ls_byte: int) -> int:
    """Pack DSP (upper) and LS (lower) bytes into a 16-bit word."""
    assert 0 <= dsp_byte <= 0xFF
    assert 0 <= ls_byte  <= 0xFF
    return (dsp_byte << 8) | ls_byte
 
 
# --------------------------------------------------------------------------
# DSP INSTRUCTION LISTINGS:
 
def dsp_nop() -> int:
    return _dsp_byte(DSP.NOP, 0, 0, 0)
 
def dsp_mul(mat: int, vec: int) -> int:
    """Multiply: R = mat * vec  (clears accumulator)."""
    return _dsp_byte(DSP.MUL, 1, vec, mat)
 
def dsp_mula(mat: int, vec: int) -> int:
    """Multiply-accumulate: R += mat * vec."""
    return _dsp_byte(DSP.MUL, 0, vec, mat)
 
def dsp_mulu(mat: int, vec: int) -> int:
    """Multiply unsigned: R = mat * vec (unsigned)"""
    return _dsp_byte(DSP.MULU, 0, vec, mat)
 
def dsp_mulprea(mat: int, vec: int) -> int:
    """Multiply preload A: R = mat * vec + (vec << 32)"""
    return _dsp_byte(DSP.MULPREA, 0, vec, mat)
 
def dsp_mulpreb(mat: int, vec: int) -> int:
    """Multiply preload A: R = mat * vec + (mat << 16)"""
    return _dsp_byte(DSP.MULPREB, 0, vec, mat)
 
def dsp_recips1616(mat: int) -> int:
    """Generate reciprocal in Q16:16 format, I = 1 / mat"""
    return _dsp_byte(DSP.RECIPIDXS1616, 0, 0, mat)
 
def dsp_recips32(mat: int) -> int:
    """Generate reciprocal in 32 bit int format, I = 1 / mat"""
    return _dsp_byte(DSP.RECIPIDXS32, 0, 0, mat)

def dsp_minmaxc(mat: int) -> int:
    """Accumulate the min and max of a value into special with clear"""
    return _dsp_byte(DSP.MINMAX, 1, 0, mat)

def dsp_minmax(mat: int) -> int:
    """Accumulate the min and max of a value into special"""
    return _dsp_byte(DSP.MINMAX, 0, 0, mat)
 
# --------------------------------------------------------------------------
# LS  INSTRUCTION LISTINGS:
 
# Active base registers (set by ls_setm / ls_setv / ls_sets)
_mtx_base  = None
_vtx_base  = None
_store_base = None
 
 
# Converts a normal, word address, into the 3-bit immediate for FMT0.
# Address adder layout:
#   BBBBB 0 RR  <- base (bits 7-3), zero, register (bits 1-0)
# + 000 AAA 00  <- 3-bit immediate shifted left 2
#
# Base selects one of 32 eight-word sections.
# Immediate steps through 4-word offsets (16-word window).
# Register picks one of 4 words within the step.
def ls_address(addr: int, base: int, reg: int) -> int:
    base_contrib = (base << 3) | reg  # BBBBB0RR
    diff = addr - base_contrib
    if diff < 0 or diff % 4 != 0:
        raise ValueError(f"Address 0x{addr:02X} unreachable with base=0b{base:05b}, reg={reg}")
    imm = diff >> 2
    if imm >= 8:
        raise ValueError(f"Address 0x{addr:02X} out of range for base=0b{base:05b}, reg={reg}")
    return imm
 
 
# Converts a normal, word address, into the 3-bit immediate for ST (FMT2).
# Store address layout is direct — no adder:
#   BBBBBAAA
# Lower 3 bits are the immediate; upper 5 must match the store base.
def ls_st_address(addr: int) -> int:
    assert _store_base is not None, "ls_sets() not called"
    if (addr >> 3) != _store_base:
        raise ValueError(f"Address 0x{addr:02X} not within store base 0b{_store_base:05b}")
    return addr & 0b111
 
 
def ls_nop() -> int:
    return _ls_fmt3(LS.CTRL, LSFunc.NOP, 0)

def ls_halt() -> int:
    return _ls_fmt3(LS.CTRL, LSFunc.HALT, 0)
 
def ls_ldm(addr: int, reg: int) -> int:
    """Load matrix: G[reg] = MEM[MTX_BASE | addr]."""
    assert _mtx_base is not None, "ls_setm() not called"
    imm = ls_address(addr, _mtx_base, reg)
    return _ls_fmt0(LS.LDM, imm, reg)
 
def ls_ldv(addr: int, reg: int) -> int:
    """Load vector: V[reg] = MEM[VTX_BASE | addr]."""
    assert _vtx_base is not None, "ls_setv() not called"
    imm = ls_address(addr, _vtx_base, reg)
    return _ls_fmt0(LS.LDV, imm, reg)
 
def ls_st(addr: int, fmt: int) -> int:
    """Store: MEM[STORE_BASE | addr] = FORMAT(fmt)."""
    imm = ls_st_address(addr)
    return _ls_fmt2(LS.ST, imm, fmt)
 
def ls_setm(addr: int) -> int:
    """Set matrix base address."""
    global _mtx_base
    _mtx_base = addr >> 3
    return _ls_fmt1(LS.SETM, _mtx_base)
 
def ls_setv(addr: int) -> int:
    """Set vector base address."""
    global _vtx_base
    _vtx_base = addr >> 3
    return _ls_fmt1(LS.SETV, _vtx_base)
 
def ls_sets(addr: int) -> int:
    """Set store base address."""
    global _store_base
    _store_base = addr >> 3
    return _ls_fmt1(LS.SETS, _store_base)
 
def ls_ldvr(reg: int, fmt: int) -> int:
    """Load vector with result: V[reg] = FORMAT(result).
    
    Captures the DSP result register in the given format and writes it
    into vector register V[reg]. Flag bit = 0 selects vector destination.
    """
    return _ls_fmt4(LS.LDR, 0, reg, fmt)
 
def ls_ldmr(reg: int, fmt: int) -> int:
    """Load matrix with result: G[reg] = FORMAT(result).
    
    Captures the DSP result register in the given format and writes it
    into matrix register G[reg]. Flag bit = 1 selects matrix destination.
    """
    return _ls_fmt4(LS.LDR, 1, reg, fmt)
 
 
# -- Pairing --
 
def compile(word) -> bytearray:
    out = bytearray()
    out.append((word >> 8) & 0xFF)
    out.append(word & 0xFF)
    return out
 
 
def pair(dsp: int, ls: int) -> int:
    """Combine a DSP byte and a LS byte into a single 16-bit instruction word."""
    return compile(_word(dsp, ls))
 
def nop() -> int:
    """Full NOP — both halves idle."""
    return pair(dsp_nop(), ls_nop())
 
# --------------------------------------------------------------------------
# Conversions
def fixed_s1616(x: float) -> int:
    """Convert a float to S16:16 fixed-point (32-bit two's complement)."""
    return int(round(x * 65536)) & 0xFFFFFFFF

# --------------------------------------------------------------------------
# Code

# CODE TIMING CONSTRAINTS
# You must wait 1 cycle before using a loaded value in a DSP operation
# Ie
# ldv X, 0x0
# nop
# mul X, G0
#
# You must wait 3 cycle before storing a DSP result
# I.e.
# mul X, G0
# nop
# nop
# nop
# ST 0x0
#
# 9 gap instructions for 16 bit reciprocals.
# 17 gap instructions for 32 bit reciprocals

# Memory Layout
VERTEX_0_IN_POS_XY     = 0x00
VERTEX_0_IN_POS_ZW     = 0x01
VERTEX_1_IN_POS_XY     = 0x02
VERTEX_1_IN_POS_ZW     = 0x03
VERTEX_2_IN_POS_XY     = 0x04
VERTEX_2_IN_POS_ZW     = 0x05

MVP_MATRIX_R0C0        = 0x10
MVP_MATRIX_R0C1        = 0x11
MVP_MATRIX_R0C2        = 0x12
MVP_MATRIX_R0C3        = 0x13
MVP_MATRIX_R1C0        = 0x14
MVP_MATRIX_R1C1        = 0x15
MVP_MATRIX_R1C2        = 0x16
MVP_MATRIX_R1C3        = 0x17
MVP_MATRIX_R2C0        = 0x18
MVP_MATRIX_R2C1        = 0x19
MVP_MATRIX_R2C2        = 0x1A
MVP_MATRIX_R2C3        = 0x1B
MVP_MATRIX_R3C0        = 0x1C
MVP_MATRIX_R3C1        = 0x1D
MVP_MATRIX_R3C2        = 0x1E
MVP_MATRIX_R3C3        = 0x1F

TMP_VERTEX0_POS_X      = 0x20
TMP_VERTEX1_POS_X      = 0x21
TMP_VERTEX2_POS_X      = 0x22
TMP_VERTEX2_RECIP      = 0x23
TMP_VERTEX0_POS_Y      = 0x24
TMP_VERTEX1_POS_Y      = 0x25
TMP_VERTEX2_POS_Y      = 0x26
TMP_VERTEX1_RECIP      = 0x27
TMP_VERTEX0_POS_Z      = 0x28
TMP_VERTEX1_POS_Z      = 0x29
TMP_VERTEX2_POS_Z      = 0x2A
TMP_VERTEX0_RECIP      = 0x2B
TMP_VERTEX0_POS_W      = 0x2C
TMP_VERTEX1_POS_W      = 0x2D
TMP_VERTEX2_POS_W      = 0x2E
TMP_CONSTANT_ONE       = 0x2F

TMP_VIEWPORT_R0C0_R0C1  = 0x30
TMP_VIEWPORT_R1C0_R1C1  = 0x31
TMP_VIEWPORT_R2C0_R2C1  = 0x32
TMP_CONSTANT_ONE_NEGONE = 0x33

TMP2_VERTEX2_POS_X     = 0x40
TMP2_VERTEX2_POS_Y     = 0x41
TMP2_VERTEX2_POS_Z     = 0x42

TMP2_VERTEX1_POS_X     = 0x44
TMP2_VERTEX1_POS_Y     = 0x45
TMP2_VERTEX1_POS_Z     = 0x46

TMP2_VERTEX0_POS_X     = 0x48
TMP2_VERTEX0_POS_Y     = 0x49
TMP2_VERTEX0_POS_Z     = 0x4A
TMP2_CONSTANT_ONE      = 0x4B

RASTERIZER_DW0_DX      = 0x50
RASTERIZER_DW0_DY      = 0x51
RASTERIZER_DW1_DX      = 0x52
RASTERIZER_DW1_DY      = 0x53
RASTERIZER_DW2_DX      = 0x54
RASTERIZER_DW2_DY      = 0x55
RASTERIZER_MINMAX_X    = 0x56
RASTERIZER_MINMAX_Y    = 0x57
RASTERIZER_MINX_AX     = 0x58
RASTERIZER_MINX_BX     = 0x59
RASTERIZER_MINX_CX     = 0x5A
RASTERIZER_MINY_AY     = 0x5B
RASTERIZER_MINY_BY     = 0x5C
RASTERIZER_MINY_CY     = 0x5D
RASTERIZER_RECIP_AREA  = 0x5E

RASTERIZER_W0_I        = 0x60
RASTERIZER_W1_I        = 0x61
RASTERIZER_W2_I        = 0x62


TMP2_CONSTANT_ONE_NEGONE_1 = 0x6A
TMP2_CONSTANT_ONE_NEGONE_2 = 0x6B

def build_microcode():
    o = bytearray()

    # Triangle Position Transform
    # pos * mvp
    # Speculatively computes reciprocals in the background.
    # This is going to be a lot, im so sorry

    # Calculate V0.W, V1.W, V2.W
    # V0.W = M.R3C0 * V0.X + M.R3C1 * V0.Y + M.R3C2 * V0.Z + M.R3C3 * V0.W
    # V1.W = M.R3C0 * V1.X + M.R3C1 * V1.Y + M.R3C2 * V1.Z + M.R3C3 * V1.W
    # V2.W = M.R3C0 * V2.X + M.R3C1 * V2.Y + M.R3C2 * V2.Z + M.R3C3 * V2.W
    # Preloads R2C1, R2C2, 
    o += pair(dsp_nop(), ls_setv(VERTEX_0_IN_POS_XY))
    o += pair(dsp_nop(), ls_setm(MVP_MATRIX_R0C0))
    o += pair(dsp_nop(), ls_ldv(VERTEX_0_IN_POS_XY, Reg.XYP0))
    o += pair(dsp_nop(), ls_ldm(MVP_MATRIX_R3C0, Reg.G0))
    o += pair(dsp_nop(), ls_ldm(MVP_MATRIX_R3C1, Reg.G1))
    o += pair(dsp_mul(Mat.G0, Vec.X), ls_ldv(VERTEX_0_IN_POS_ZW, Reg.ZWP0))
    o += pair(dsp_mula(Mat.G1, Vec.Y), ls_ldm(MVP_MATRIX_R3C2, Reg.G2))
    o += pair(dsp_nop(), ls_ldm(MVP_MATRIX_R3C3, Reg.G3))
    o += pair(dsp_mula(Mat.G2, Vec.Z), ls_ldv(VERTEX_1_IN_POS_XY, Reg.XYP1))
    o += pair(dsp_mula(Mat.G3, Vec.W), ls_ldv(VERTEX_1_IN_POS_ZW, Reg.ZWP1))
    o += pair(dsp_mul(Mat.G0, Vec.X), ls_sets(TMP_VERTEX0_POS_Z))
    o += pair(dsp_mula(Mat.G1, Vec.Y), ls_ldv(VERTEX_2_IN_POS_XY, Reg.XYP0))
    o += pair(dsp_mula(Mat.G2, Vec.Z), ls_ldv(VERTEX_2_IN_POS_ZW, Reg.ZWP0))
    o += pair(dsp_mula(Mat.G3, Vec.W), ls_st(TMP_VERTEX0_POS_W, RFmt.LOWER32))
    o += pair(dsp_mul(Mat.G0, Vec.X), ls_ldm(TMP_VERTEX0_POS_W, Reg.G0))
    o += pair(dsp_mula(Mat.G1, Vec.Y), ls_ldm(MVP_MATRIX_R2C2, Reg.G2))
    o += pair(dsp_mula(Mat.G2, Vec.Z), ls_ldm(MVP_MATRIX_R2C3, Reg.G3))
    o += pair(dsp_mula(Mat.G3, Vec.W), ls_st(TMP_VERTEX1_POS_W, RFmt.LOWER32))
    o += pair(dsp_recips1616(Mat.G0), ls_ldm(MVP_MATRIX_R2C0, Reg.G0))

    # Calculate V0.Z, V1.Z, V2.Z
    # V0.Z = M.R2C0 * V0.X + M.R2C1 * V0.Y + M.R2C2 * V0.Z + M.R2C3 * V0.W
    # V1.Z = M.R2C0 * V1.X + M.R2C1 * V1.Y + M.R2C2 * V1.Z + M.R2C3 * V1.W
    # V2.Z = M.R2C0 * V2.X + M.R2C1 * V2.Y + M.R2C2 * V2.Z + M.R2C3 * V2.W
    # Preloads for next round, R1C0, R1C1
    o += pair(dsp_mul(Mat.G2, Vec.Z), ls_ldm(MVP_MATRIX_R2C1, Reg.G1))
    o += pair(dsp_mula(Mat.G3, Vec.W), ls_ldv(VERTEX_1_IN_POS_ZW, Reg.ZWP1))
    o += pair(dsp_mula(Mat.G0, Vec.X), ls_ldv(VERTEX_1_IN_POS_XY, Reg.XYP1))
    o += pair(dsp_mula(Mat.G1, Vec.Y), ls_st(TMP_VERTEX2_POS_W, RFmt.LOWER32))
    o += pair(dsp_mul(Mat.G0, Vec.X), ls_nop())
    o += pair(dsp_mula(Mat.G1, Vec.Y), ls_ldv(VERTEX_0_IN_POS_XY, Reg.XYP0))
    o += pair(dsp_mula(Mat.G2, Vec.Z), ls_ldv(VERTEX_0_IN_POS_ZW, Reg.ZWP0))
    o += pair(dsp_mula(Mat.G3, Vec.W), ls_st(TMP_VERTEX2_POS_Z, RFmt.LOWER32))
    o += pair(dsp_mul(Mat.G0, Vec.X), ls_ldm(MVP_MATRIX_R1C0, Mat.G0))
    o += pair(dsp_mula(Mat.G1, Vec.Y), ls_st(TMP_VERTEX0_RECIP, RFmt.RECIPROCAL))
    o += pair(dsp_mula(Mat.G2, Vec.Z), ls_ldm(TMP_VERTEX1_POS_W, Mat.G1))
    o += pair(dsp_mula(Mat.G3, Vec.W), ls_st(TMP_VERTEX1_POS_Z, RFmt.LOWER32))
    o += pair(dsp_recips1616(Mat.G1), ls_ldm(MVP_MATRIX_R1C1, Mat.G1))

    # Calculate V0.Y, V1.Y, V2.Y
    # V0.Y = M.R1C0 * V0.X + M.R1C1 * V0.Y + M.R1C2 * V0.Z + M.R1C3 * V0.W
    # V1.Y = M.R1C0 * V1.X + M.R1C1 * V1.Y + M.R1C2 * V1.Z + M.R1C3 * V1.W
    # V2.Y = M.R1C0 * V2.X + M.R1C1 * V2.Y + M.R1C2 * V2.Z + M.R1C3 * V2.W
    # Preloads for next round, R0C0, R0C2
    o += pair(dsp_mul(Mat.G0, Vec.X), ls_ldm(MVP_MATRIX_R1C2, Mat.G2))
    o += pair(dsp_mula(Mat.G1, Vec.Y), ls_ldm(MVP_MATRIX_R1C3, Mat.G3))
    o += pair(dsp_mula(Mat.G2, Vec.Z), ls_ldv(VERTEX_1_IN_POS_XY, Reg.XYP1))
    o += pair(dsp_mula(Mat.G3, Vec.W), ls_st(TMP_VERTEX0_POS_Z, RFmt.LOWER32))
    o += pair(dsp_mul(Mat.G0, Vec.X), ls_ldv(VERTEX_1_IN_POS_ZW, Reg.ZWP1))
    o += pair(dsp_mula(Mat.G1, Vec.Y), ls_sets(TMP_VERTEX0_POS_X))
    o += pair(dsp_mula(Mat.G2, Vec.Z), ls_ldv(VERTEX_2_IN_POS_XY, Reg.XYP0))
    o += pair(dsp_mula(Mat.G3, Vec.W), ls_st(TMP_VERTEX0_POS_Y, RFmt.LOWER32))
    o += pair(dsp_mul(Mat.G0, Vec.X), ls_ldv(VERTEX_2_IN_POS_ZW, Reg.ZWP0))
    o += pair(dsp_mula(Mat.G1, Vec.Y), ls_st(TMP_VERTEX1_RECIP, RFmt.RECIPROCAL))
    o += pair(dsp_mula(Mat.G2, Vec.Z), ls_ldm(TMP_VERTEX2_POS_W, Mat.G2))
    o += pair(dsp_mula(Mat.G3, Vec.W), ls_st(TMP_VERTEX1_POS_Y, RFmt.LOWER32))
    o += pair(dsp_recips1616(Mat.G2), ls_ldm(MVP_MATRIX_R0C0, Reg.G0))
    o += pair(dsp_nop(), ls_ldm(MVP_MATRIX_R0C2, Mat.G2))

    # Calculate V0.X, V1.X, V2.X
    # V0.X = M.R0C0 * V0.X + M.R0C1 * V0.Y + M.R0C2 * V0.Z + M.R0C3 * V0.W
    # V1.X = M.R0C0 * V1.X + M.R0C1 * V1.Y + M.R0C2 * V1.Z + M.R0C3 * V1.W
    # V2.X = M.R0C0 * V2.X + M.R0C1 * V2.Y + M.R0C2 * V2.Z + M.R0C3 * V2.W
    o += pair(dsp_mul(Mat.G0, Vec.X), ls_ldm(MVP_MATRIX_R0C1, Mat.G1))
    o += pair(dsp_mula(Mat.G2, Vec.Z), ls_ldm(MVP_MATRIX_R0C3, Mat.G3))
    o += pair(dsp_mula(Mat.G1, Vec.Y), ls_ldv(VERTEX_1_IN_POS_XY, Reg.XYP1))
    o += pair(dsp_mula(Mat.G3, Vec.W), ls_st(TMP_VERTEX2_POS_Y, RFmt.LOWER32))
    o += pair(dsp_mul(Mat.G0, Vec.X), ls_ldv(VERTEX_1_IN_POS_ZW, Reg.ZWP1))
    o += pair(dsp_mula(Mat.G1, Vec.Y), ls_ldv(VERTEX_0_IN_POS_XY, Reg.XYP0))
    o += pair(dsp_mula(Mat.G2, Vec.Z), ls_ldv(VERTEX_0_IN_POS_ZW, Reg.ZWP0))
    o += pair(dsp_mula(Mat.G3, Vec.W), ls_st(TMP_VERTEX2_POS_X, RFmt.LOWER32))
    o += pair(dsp_mul(Mat.G0, Vec.X), ls_st(TMP_VERTEX2_RECIP, RFmt.RECIPROCAL))
    o += pair(dsp_mula(Mat.G1, Vec.Y), ls_setv(TMP_VERTEX0_POS_X))
    o += pair(dsp_mula(Mat.G2, Vec.Z), ls_ldv(TMP_VERTEX2_RECIP, Reg.ZWP1))
    o += pair(dsp_mula(Mat.G3, Vec.W), ls_st(TMP_VERTEX1_POS_X, RFmt.LOWER32))

    #
    # Perspective Divide
    # And viewporting
    o += pair(dsp_nop(), ls_ldm(TMP_VERTEX2_POS_X, Reg.G2))
    o += pair(dsp_nop(), ls_ldm(TMP_VERTEX2_POS_Y, Reg.G2))
    o += pair(dsp_mulu(Mat.G2, Vec.Z), ls_ldm(TMP_VERTEX2_POS_Z, Reg.G2))
    o += pair(dsp_mulu(Mat.G2, Vec.Z), ls_st(TMP_VERTEX0_POS_X, RFmt.LOWER32))
    o += pair(dsp_mulu(Mat.G2, Vec.Z), ls_ldm(TMP_CONSTANT_ONE, Reg.G3))
    o += pair(dsp_nop(), ls_ldv(TMP_VIEWPORT_R0C0_R0C1, Reg.XYP0))
    o += pair(dsp_nop(), ls_ldmr(Reg.G0, RFmt.UPPER32))
    o += pair(dsp_nop(), ls_ldmr(Reg.G1, RFmt.UPPER32))
    o += pair(dsp_nop(), ls_sets(TMP2_VERTEX2_POS_X))
    o += pair(dsp_mul(Mat.G0, Vec.X), ls_ldv(TMP_VIEWPORT_R1C0_R1C1, Reg.ZWP0))
    o += pair(dsp_mula(Mat.G3, Vec.Y), ls_ldmr(Reg.G2, RFmt.UPPER32))
    o += pair(dsp_mul(Mat.G1, Vec.Z), ls_ldv(TMP_VIEWPORT_R2C0_R2C1, Reg.XYP1))
    o += pair(dsp_mula(Mat.G3, Vec.W), ls_ldv(TMP_VERTEX1_RECIP, Reg.ZWP1))
    o += pair(dsp_mul(Mat.G2, Vec.X), ls_ldm(TMP_VERTEX1_POS_Z, Reg.G1))
    o += pair(dsp_mula(Mat.G3, Vec.Y), ls_st(TMP2_VERTEX2_POS_X, RFmt.LOWER32))
    o += pair(dsp_mulu(Mat.G1, Vec.Z), ls_ldm(TMP_VERTEX1_POS_Y, Reg.G1))
    o += pair(dsp_nop(), ls_st(TMP2_VERTEX2_POS_Y, RFmt.LOWER32))
    o += pair(dsp_mulu(Mat.G1, Vec.Z), ls_ldm(TMP_VERTEX1_POS_X, Reg.G1))
    o += pair(dsp_nop(), ls_st(TMP2_VERTEX2_POS_Z, RFmt.LOWER32))
    o += pair(dsp_mulu(Mat.G1, Vec.Z), ls_ldmr(Reg.G2, RFmt.UPPER32))
    o += pair(dsp_mul(Mat.G3, Vec.Y), ls_ldv(TMP_VIEWPORT_R1C0_R1C1, Reg.ZWP0))
    o += pair(dsp_mula(Mat.G2, Vec.X), ls_ldmr(Reg.G1, RFmt.UPPER32))
    o += pair(dsp_mul(Mat.G3, Vec.W), ls_ldv(TMP_VIEWPORT_R0C0_R0C1, Reg.XYP0))
    o += pair(dsp_mula(Mat.G1, Vec.Z), ls_ldmr(Reg.G0, RFmt.UPPER32))
    o += pair(dsp_mul(Mat.G3, Vec.Y), ls_ldv(TMP_VERTEX0_RECIP, Reg.ZWP1))
    o += pair(dsp_mula(Mat.G0, Vec.X), ls_st(TMP2_VERTEX1_POS_Z, RFmt.LOWER32))
    o += pair(dsp_nop(), ls_ldm(TMP_VERTEX0_POS_X, Reg.G0))
    o += pair(dsp_nop(), ls_st(TMP2_VERTEX1_POS_Y, RFmt.LOWER32))
    o += pair(dsp_mulu(Mat.G0, Vec.Z), ls_ldm(TMP_VERTEX0_POS_Y, Reg.G0))
    o += pair(dsp_nop(), ls_st(TMP2_VERTEX1_POS_X, RFmt.LOWER32))
    o += pair(dsp_mulu(Mat.G0, Vec.Z), ls_ldm(TMP_VERTEX0_POS_Z, Reg.G0))
    o += pair(dsp_nop(), ls_ldv(TMP_VIEWPORT_R1C0_R1C1, Reg.ZWP0))
    o += pair(dsp_mulu(Mat.G0, Vec.Z), ls_ldmr(Reg.G0, RFmt.UPPER32))
    o += pair(dsp_mul(Mat.G3, Vec.Y), ls_ldv(TMP_VIEWPORT_R2C0_R2C1, Reg.XYP1))
    o += pair(dsp_mula(Mat.G0, Vec.X), ls_ldmr(Reg.G1, RFmt.UPPER32))
    o += pair(dsp_mul(Mat.G3, Vec.W), ls_sets(TMP2_VERTEX0_POS_X))
    o += pair(dsp_mula(Mat.G1, Vec.Z), ls_ldmr(Reg.G2, RFmt.UPPER32))
    o += pair(dsp_mul(Mat.G3, Vec.Y), ls_ldv(TMP_CONSTANT_ONE_NEGONE, Reg.ZWP1))
    o += pair(dsp_mula(Mat.G2, Vec.X), ls_st(TMP2_VERTEX0_POS_X, RFmt.LOWER32))
    o += pair(dsp_nop(), ls_setm(TMP2_VERTEX2_POS_X))
    o += pair(dsp_nop(), ls_st(TMP2_VERTEX0_POS_Y, RFmt.LOWER32))
    o += pair(dsp_nop(), ls_ldm(TMP2_VERTEX2_POS_Y, Mat.G1))
    o += pair(dsp_nop(), ls_st(TMP2_VERTEX0_POS_Z, RFmt.LOWER32))

    #
    # Compute the 6 derivatives (just differences)
    # Then compute the area from them
    # Compute the recipricol area
    # Compute the min/max bounding box
    # Compute the min/max pixel difference
    # Compute the initial edge functions at the start of the bounding box
    o += pair(dsp_nop(), ls_ldm(TMP2_VERTEX1_POS_Y, Mat.G1))
    o += pair(dsp_mul(Mat.G1, Vec.Z), ls_sets(RASTERIZER_DW0_DX))
    o += pair(dsp_mula(Mat.G1, Vec.W), ls_ldm(TMP2_VERTEX0_POS_Y, Mat.G1))
    o += pair(dsp_mul(Mat.G1, Vec.Z), ls_ldm(TMP2_VERTEX1_POS_X, Mat.G0))
    o += pair(dsp_mula(Mat.G1, Vec.W), ls_ldm(TMP2_VERTEX2_POS_Y, Mat.G1))
    o += pair(dsp_mul(Mat.G1, Vec.Z), ls_setv(RASTERIZER_DW0_DX))
    o += pair(dsp_mula(Mat.G1, Vec.W), ls_st(RASTERIZER_DW0_DX, RFmt.LOWER32))
    o += pair(dsp_nop(), ls_ldm(TMP2_VERTEX2_POS_X, Mat.G0))
    o += pair(dsp_mul(Mat.G0, Vec.Z), ls_st(RASTERIZER_DW2_DX, RFmt.LOWER32))
    o += pair(dsp_mula(Mat.G0, Vec.W), ls_ldm(TMP2_VERTEX0_POS_X, Mat.G0))
    o += pair(dsp_mul(Mat.G0, Vec.Z), ls_st(RASTERIZER_DW1_DX, RFmt.LOWER32))
    o += pair(dsp_mula(Mat.G0, Vec.W), ls_ldm(TMP2_VERTEX1_POS_X, Mat.G0))
    o += pair(dsp_mul(Mat.G0, Vec.Z), ls_ldm(RASTERIZER_DW1_DX, Mat.G2))
    o += pair(dsp_mula(Mat.G0, Vec.W), ls_st(RASTERIZER_DW0_DY, RFmt.LOWER32))
    o += pair(dsp_mul(Mat.G2, Vec.W), ls_ldv(RASTERIZER_DW2_DX, Reg.XYP0))
    o += pair(dsp_nop(), ls_st(RASTERIZER_DW1_DY, RFmt.LOWER32))
    o += pair(dsp_nop(), ls_ldm(RASTERIZER_DW1_DY, Reg.G3))
    o += pair(dsp_nop(), ls_st(RASTERIZER_DW2_DY, RFmt.LOWER32))
    o += pair(dsp_mul(Mat.G3, Vec.Y), ls_ldv(RASTERIZER_DW2_DY, Reg.ZWP0))
    o += pair(dsp_nop(), ls_ldmr(Mat.G0, RFmt.LOWER32))
    o += pair(dsp_nop(), ls_ldm(TMP2_VERTEX0_POS_X, Mat.G0))
    o += pair(dsp_mula(Mat.G0, Vec.W), ls_ldm(TMP2_VERTEX1_POS_X, Mat.G0))
    o += pair(dsp_minmaxc(Mat.G0), ls_ldm(TMP2_VERTEX2_POS_X, Mat.G0))
    o += pair(dsp_minmax(Mat.G0), ls_ldm(TMP2_VERTEX0_POS_Y, Mat.G1))
    o += pair(dsp_minmax(Mat.G0), ls_ldm(TMP2_VERTEX1_POS_Y, Mat.G1))
    o += pair(dsp_minmaxc(Mat.G1), ls_ldmr(Mat.G0, RFmt.UPPER32))
    o += pair(dsp_minmax(Mat.G1), ls_st(RASTERIZER_MINMAX_X, RFmt.SPECIAL))
    o += pair(dsp_recips32(Mat.G0), ls_ldm(TMP2_VERTEX2_POS_Y, Mat.G1))
    o += pair(dsp_nop(), ls_ldv(TMP2_CONSTANT_ONE_NEGONE_2, Reg.ZWP1))
    o += pair(dsp_minmax(Mat.G1), ls_ldm(TMP2_VERTEX0_POS_X, Mat.G0))
    o += pair(dsp_nop(), ls_ldv(RASTERIZER_MINMAX_X, Reg.XYP1))
    o += pair(dsp_nop(), ls_st(RASTERIZER_MINMAX_Y, RFmt.SPECIAL))
    o += pair(dsp_nop(), ls_ldm(TMP2_CONSTANT_ONE, Reg.G3))
    o += pair(dsp_mul(Mat.G0, Vec.W), ls_ldm(TMP2_VERTEX1_POS_X, Reg.G0))
    o += pair(dsp_mula(Mat.G3, Vec.Y), ls_ldm(TMP2_VERTEX0_POS_Y, Reg.G1))
    o += pair(dsp_mul(Mat.G0, Vec.W), ls_ldm(TMP2_VERTEX2_POS_X, Reg.G0))
    o += pair(dsp_mula(Mat.G3, Vec.Y), ls_ldv(RASTERIZER_MINMAX_Y, Reg.ZWP1))
    o += pair(dsp_mul(Mat.G0, Vec.W), ls_sets(RASTERIZER_MINX_AX))
    o += pair(dsp_mula(Mat.G3, Vec.Y), ls_st(RASTERIZER_MINX_AX, RFmt.LOWER32))
    o += pair(dsp_nop(), ls_ldv(TMP2_CONSTANT_ONE_NEGONE_1, Reg.XYP1))
    o += pair(dsp_mul(Mat.G3, Vec.W), ls_st(RASTERIZER_MINX_BX, RFmt.LOWER32))
    o += pair(dsp_mula(Mat.G1, Vec.Y), ls_ldm(TMP2_VERTEX1_POS_Y, Reg.G1))
    o += pair(dsp_mul(Mat.G3, Vec.W), ls_st(RASTERIZER_MINX_CX, RFmt.LOWER32))
    o += pair(dsp_mula(Mat.G1, Vec.Y), ls_ldm(TMP2_VERTEX2_POS_Y, Reg.G1))
    o += pair(dsp_mul(Mat.G3, Vec.W), ls_ldv(RASTERIZER_MINX_BX, Reg.ZWP0))
    o += pair(dsp_mula(Mat.G1, Vec.Y), ls_st(RASTERIZER_MINY_AY, RFmt.LOWER32))
    o += pair(dsp_nop(), ls_st(RASTERIZER_RECIP_AREA, RFmt.RECIPROCAL))
    o += pair(dsp_nop(), ls_st(RASTERIZER_MINY_BY, RFmt.LOWER32))
    o += pair(dsp_nop(), ls_ldm(RASTERIZER_DW0_DX, Reg.G0))
    o += pair(dsp_nop(), ls_st(RASTERIZER_MINY_CY, RFmt.LOWER32))
    o += pair(dsp_nop(), ls_ldv(RASTERIZER_MINY_BY, Reg.XYP0))
    o += pair(dsp_nop(), ls_ldm(RASTERIZER_DW0_DY, Reg.G1))
    o += pair(dsp_mul(Mat.G0, Vec.W), ls_ldv(RASTERIZER_MINX_CX, Reg.XYP1))
    o += pair(dsp_mula(Mat.G1, Vec.Y), ls_ldm(RASTERIZER_DW1_DX, Reg.G2))
    o += pair(dsp_nop(), ls_ldv(RASTERIZER_MINY_CY, Reg.ZWP0))
    o += pair(dsp_nop(), ls_ldm(RASTERIZER_DW1_DY, Reg.G3))
    o += pair(dsp_nop(), ls_ldm(RASTERIZER_DW2_DX, Reg.G0))
    o += pair(dsp_nop(), ls_ldv(RASTERIZER_MINX_AX, Reg.XYP0))
    o += pair(dsp_mul(Mat.G2, Vec.Y), ls_ldv(RASTERIZER_MINY_AY, Reg.ZWP1))
    o += pair(dsp_mula(Mat.G3, Vec.W), ls_ldm(RASTERIZER_DW2_DY, Reg.G1))
    o += pair(dsp_mul(Mat.G0, Vec.Y), ls_sets(RASTERIZER_W0_I))
    o += pair(dsp_mula(Mat.G1, Vec.W), ls_st(RASTERIZER_W0_I, RFmt.LOWER32))
    o += pair(dsp_nop(), ls_nop())
    o += pair(dsp_nop(), ls_st(RASTERIZER_W1_I, RFmt.LOWER32))
    o += pair(dsp_nop(), ls_nop())
    o += pair(dsp_nop(), ls_st(RASTERIZER_W2_I, RFmt.LOWER32))
    o += pair(dsp_nop(), ls_halt())


    return o

def _build_lookup():
    # 16 bit entires

    lut = []
    for idx in range(256):
        z = idx >> 4
        m = idx & 0xF
        if z == 15:
            center = 1.0 + (m + 0.5) / 16.0
        else:
            center = float(2 ** (15 - z)) * (1.0 + (m + 0.5) / 16.0)
        seed_q016 = round((1.0 / center) * (2 ** 16))
        lut.append(max(0, min(0xFFFF, seed_q016)))
    return lut

def build_memory():
    mem = bytearray(1024)

    # Vertex 0: position (0, 0, 3, 1)  -- view space
    struct.pack_into('<hh', mem, VERTEX_0_IN_POS_XY * 4,  -1,  -1)
    struct.pack_into('<hh', mem, VERTEX_0_IN_POS_ZW * 4,  1,  1)

    # Vertex 1: position (1, -1, 4, 1)  -- view space
    struct.pack_into('<hh', mem, VERTEX_1_IN_POS_XY * 4,  -1, 1)
    struct.pack_into('<hh', mem, VERTEX_1_IN_POS_ZW * 4,  1,  1)

    # Vertex 2: position (-1, 2, 5, 1)  -- view space
    struct.pack_into('<hh', mem, VERTEX_2_IN_POS_XY * 4, 1,  0)
    struct.pack_into('<hh', mem, VERTEX_2_IN_POS_ZW * 4,  1,  1)

    # MVP Matrix -- S16:16
    # Ry(30°) rotation combined with perspective projection.
    #   cos(30°) ~ 0.866025 -> 0x0000DDB4
    #   sin(30°) = 0.500000 -> 0x00008000
    # Perspective: Wc = z_rotated (divide by rotated z depth), near plane = 1
    #   NDC_Z = (z_rot - 1) / z_rot = 1 - 1/z_rot
    # Row 0: [ cos30,  0.0,  sin30,  0.0]
    struct.pack_into('<I', mem, MVP_MATRIX_R0C0 * 4, fixed_s1616( 1.0))
    struct.pack_into('<I', mem, MVP_MATRIX_R0C1 * 4, fixed_s1616( 0.0))
    struct.pack_into('<I', mem, MVP_MATRIX_R0C2 * 4, fixed_s1616( 0.0))
    struct.pack_into('<I', mem, MVP_MATRIX_R0C3 * 4, fixed_s1616( 0.0))
    # Row 1: [ 0.0,    1.0,  0.0,    0.0]
    struct.pack_into('<I', mem, MVP_MATRIX_R1C0 * 4, fixed_s1616( 0.0))
    struct.pack_into('<I', mem, MVP_MATRIX_R1C1 * 4, fixed_s1616( 1.0))
    struct.pack_into('<I', mem, MVP_MATRIX_R1C2 * 4, fixed_s1616( 0.0))
    struct.pack_into('<I', mem, MVP_MATRIX_R1C3 * 4, fixed_s1616( 0.0))
    # Row 2: [-sin30,  0.0,  cos30, -1.0]
    struct.pack_into('<I', mem, MVP_MATRIX_R2C0 * 4, fixed_s1616( 0.0))
    struct.pack_into('<I', mem, MVP_MATRIX_R2C1 * 4, fixed_s1616( 0.0))
    struct.pack_into('<I', mem, MVP_MATRIX_R2C2 * 4, fixed_s1616( 1.0))
    struct.pack_into('<I', mem, MVP_MATRIX_R2C3 * 4, fixed_s1616( 0.0))
    # Row 3: [-sin30,  0.0,  cos30,  0.0]
    struct.pack_into('<I', mem, MVP_MATRIX_R3C0 * 4, fixed_s1616( 0.0))
    struct.pack_into('<I', mem, MVP_MATRIX_R3C1 * 4, fixed_s1616( 0.0))
    struct.pack_into('<I', mem, MVP_MATRIX_R3C2 * 4, fixed_s1616( 0.0))
    struct.pack_into('<I', mem, MVP_MATRIX_R3C3 * 4, fixed_s1616( 1.0))

    struct.pack_into('<I', mem, TMP_CONSTANT_ONE * 4,  fixed_s1616(1.0))
    struct.pack_into('<hh', mem, TMP_CONSTANT_ONE_NEGONE * 4, 1, -1)
    struct.pack_into('<hh', mem, TMP2_CONSTANT_ONE_NEGONE_1 * 4, 1, -1)
    struct.pack_into('<hh', mem, TMP2_CONSTANT_ONE_NEGONE_2 * 4, 1, -1)
    struct.pack_into('<I', mem, TMP2_CONSTANT_ONE * 4, fixed_s1616(1.0))

    # Viewport -- packed S16 pairs (scale, bias) little-endian
    # Screen 320x240, y-flipped:   sx = 160*ndc_x + 160
    #                               sy = -120*ndc_y + 120
    struct.pack_into('<hh', mem, TMP_VIEWPORT_R0C0_R0C1 * 4,  64,  64)  # scale_x, bias_x
    struct.pack_into('<hh', mem, TMP_VIEWPORT_R1C0_R1C1 * 4, -64,  64)  # scale_y, bias_y
    struct.pack_into('<hh', mem, TMP_VIEWPORT_R2C0_R2C1 * 4,    0,    0)  # scale_z, bias_z

    return mem


# MVP Matrix:
#  Ry(30°) + perspective.  cos30=0.866025 (0x0000DDB4), sin30=0.5 (0x00008000)
#  Wc = -sin30*x + cos30*z  (rotated z becomes the perspective divisor)
#  R0: [+cos30,  0.0, +sin30,  0.0]   [0x0000DDB4  0x00000000  0x00008000  0x00000000]
#  R1: [ 0.0,    1.0,  0.0,    0.0]   [0x00000000  0x00010000  0x00000000  0x00000000]
#  R2: [-sin30,  0.0, +cos30, -1.0]   [0xFFFF8000  0x00000000  0x0000DDB4  0xFFFF0000]
#  R3: [-sin30,  0.0, +cos30,  0.0]   [0xFFFF8000  0x00000000  0x0000DDB4  0x00000000]
#
# Viewport (S16 pairs: scale, bias):
#  R0C0_R0C1: (+160, +160)  -> sx =  160*ndc_x + 160
#  R1C0_R1C1: (-120, +120)  -> sy = -120*ndc_y + 120  (y-flip)
#  R2C0_R2C1: (   0,    0)  -> depth unused
#
# ─────────────────────────────────────────────────────────────────────────────
# V0: view-space (x=0, y=0, z=3, w=1)
# ─────────────────────────────────────────────────────────────────────────────
#  MVP transform:
#   Xc: (+0.866025*0) + (0.0*0) + (+0.500000*3) + (0.0*1) = +1.500000  -> 0x00018000  #
#   Yc: (0.0*0)       + (1.0*0) + (0.0*3)        + (0.0*1) = +0.000000  -> 0x00000000 #
#   Zc: (-0.500000*0) + (0.0*0) + (+0.866025*3) + (-1.0*1) = +1.598076  -> 0x0001991C #
#   Wc: (-0.500000*0) + (0.0*0) + (+0.866025*3) + (0.0*1)  = +2.598076  -> 0x0002991C #
#   clip = (+1.500000, +0.000000, +1.598076, +2.598076)
#   clip test: |Xc|,|Yc|,|Zc| <= Wc=2.5981  ✓ no clip
#
#   recip(W) = 1/2.598076 = 0.38490018  -> Q0:16 = 0x6289  (0.38490295)               #
#
#  Perspective divide (S16:16 * Q0:16 >> 16):
#   NDC_X: 0x00018000 * 0x6289 >> 16 = 0x000093CD  (+0.577347)  exact=+0.577350       #
#   NDC_Y: 0x00000000 * 0x6289 >> 16 = 0x00000000  (+0.000000)  exact=+0.000000       #
#   NDC_Z: 0x0001991C * 0x6289 >> 16 = 0x00009D77  (+0.615097)  exact=+0.615100       #
#
#  Viewport (ndc_s1616 * scale_s16 >> 16 + bias_s16 -> screen S16:16):
#   sx: (0x000093CD * +160) >> 16 + 160 = +252  -> 0x00FC0000
#   sy: (0x00000000 * -120) >> 16 + 120 = +120  -> 0x00780000
#
# ─────────────────────────────────────────────────────────────────────────────
# V1: view-space (x=1, y=-1, z=4, w=1)
# ─────────────────────────────────────────────────────────────────────────────
#  MVP transform:
#   Xc: (+0.866025*1) + (0.0*-1) + (+0.500000*4) + (0.0*1) = +2.866025  -> 0x0002DDB4  #
#   Yc: (0.0*1)       + (1.0*-1) + (0.0*4)        + (0.0*1) = -1.000000  -> 0xFFFF0000 #
#   Zc: (-0.500000*1) + (0.0*-1) + (+0.866025*4) + (-1.0*1) = +1.964102  -> 0x0001F6CF #
#   Wc: (-0.500000*1) + (0.0*-1) + (+0.866025*4) + (0.0*1)  = +2.964102  -> 0x0002F6CF #
#   clip = (+2.866025, -1.000000, +1.964102, +2.964102)
#   clip test: |Xc|,|Yc|,|Zc| <= Wc=2.9641  ✓ no clip
#
#   recip(W) = 1/2.964102 = 0.33737035  -> Q0:16 = 0x565E  (0.33737183)                #
#
#  Perspective divide:
#   NDC_X: 0x0002DDB4 * 0x565E >> 16 = 0x0000F787  (+0.966904)  exact=+0.966912        #
#   NDC_Y: 0xFFFF0000 * 0x565E >> 16 = 0xFFFFA9A2  (-0.337372)  exact=-0.337370        #
#   NDC_Z: 0x0001F6CF * 0x565E >> 16 = 0x0000A9A2  (+0.662628)  exact=+0.662630        #
#
#  Viewport:
#   sx: (0x0000F787 * +160) >> 16 + 160 = +314  -> 0x013A0000
#   sy: (0xFFFFA9A2 * -120) >> 16 + 120 = +160  -> 0x00A00000
#
# ─────────────────────────────────────────────────────────────────────────────
# V2: view-space (x=-1, y=2, z=5, w=1)
# ─────────────────────────────────────────────────────────────────────────────
#  MVP transform:
#   Xc: (+0.866025*-1) + (0.0*2) + (+0.500000*5) + (0.0*1) = +1.633975  -> 0x0001A24C  #
#   Yc: (0.0*-1)       + (1.0*2) + (0.0*5)        + (0.0*1) = +2.000000  -> 0x00020000 #
#   Zc: (-0.500000*-1) + (0.0*2) + (+0.866025*5) + (-1.0*1) = +3.830127  -> 0x0003D483 #
#   Wc: (-0.500000*-1) + (0.0*2) + (+0.866025*5) + (0.0*1)  = +4.830127  -> 0x0004D483 #
#   clip = (+1.633975, +2.000000, +3.830127, +4.830127)
#   clip test: |Xc|,|Yc|,|Zc| <= Wc=4.8301  ✓ no clip
#
#   recip(W) = 1/4.830127 = 0.20703389  -> Q0:16 = 0x3500  (0.20703125)                #
#
#  Perspective divide:
#   NDC_X: 0x0001A24C * 0x3500 >> 16 = 0x00005699  (+0.338272)  exact=+0.338288        #      
#   NDC_Y: 0x00020000 * 0x3500 >> 16 = 0x00006A00  (+0.414062)  exact=+0.414068        #
#   NDC_Z: 0x0003D483 * 0x3500 >> 16 = 0x0000CAFF  (+0.792953)  exact=+0.792966        #
#
#  Viewport:
#   sx: (0x00005699 * +160) >> 16 + 160 = +214  -> 0x00D60000
#   sy: (0x00006A00 * -120) >> 16 + 120 =  +70  -> 0x00460000

# Edge function derivatives (S16:16):
#   dw0_dx = cy - by = 0x00460000 - 0x00A00000 = 0xFFA60000  (-90.0)
#   dw0_dy = bx - cx = 0x013A0000 - 0x00D60000 = 0x00640000  (+100.0)
#   dw1_dx = ay - cy = 0x00780000 - 0x00460000 = 0x00320000  (+50.0)
#   dw1_dy = cx - ax = 0x00D60000 - 0x00FC0000 = 0xFFDA0000  (-38.0)
#   dw2_dx = by - ay = 0x00A00000 - 0x00780000 = 0x00280000  (+40.0)
#   dw2_dy = ax - bx = 0x00FC0000 - 0x013A0000 = 0xFFC20000  (-62.0)
#
# Min/max differences (S16:16):
#   minx_ax = minx - ax = 0x00D60000 - 0x00FC0000 = 0xFFDA0000  (-38.0)
#   minx_bx = minx - bx = 0x00D60000 - 0x013A0000 = 0xFF9C0000  (-100.0)
#   minx_cx = minx - cx = 0x00D60000 - 0x00D60000 = 0x00000000  (  0.0)
#   miny_ay = miny - ay = 0x00460000 - 0x00780000 = 0xFFCE0000  (-50.0)
#   miny_by = miny - by = 0x00460000 - 0x00A00000 = 0xFFA60000  (-90.0)
#   miny_cy = miny - cy = 0x00460000 - 0x00460000 = 0x00000000  (  0.0)
#
# Area (S32) — integer multiply of S16:16 values, >>16 each product to stay S16:16,
#   then >>16 again on subtraction result to get integer area:
#   area = dw1_dy * dw2_dx - dw1_dx * dw2_dy
#        = (0xFFDA0000 * 0x00280000 - 0x00320000 * 0xFFC20000) >> 32
#        = (-38.0 * 40.0) - (50.0 * -62.0)
#        = -1520 + 3100 = +1580  -> 0x0000062C
#   area >= 0, negate_en = false
#
# Area reciprocal (Q0:32, saturated):
#   area_recip = 0x100000000 / 1580  -> 0x00297DD4
#
# Bounding box — minx/miny taken as S16:16 integer parts (upper 16 bits):
#   minx = 0x00D60000 -> 0x00D6  (214)
#   miny = 0x00460000 -> 0x0046  ( 70)
#   maxx = 0x013A0000 -> 0x013A  (314)
#   maxy = 0x00A00000 -> 0x00A0  (160)
#   min packed (miny:minx): 0x004600D6
#   max packed (maxy:maxx): 0x00A0013A
#
# Initial edge functions (S32) — each term is S16:16 * S16:16 >> 32 = integer:
#   w0_i = minx_bx * dw0_dx + miny_by * dw0_dy
#         = (0xFF9C0000 * 0xFFA60000 >> 32) + (0xFFA60000 * 0x00640000 >> 32)
#         = (-100 * -90) + (-90 * 100) = 9000 - 9000 =    0  -> 0x00000000
#   w1_i = minx_cx * dw1_dx + miny_cy * dw1_dy
#         = (0x00000000 * 0x00320000 >> 32) + (0x00000000 * 0xFFDA0000 >> 32)
#         = (  0 *  50) + (  0 * -38) =    0  -> 0x00000000
#   w2_i = minx_ax * dw2_dx + miny_ay * dw2_dy
#         = (0xFFDA0000 * 0x00280000 >> 32) + (0xFFCE0000 * 0xFFC20000 >> 32)
#         = (-38 * 40) + (-50 * -62) = -1520 + 3100 = +1580  -> 0x0000062C