`timescale 1ns / 1ps

`include "ctrl_signal_def.v"
`include "instruction_def.v"

module ControlUnit(
    input rst,
    input clk,
    input zero,
    input [6:0] opcode,
    input [6:0] Funct7,
    input [2:0] Funct3,
    output reg PCWrite,
    output reg InsMemRW,
    output reg IRWrite,
    output reg RFWrite,
    output reg DMCtrl,
    output reg ExtSel,
    output reg ALUSrcA,
    output reg [1:0] ALUSrcB,
    output reg [1:0] RegSel,
    output reg [1:0] NPCOp,
    output reg [1:0] WDSel,
    output reg [3:0] ALUOp
);

    // 多周期状态机定义
    localparam S_IF  = 3'd0;  // 取指
    localparam S_ID  = 3'd1;  // 译码
    localparam S_EX  = 3'd2;  // 执行
    localparam S_MEM = 3'd3;  // 访存
    localparam S_WB  = 3'd4;  // 写回

    reg [2:0] state, next_state;

    // 状态寄存器
    always @(posedge clk or posedge rst) begin
        if (rst)
            state <= S_IF;
        else
            state <= next_state;
    end

    // 次态逻辑
    always @(*) begin
        case (state)
            S_IF:  next_state = S_ID;
            S_ID:  next_state = S_EX;
            S_EX: begin
                case (opcode)
                    `INSTR_LW_OP:    next_state = S_MEM;
                    `INSTR_SW_OP:    next_state = S_MEM;
                    `INSTR_RTYPE_OP: next_state = S_WB;
                    `INSTR_ITYPE_OP: next_state = S_WB;
                    `INSTR_JALR_OP:  next_state = S_WB;
                    default:         next_state = S_IF;  // BEQ, BNE, JAL 执行后回IF
                endcase
            end
            S_MEM: begin
                case (opcode)
                    `INSTR_LW_OP: next_state = S_WB;
                    default:      next_state = S_IF;  // SW 访存后回IF
                endcase
            end
            S_WB:  next_state = S_IF;
            default: next_state = S_IF;
        endcase
    end

    // 输出逻辑
    always @(*) begin
        // 默认控制信号
        PCWrite  = 1'b0;
        InsMemRW = 1'b0;
        IRWrite  = 1'b0;
        RFWrite  = 1'b0;
        DMCtrl   = `DMCtrl_RD;
        ExtSel   = `ExtSel_SIGNED;
        ALUSrcA  = `ALUSrcA_A;
        ALUSrcB  = `ALUSrcB_B;
        RegSel   = `RegSel_else;
        NPCOp    = `NPC_PC;
        WDSel    = `WDSel_FromALU;
        ALUOp    = `ALUOp_ADD;

        case (state)
            // ========== 取指阶段 ==========
            S_IF: begin
                InsMemRW = 1'b1;    // 读指令存储器
                IRWrite  = 1'b1;    // 写入IR
                PCWrite  = 1'b1;    // 更新PC
                NPCOp    = `NPC_PC; // PC+4
            end

            // ========== 译码阶段 ==========
            S_ID: begin
                // 寄存器读取由硬件自动完成(组合逻辑)
                // Flopr在时钟沿锁存RD1、RD2
                // 设置EXT的扩展模式
                case (opcode)
                    `INSTR_ITYPE_OP: begin
                        case (Funct3)
                            `INSTR_ORI_FUNCT: ExtSel = `ExtSel_ZERO;
                            default:          ExtSel = `ExtSel_SIGNED;
                        endcase
                    end
                    default: ExtSel = `ExtSel_SIGNED;
                endcase
            end

            // ========== 执行阶段 ==========
            S_EX: begin
                case (opcode)
                    `INSTR_RTYPE_OP: begin
                        ALUSrcA = `ALUSrcA_A;
                        ALUSrcB = `ALUSrcB_B;
                        case ({Funct7, Funct3})
                            `INSTR_ADD_FUNCT: ALUOp = `ALUOp_ADD;
                            `INSTR_SUB_FUNCT: ALUOp = `ALUOp_SUB;
                            `INSTR_AND_FUNCT: ALUOp = `ALUOp_AND;
                            `INSTR_OR_FUNCT:  ALUOp = `ALUOp_OR;
                            `INSTR_XOR_FUNCT: ALUOp = `ALUOp_XOR;
                            `INSTR_SLL_FUNCT: ALUOp = `ALUOp_SLL;
                            `INSTR_SRL_FUNCT: ALUOp = `ALUOp_SRL;
                            `INSTR_SRA_FUNCT: ALUOp = `ALUOp_SRA;
                            default:          ALUOp = `ALUOp_ADD;
                        endcase
                    end

                    `INSTR_ITYPE_OP: begin
                        ALUSrcA = `ALUSrcA_A;
                        ALUSrcB = `ALUSrcB_Imm;
                        case (Funct3)
                            `INSTR_ORI_FUNCT: begin
                                ALUOp  = `ALUOp_OR;
                                ExtSel = `ExtSel_ZERO;
                            end
                            default: begin
                                ALUOp  = `ALUOp_ADD;
                                ExtSel = `ExtSel_SIGNED;
                            end
                        endcase
                    end

                    `INSTR_LW_OP: begin
                        ALUSrcA = `ALUSrcA_A;
                        ALUSrcB = `ALUSrcB_Imm;
                        ALUOp   = `ALUOp_ADD;
                        ExtSel  = `ExtSel_SIGNED;
                    end

                    `INSTR_SW_OP: begin
                        ALUSrcA = `ALUSrcA_A;
                        ALUSrcB = `ALUSrcB_Imm;
                        ALUOp   = `ALUOp_ADD;
                        ExtSel  = `ExtSel_SIGNED;
                    end

                    `INSTR_BTYPE_OP: begin
                        ALUSrcA = `ALUSrcA_A;
                        ALUSrcB = `ALUSrcB_B;
                        ALUOp   = `ALUOp_SUB;
                        case (Funct3)
                            `INSTR_BEQ_FUNCT: begin
                                NPCOp   = `NPC_Offset12;
                                PCWrite = zero;       // 仅当相等(zero=1)时更新PC
                            end
                            `INSTR_BNE_FUNCT: begin
                                NPCOp   = `NPC_Offset12;
                                PCWrite = ~zero;      // 仅当不等(zero=0)时更新PC
                            end
                            default: begin
                                NPCOp   = `NPC_PC;
                                PCWrite = 1'b0;
                            end
                        endcase
                    end

                    `INSTR_JAL_OP: begin
                        NPCOp   = `NPC_Offset20;
                        PCWrite = 1'b1;
                        // rd写PC+4在WB阶段不需要,JAL在EX直接写回
                        RFWrite = 1'b1;
                        RegSel  = `RegSel_rd;
                        WDSel   = `WDSel_FromPC;
                    end

                    `INSTR_JALR_OP: begin
                        ALUSrcA = `ALUSrcA_A;
                        ALUSrcB = `ALUSrcB_Imm;
                        ALUOp   = `ALUOp_ADD;
                        ExtSel  = `ExtSel_SIGNED;
                        NPCOp   = `NPC_rs;
                        PCWrite = 1'b1;
                    end
                endcase
            end

            // ========== 访存阶段 ==========
            S_MEM: begin
                case (opcode)
                    `INSTR_LW_OP: begin
                        DMCtrl = `DMCtrl_RD;
                    end
                    `INSTR_SW_OP: begin
                        DMCtrl = `DMCtrl_WR;
                    end
                endcase
            end

            // ========== 写回阶段 ==========
            S_WB: begin
                case (opcode)
                    `INSTR_RTYPE_OP: begin
                        RFWrite = 1'b1;
                        RegSel  = `RegSel_rd;
                        WDSel   = `WDSel_FromALU;
                    end
                    `INSTR_ITYPE_OP: begin
                        RFWrite = 1'b1;
                        RegSel  = `RegSel_rd;
                        WDSel   = `WDSel_FromALU;
                    end
                    `INSTR_LW_OP: begin
                        RFWrite = 1'b1;
                        RegSel  = `RegSel_rd;
                        WDSel   = `WDSel_FromMEM;
                    end
                    `INSTR_JALR_OP: begin
                        RFWrite = 1'b1;
                        RegSel  = `RegSel_rd;
                        WDSel   = `WDSel_FromPC;
                    end
                endcase
            end
        endcase
    end

endmodule