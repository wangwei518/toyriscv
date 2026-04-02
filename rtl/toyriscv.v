// implemented opcodes:
`define LUI   7'b01101_11   // lui   rd,imm[31:12]
`define AUIPC 7'b00101_11   // auipc rd,imm[31:12]
`define JAL   7'b11011_11   // jal   rd,imm[xxxxx]
`define JALR  7'b11000_11   // jalr  rd,rs1,imm[11:0]
`define BCC   7'b11000_11   // bcc   rs1,rs2,imm[12:1]
`define LCC   7'b00000_11   // lxx   rd,rs1,imm[11:0]
`define SCC   7'b01000_11   // sxx   rs1,rs2,imm[11:0]
`define MCC   7'b00100_11   // xxxi  rd,rs1,imm[11:0]
`define RCC   7'b01100_11   // xxx   rd,rs1,rs2
`define SYS   7'b11100_11   // exx, csrxx, mret
`define CUS   7'b00010_11   // cus   rd,rs1,rs2,fc3,fct5

`define __RESETPC__ 32'd0

module darkriscv (
    input         CLK,    // clock
    input         RES,    // reset

    input  [31:0] IDATA,  // instruction data bus
    output [31:0] IDADR,  // instruction addr bus
    output        IDREQ,  // instruction req
    input         IDACK,  // instruction ack

    input  [31:0] DATAI,  // data bus (input)
    output [31:0] DATAO,  // data bus (output)
    output [31:0] DADDR,  // addr bus
    output [2:0]  DLEN,   // data length
    output [3:0]  DBE,    // data byte enable
    output        DRW,    // data read/write
    output        DRD,    // data read
    output        DWR,    // data write
    output        DDREQ,  // data req
    input         DDACK,  // data ack

    input         BERR,   // bus error

    output        CPR_REQ,
    output [2:0]  CPR_FCT3,
    output [6:0]  CPR_FCT7,
    output [31:0] CPR_RS1,
    output [31:0] CPR_RS2,
    output [31:0] CPR_RDR,
    input  [31:0] CPR_RDW,
    input         CPR_ACK,

    output [3:0]  DEBUG   // old-school oscilloscope based debug! :)
);

// dummy 32-bit words w/ all-0s and all-1s:
wire [31:0] ALL0 = 0;
wire [31:0] ALL1 = -1;

reg         FLUSH;        // flush instruction pipeline
reg [31:0]  REGS [0:31];  // synthesis attribute ram_style of REGS is "distributed";
reg [31:0]  NXPC;         // 32-bit program counter t+1
reg [31:0]  PC;           // 32-bit program counter t+0

// synchronous reset, active high
reg XRES;
always @(posedge CLK) begin
    XRES <= RES;
end

// pipeline flow control when halted (HLT=1)
wire HLT = (CPR_REQ ? !CPR_ACK : 0) |   // when CPR_REQ=1, wait CPR_ACK
           (DDREQ   ? !DDACK   : 0) |   // when DDREQ=1, wait DDACK
           (IDREQ   ? !IDACK   : 0);    // when IDREQ=1, wait IDACK
           
// only for halt control
reg HLT2;

always @(posedge CLK) begin
    HLT2 <= HLT;
end

// clock in IDATA2 when HLT transitions
reg [31:0] IDATA2;

always @(posedge CLK) begin
    if (HLT2 ^ HLT) begin
        IDATA2 <= IDATA;
    end
end

// HLT-aware instruction data for decode stage
wire [31:0] IDATAX =
    XRES ? 0 :
    HLT  ? IDATA2 :
           IDATA;

// decode: IDATA is break apart as described in the RV32I specification
wire LUI   = FLUSH ? 0 : IDATAX[6:0] == `LUI;    // OPCODE==7'b0110111;
wire AUIPC = FLUSH ? 0 : IDATAX[6:0] == `AUIPC;  // OPCODE==7'b0010111;
wire JAL   = FLUSH ? 0 : IDATAX[6:0] == `JAL;    // OPCODE==7'b1101111;
wire JALR  = FLUSH ? 0 : IDATAX[6:0] == `JALR;   // OPCODE==7'b1100111;

wire BCC   = FLUSH ? 0 : IDATAX[6:0] == `BCC;    // OPCODE==7'b1100011; //FCT3
wire LCC   = FLUSH ? 0 : IDATAX[6:0] == `LCC;    // OPCODE==7'b0000011; //FCT3
wire SCC   = FLUSH ? 0 : IDATAX[6:0] == `SCC;    // OPCODE==7'b0100011; //FCT3
wire MCC   = FLUSH ? 0 : IDATAX[6:0] == `MCC;    // OPCODE==7'b0010011; //FCT3

wire RCC   = FLUSH ? 0 : IDATAX[6:0] == `RCC;    // OPCODE==7'b0110011; //FCT3
wire CUS   = FLUSH ? 0 : IDATAX[6:0] == `CUS;    // OPCODE==7'b0001011; //FCT3
wire SYS   = FLUSH ? 0 : IDATAX[6:0] == `SYS;    // OPCODE==7'b1110011; //FCT3

// sign extended immediate, according to the instruction type:
wire [31:0] XSIMM =
    IDATAX[6:0] == `SCC ? { IDATAX[31] ? ALL1[31:12] : ALL0[31:12], IDATAX[31:25], IDATAX[11:7] } : // s-type
    IDATAX[6:0] == `BCC ? { IDATAX[31] ? ALL1[31:13] : ALL0[31:13], IDATAX[31], IDATAX[7], IDATAX[30:25], IDATAX[11:8], ALL0[0] } : // b-type
    IDATAX[6:0] == `JAL ? { IDATAX[31] ? ALL1[31:21] : ALL0[31:21], IDATAX[31], IDATAX[19:12], IDATAX[20], IDATAX[30:21], ALL0[0] } : // j-type
    IDATAX[6:0] == `LUI || IDATAX[6:0] == `AUIPC ? { IDATAX[31:12], ALL0[11:0] } : // u-type
    { IDATAX[31] ? ALL1[31:12] : ALL0[31:12], IDATAX[31:20] }; // i-type

// zero-extended (unsigned) immediate, according to the instruction type:
wire [31:0] XUIMM =
    IDATAX[6:0] == `SCC ? { ALL0[31:12], IDATAX[31:25], IDATAX[11:7] } : // s-type
    IDATAX[6:0] == `BCC ? { ALL0[31:13], IDATAX[31], IDATAX[7], IDATAX[30:25], IDATAX[11:8], ALL0[0] } : // b-type
    IDATAX[6:0] == `JAL ? { ALL0[31:21], IDATAX[31], IDATAX[19:12], IDATAX[20], IDATAX[30:21], ALL0[0] } : // j-type
    IDATAX[6:0] == `LUI || IDATAX[6:0] == `AUIPC ? { IDATAX[31:12], ALL0[11:0] } : // u-type
    { ALL0[31:12], IDATAX[31:20] }; // i-type

wire [4:0] DPTR  = IDATAX[11:7];  // set SP_RESET when RES==1
wire [4:0] S1PTR = IDATAX[19:15];
wire [4:0] S2PTR = IDATAX[24:20];

wire [2:0] FCT3 = IDATAX[14:12];
wire [6:0] FCT7 = IDATAX[31:25];

// source-1 and source-2 register selection
wire        [31:0] U1REG = REGS[S1PTR];
wire        [31:0] U2REG = REGS[S2PTR];
wire signed [31:0] S1REG = U1REG;
wire signed [31:0] S2REG = U2REG;
wire        [31:0] DREG  = REGS[DPTR];

wire signed [31:0] S2REGX = MCC ? XSIMM : S2REG; // R-group and M-group
wire        [31:0] U2REGX = MCC ? XUIMM : U2REG; // R-group and M-group

// L-group of instructions (OPCODE==7'b0000011 for L)
wire [31:0] LDATA =
    FCT3 == 0 ? (
        DADDR[1:0] == 3 ? (FCT3 == 0 && DATAI[31] ? ALL1[31:8]  : ALL0[31:8])  | DATAI[31:24] :
        DADDR[1:0] == 2 ? (FCT3 == 0 && DATAI[23] ? ALL1[31:8]  : ALL0[31:8])  | DATAI[23:16] :
        DADDR[1:0] == 1 ? (FCT3 == 0 && DATAI[15] ? ALL1[31:8]  : ALL0[31:8])  | DATAI[15:8]  :
                          (FCT3 == 0 && DATAI[7]  ? ALL1[31:8]  : ALL0[31:8])  | DATAI[7:0]
    ) :
    FCT3 == 1 || FCT3 == 5 ? (
        DADDR[1] == 1 ? (FCT3 == 1 && DATAI[31] ? ALL1[31:16] : ALL0[31:16]) | DATAI[31:16] :
                        (FCT3 == 1 && DATAI[15] ? ALL1[31:16] : ALL0[31:16]) | DATAI[15:0]
    ) :
    DATAI;

// S-group of instructions (OPCODE==7'b0100011 for S)
wire [31:0] SDATA =
    FCT3 == 0 ? (
        DADDR[1:0] == 3 ? {U2REG[7:0],  ALL0[23:0]} :
        DADDR[1:0] == 2 ? {ALL0[31:24], U2REG[7:0], ALL0[15:0]} :
        DADDR[1:0] == 1 ? {ALL0[31:16], U2REG[7:0], ALL0[7:0]} :
                          {ALL0[31:8],  U2REG[7:0]}
    ) :
    FCT3 == 1 ? (
        DADDR[1] == 1 ? {U2REG[15:0], ALL0[15:0]} :
                        {ALL0[31:16], U2REG[15:0]}
    ) :
    U2REG;
    
// R-group and M-group of instructions (OPCODES==7'b0010011/7'b0110011), merged! src=immediate(M)/register(R)
wire [31:0] RMDATA =
    FCT3 == 7 ? (U1REG & S2REGX) :
    FCT3 == 6 ? (U1REG | S2REGX) :
    FCT3 == 4 ? (U1REG ^ S2REGX) :
    FCT3 == 3 ? (U1REG < U2REGX) : // unsigned
    FCT3 == 2 ? (S1REG < S2REGX) : // signed
    FCT3 == 0 ? ((XORC && FCT7[5]) ? (U1REG - S2REGX) : (U1REG + S2REGX)) :
    FCT3 == 1 ? (U1REG << U2REGX[4:0]) :
    !FCT7[5]  ? (S1REG >>> U2REGX[4:0]) :
                ($signed(S1REG) >> U2REGX[4:0]); // (FCT7[5] ? U1REG>>U2REG[4:0] :)

// J-group and B-group of instructions (OPCODE==7'b1100011)
wire BMUX =
    FCT3 == 7 & (U1REG >= U2REG)  | // bgeu
    FCT3 == 6 & (U1REG <  U2REG)  | // bltu
    FCT3 == 5 & (S1REG >= S2REG)  | // bge
    FCT3 == 4 & (S1REG <  S2REG)  | // blt
    FCT3 == 1 & (U1REG != U2REG)  | // bne
    FCT3 == 0 & (U1REG == U2REG);   // beq

wire [31:0] PCSIMM = PC + XSIMM;
wire JREQ = JAL | JALR | (BCC & BMUX);
wire [31:0] JVAL = JALR ? DADDR : PCSIMM; // XSIMM + (JALR ? U1REG : PC);

// ------------------------------------------------------------

always @(posedge CLK) begin
    FLUSH <= XRES ? 1 :
             HLT  ? FLUSH :  // on halt do nothing
             JREQ;           // flush the pipeline! (or not! when no jump)
end

always @(posedge CLK) begin
    REGS[DPTR] <= (XRES | (DPTR == 0)) ? 0 :  // reset x0
                  HLT               ? DREG :
                  LCC               ? LDATA :
                  AUIPC             ? PCSIMM :
                  (JAL | JALR)      ? NXPC :
                  LUI               ? XSIMM :
                  (MCC | RCC)       ? RMDATA :
                  CUS               ? CPR_RDW :
                                      DREG;
end

always @(posedge CLK) begin
    NXPC <= XRES ? `__RESETPC__ :
            HLT  ? NXPC :
            JREQ ? JVAL :
                   (NXPC + 4); // normal flow
end

always @(posedge CLK) begin
    PC <= /*XRES ? `__RESETPC__ :*/ HLT ? PC : NXPC; // current program counter
end

// ------------------------------------------------------------
// Instructions Interface
// ------------------------------------------------------------

assign IDREQ = !XRES;
assign IDADR = NXPC;

// ------------------------------------------------------------
// Data Interface
// ------------------------------------------------------------
// based in the Scc and Lcc

assign DDREQ = SCC | LCC;
assign DWR   = SCC;
assign DRD   = LCC;
assign DRW   = !SCC;

assign DATAO = SDATA;
assign DADDR = U1REG + XSIMM;

assign DLEN[0] = (SCC || LCC) && (FCT3[1:0] == 0); // byte
assign DLEN[1] = (SCC || LCC) && (FCT3[1:0] == 1); // word
assign DLEN[2] = (SCC || LCC) && (FCT3[1:0] == 2); // long

assign DBE =
    (FCT3 == 0 || FCT3 == 4) ? ( // sb/lb
        DADDR[1:0] == 3 ? 4'b1000 :
        DADDR[1:0] == 2 ? 4'b0100 :
        DADDR[1:0] == 1 ? 4'b0010 :
                          4'b0001
    ) :
    (FCT3 == 1 || FCT3 == 5) ? ( // sh/lh
        DADDR[1] == 1 ? 4'b1100 :
                        4'b0011
    ) :
    4'b1111; // sw/lw
    
    
// -----------------------------------------------------------------------------
// CPR
// -----------------------------------------------------------------------------
assign CPR_REQ  = CUS;
assign CPR_FCT3 = FCT3;
assign CPR_FCT7 = FCT7;
assign CPR_RS1  = U1REG;
assign CPR_RS2  = U2REG;
assign CPR_RDR  = DREG;

// -----------------------------------------------------------------------------
// DEBUG
// -----------------------------------------------------------------------------
assign DEBUG = { XRES, |FLUSH, SCC, LCC };

// synopsys translate_off
wire [6:0] OPCODE = FLUSH ? 0 : IDATAX[6:0]; // unused
// synopsys translate_on

endmodule
