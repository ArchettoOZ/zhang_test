`timescale 1ns / 1ps

`include "ctrl_signal_def.v"

module ALU(
    input [31:0] A,
    input [31:0] B,
    input [3:0] ALUOp,
    output reg [31:0] ALU_result,
    output zero
);

    always @(*) begin
        case (ALUOp)
            `ALUOp_ADD: ALU_result = A + B; //加法
            `ALUOp_SUB: ALU_result = A - B; //减法
            `ALUOp_AND: ALU_result = A & B; //按位与
            `ALUOp_OR:  ALU_result = A | B; //按位或
            `ALUOp_XOR: ALU_result = A ^ B; //按位异或
            `ALUOp_SRA: ALU_result = $signed(A) >>> B[4:0]; //算数右移
            `ALUOp_SLL: ALU_result = A << B[4:0]; //逻辑左移
            `ALUOp_SRL: ALU_result = A >> B[4:0]; //逻辑右移
            `ALUOp_BR:  ALU_result = (A == B) ? 1 : 0; //比较相等
            default:    ALU_result = 0;
        endcase
    end

    assign zero = (ALU_result == 0) ? 1 : 0;

endmodule