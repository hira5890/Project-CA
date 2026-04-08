`timescale 1ns / 1ps

// -----------------------------------------------------------------------------
// TopLevelProcessor - Fixed for Lab 10 Assembly + 7-segment countdown
// -----------------------------------------------------------------------------
module TopLevelProcessor (
    input  wire        clk,
    input  wire        reset,

    // ---- Memory-mapped I/O ports --------------------------------------------
    input  wire [5:0]  switch_in,   // Switch read data from outside
    output wire [5:0]  led_out,     // LED write data to outside
    output wire        led_write_en, // Pulse high when LED register is written

    // ---- Seven-segment display ---------------------------------------------
    output wire [6:0] seg,
    output wire [3:0] an
);

    // =========================================================================
    // Internal wire declarations
    // =========================================================================

    // --- PC & fetch ----------------------------------------------------------
    wire [31:0] PC;
    wire [31:0] PC_Plus4;
    wire [31:0] PC_Next;
    wire [31:0] instruction;

    // --- Instruction fields --------------------------------------------------
    wire [6:0]  opcode  = instruction[6:0];
    wire [4:0]  rd      = instruction[11:7];
    wire [2:0]  funct3  = instruction[14:12];
    wire [4:0]  rs1     = instruction[19:15];
    wire [4:0]  rs2     = instruction[24:20];
    wire [6:0]  funct7  = instruction[31:25];

    // --- Control signals -----------------------------------------------------
    wire        RegWrite;
    wire [1:0]  ALUOp;
    wire        MemRead;
    wire        MemWrite;
    wire        ALUSrc;
    wire        MemtoReg;
    wire        Branch;

    // --- Register file -------------------------------------------------------
    wire [31:0] ReadData1;
    wire [31:0] ReadData2;
    wire [31:0] WriteBackData;

    // --- Immediate generator -------------------------------------------------
    wire [31:0] Imm;

    // --- ALU -----------------------------------------------------------------
    wire [31:0] ALU_SrcB;
    wire [3:0]  ALUCtrl;
    wire [31:0] ALUResult;
    wire        Zero;

    // --- Branch --------------------------------------------------------------
    wire [31:0] Branch_Target;
    wire        PCSrc;

    // --- Memory-mapped address decode ----------------------------------------
    wire        DataMemWrite_en;
    wire        DataMemRead_en;
    wire        LEDWrite_en;
    wire        SwitchReadEnable;

    // --- Data memory ---------------------------------------------------------
    wire [31:0] MemReadData;
    wire [31:0] MemOrSwitchData;

    // =========================================================================
    // Jump type decode
    // =========================================================================
    wire is_jal  = (opcode == 7'b1101111);  // JAL
    wire is_jalr = (opcode == 7'b1100111);  // JALR
    wire is_jump = is_jal | is_jalr;

    // =========================================================================
    // Module instantiations
    // =========================================================================

    ProgramCounter u_PC (
        .clk     (clk),
        .reset   (reset),
        .PC_Next (PC_Next),
        .PC      (PC)
    );

    pcAdder u_pcAdder (
        .PC       (PC),
        .PC_Plus4 (PC_Plus4)
    );

    instructionMemory u_iMem (
        .instAddress (PC),
        .instruction (instruction)
    );

    immGen u_immGen (
        .inst    (instruction),
        .imm_out (Imm)
    );

    MainControl u_MainCtrl (
        .opcode   (opcode),
        .RegWrite (RegWrite),
        .ALUOp    (ALUOp),
        .MemRead  (MemRead),
        .MemWrite (MemWrite),
        .ALUSrc   (ALUSrc),
        .MemtoReg (MemtoReg),
        .Branch   (Branch)
    );

    register_file u_regFile (
        .clk        (clk),
        .rst        (reset),
        .WriteEnable(RegWrite),
        .rs1        (rs1),
        .rs2        (rs2),
        .rd         (rd),
        .WriteData  (WriteBackData),
        .ReadData1  (ReadData1),
        .ReadData2  (ReadData2)
    );

    mux2 u_aluSrcMux (
        .A   (ReadData2),
        .B   (Imm),
        .sel (ALUSrc),
        .Y   (ALU_SrcB)
    );

    ALUControl u_ALUCtrl (
        .opcode     (opcode),
        .ALUOp      (ALUOp),
        .funct3     (funct3),
        .funct7     (funct7),
        .ALUControl (ALUCtrl)
    );

    RISCVALU u_ALU (
        .ALUctl (ALUCtrl),
        .A      (ReadData1),
        .B      (ALU_SrcB),
        .ALUout (ALUResult),
        .Zero   (Zero)
    );

    branchAdder u_branchAdder (
        .PC            (PC),
        .Imm           (Imm),
        .Branch_Target (Branch_Target)
    );

    wire is_beq = (funct3 == 3'b000);
    wire is_bne = (funct3 == 3'b001);
    
    assign PCSrc = (Branch & ((is_beq & Zero) | (is_bne & ~Zero))) | is_jal | is_jalr;

    mux2 u_pcSrcMux (
        .A   (PC_Plus4),
        .B   (Branch_Target),
        .sel (PCSrc),
        .Y   (PC_Next)
    );

    AddressDecoder u_addrDec (
        .address         (ALUResult),
        .readEnable      (MemRead),
        .writeEnable     (MemWrite),
        .DataMemWrite    (DataMemWrite_en),
        .DataMemRead     (DataMemRead_en),
        .LEDWrite        (LEDWrite_en),
        .SwitchReadEnable(SwitchReadEnable)
    );

    DataMemory u_dataMem (
        .clk        (clk),
        .MemWrite   (DataMemWrite_en),
        .MemRead    (DataMemRead_en),
        .address    (ALUResult),
        .write_data (ReadData2),
        .read_data  (MemReadData)
    );

    assign MemOrSwitchData = SwitchReadEnable ? {26'b0, switch_in} : MemReadData;

    mux2 u_wbMux (
        .A   (ALUResult),
        .B   (MemOrSwitchData),
        .sel (MemtoReg),
        .Y   (WriteBackData)
    );

    // =========================================================================
    // LED and Seven-Segment connections
    // =========================================================================
    reg [5:0] led_reg;
    always @(posedge clk) begin
        if (reset)
            led_reg <= 6'b0;
        else if (LEDWrite_en)
            led_reg <= ReadData2[5:0];
    end
    assign led_out      = led_reg;
    assign led_write_en = LEDWrite_en;

    // Feed the LED value to the seven-segment display
    wire [15:0] countdown_val;
    assign countdown_val = {10'b0, led_reg};  // 6-bit -> 16-bit

    sevenseg_basys3 u7seg (
        .sys_clk(clk),
        .sys_rst(reset),
        .val_in(countdown_val),
        .seg(seg),
        .an(an)
    );

endmodule