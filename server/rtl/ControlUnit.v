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

        if (rst) begin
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
        end else begin
            // 基本取指阶段默认打开
            PCWrite  = 1'b1;
            IRWrite  = 1'b1;
            InsMemRW = 1'b1;

            case (opcode)
                `INSTR_RTYPE_OP: begin
                    RFWrite  = 1'b1;
                    RegSel   = `RegSel_rd;
                    WDSel    = `WDSel_FromALU;
                    ALUSrcB  = `ALUSrcB_B;
                    NPCOp    = `NPC_PC;
                    case ({Funct7, Funct3})
                        `INSTR_ADD_FUNCT: ALUOp = `ALUOp_ADD;
                        `INSTR_SUB_FUNCT: ALUOp = `ALUOp_SUB;
                        `INSTR_AND_FUNCT: ALUOp = `ALUOp_AND;
                        `INSTR_OR_FUNCT:  ALUOp = `ALUOp_OR;
                        `INSTR_XOR_FUNCT: ALUOp = `ALUOp_XOR;
                        `INSTR_SLL_FUNCT: ALUOp = `ALUOp_SLL;
                        `INSTR_SRL_FUNCT: ALUOp = `ALUOp_SRL;
                        `INSTR_SRA_FUNCT: ALUOp = `ALUOp_SRA;
                        default:         ALUOp = `ALUOp_ADD;
                    endcase
                end

                `INSTR_ITYPE_OP: begin
                    RFWrite  = 1'b1;
                    RegSel   = `RegSel_rt;
                    WDSel    = `WDSel_FromALU;
                    ALUSrcB  = `ALUSrcB_Imm;
                    NPCOp    = `NPC_PC;
                    case (Funct3)
                        `INSTR_ADDI_FUNCT: begin
                            ALUOp  = `ALUOp_ADD;
                            ExtSel = `ExtSel_SIGNED;
                        end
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
                    RFWrite  = 1'b1;
                    RegSel   = `RegSel_rt;
                    WDSel    = `WDSel_FromMEM;
                    DMCtrl   = `DMCtrl_RD;
                    ALUSrcB  = `ALUSrcB_Offset;
                    ALUOp    = `ALUOp_ADD;
                    ExtSel   = `ExtSel_SIGNED;
                    NPCOp    = `NPC_PC;
                end

                `INSTR_SW_OP: begin
                    RFWrite  = 1'b0;
                    DMCtrl   = `DMCtrl_WR;
                    ALUSrcB  = `ALUSrcB_Offset;
                    ALUOp    = `ALUOp_ADD;
                    ExtSel   = `ExtSel_SIGNED;
                    NPCOp    = `NPC_PC;
                end

                `INSTR_BTYPE_OP: begin
                    RFWrite  = 1'b0;
                    ALUSrcB  = `ALUSrcB_Offset;
                    ALUOp    = `ALUOp_BR;
                    ExtSel   = `ExtSel_SIGNED;
                    case (Funct3)
                        `INSTR_BEQ_FUNCT: begin
                            NPCOp = (zero) ? `NPC_Offset12 : `NPC_PC;
                        end
                        `INSTR_BNE_FUNCT: begin
                            NPCOp = (~zero) ? `NPC_Offset12 : `NPC_PC;
                        end
                        default: begin
                            NPCOp = `NPC_PC;
                        end
                    endcase
                end

                `INSTR_JAL_OP: begin
                    RFWrite  = 1'b1;
                    RegSel   = `RegSel_31;
                    WDSel    = `WDSel_FromPC;
                    NPCOp    = `NPC_Offset20;
                    ALUOp    = `ALUOp_ADD;
                    ExtSel   = `ExtSel_SIGNED;
                end

                `INSTR_JALR_OP: begin
                    RFWrite  = 1'b1;
                    RegSel   = `RegSel_31;
                    WDSel    = `WDSel_FromPC;
                    ALUSrcB  = `ALUSrcB_Offset;
                    NPCOp    = `NPC_rs;
                    ALUOp    = `ALUOp_ADD;
                    ExtSel   = `ExtSel_SIGNED;
                end

                default: begin
                    PCWrite  = 1'b1;
                    NPCOp    = `NPC_PC;
                end
            endcase
        end
    end

endmodule