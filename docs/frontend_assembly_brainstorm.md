Instructions memory uses 1 16 bit BRAM block.
Instructions are split into the ALU operation and load/store section.
As if its two 8 bit instructions running at once.
Their setup as follows.
```
COOOAABB
||||||++- Matrix input. 32 bit. G0, G1, G2, G3
||||++--- Vextor input, 16 bit. X, Y, Z, W
|+++----- Operation. 0: Multiply, accumulate
+-------- Clear Accumulator
```

```
FFFAAAADD
|||||||++- Destination
|||++++--- Address
+++------- Instruction
```

```
Instructions:
000 -- Load Vertex
001 -- Load Matrix
002 -- Store Vertex
... -- Reserved
```




// Notes
// A multiply operation is 4 pipeline steps
// So 4 instructions later you must store the resut minimum

// Begin Preloading
CLR       : LDV XY, 0x00     ; preload Vertex 0, XY
NOP       : LDM G0, 0x00     ; preload M[0][0]

// Vertex 0, Matrix Row 0
MUL X, G0 : LDM G1, 0x01     ; X * M[0][0], preload M[0][1]
MUL Y, G1 : LDM G2, 0x02     ; Y * M[0][1], preload M[0][2]
NOP       : LDV ZW, 0x01     ; peload Vertex 0, ZW
MUL Z, G2 : LDM G3, 0x03     ; Z * M[0][2], preload M[0][3]
MUL W, G3 : LDV XY, 0x02     ; W * M[0][3], preload vertex 1, XY

// Vertex 1, Matrix Row 0
CLR       : LDV ZW, 0x03     ; preload Vertex 1, ZW
MUL X, G0 : NOP              ; X * M[0][0]
MUL Y, G1 : NOP              ; Y * M[0][1]
MUL Z, G2 : STV  R, 0x10     ; Z * M[0][2], store Vertex 0, X
MUL W, G3 : LDV XY, 0x04     ; W * M[0][3], preload Vertex 2, XY

// Vertex 2, Matrix Row 0
CLR       : LDV ZW, 0x05     ; preload Vertex 2, ZW
MUL X, G0 : LDM G0, 0x04     ; X * M[0][0], preload M[1][0]
MUL Y, G1 : LDM G1, 0x05     ; Y * M[0][1], preload M[1][1]
MUL Z, G2 : STV  R, 0x11     ; Z * M[0][2], store Vertex 1, X
MUL W, G3 : LDM G2, 0x06     ; W * M[0][3], preload M[1][2]

// Vertex 0, Matrix Row 1
CLR       : LDV XY, 0x00     ; preload Vertex 0, XY
MUL X, G0 : LDM G3, 0x07     ; X * M[1][0], preload M[1][3]
MUL Y, G1 : LDV ZW, 0x01     ; Y * M[1][1], preload ZW
MUL Z, G2 : STV  R, 0x12     ; Z * M[1][2], store Vertex 2, X
MUL W, G3 : LDV XY, 0x02     ; W * M[1][3], preload Vertex 1, XY

// Vertex 1, Matrix Row 1
CLR       : LDV ZW, 0x03     ; preload Vertex 1, ZW
MUL X, G0 : NOP              ; X * M[1][0]
MUL Y, G1 : NOP              ; Y * M[2][1]
MUL Z, G2 : STV  R, 0x13     ; Z * M[3][2], store Vertex 0, Y
MUL W, G3 : LDV XY, 0x04     ; W * M[4][3], preload Vertex 2, XY

// Vertex 2, Matrix Row 1
CLR       : LDV ZW, 0x05     ; preload Vertex 2, ZW
MUL X, G0 : LDM G0, 0x08     ; X * M[1][0], preload M[2][0]
MUL Y, G1 : LDM G1, 0x09     ; Y * M[1][1], preload M[2][1]
MUL Z, G2 : STV  R, 0x14     ; Z * M[1][2], store Vertex 1, Y
MUL W, G3 : LDM G2, 0x0A     ; W * M[1][3], preload M[2][2]

// Vertex 0, Matrix Row 2
CLR       : LDV XY, 0x00     ; preload Vertex 0, XY
MUL X, G0 : LDM G3, 0x07     ; X * M[2][0], preload M[1][3]
MUL Y, G1 : LDV ZW, 0x01     ; Y * M[2][1], preload ZW
MUL Z, G2 : STV  R, 0x15     ; Z * M[2][2], store Vertex 2, Y
MUL W, G3 : LDV XY, 0x02     ; W * M[2][3], preload Vertex 1, XY