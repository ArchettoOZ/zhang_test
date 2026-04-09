`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company:
// Engineer:
//
// Create Date: 2024/11/27 10:58:52
// Design Name:
// Module Name: riscv_sim
// Project Name:
// Target Devices:
// Tool Versions:
// Description:
//
// Dependencies:
//
// Revision:
// Revision 0.01 - File Created
// Additional Comments:
//
//////////////////////////////////////////////////////////////////////////////////
`timescale 1 ps / 1 ps

module riscv_sim ();
    // Inputs
    reg clk, rst;

    riscv U_RISCV(
        .clk(clk), .rst(rst)
    );

    initial begin
        $readmemh("../hex/code.hex" ,U_RISCV.U_IM.memory) ;   //将指令送入指令存储器
        $display("Instruction memory initialized");
        $display("===== Multi-cycle RISC-V CPU Simulation =====");
        clk = 1 ;

        #5 ;       //5个时延单位后
        rst = 1 ;
        #20 ;      //20个时延单位后
        rst = 0 ;
    end

    // 监控状态机和PC
    always @(posedge clk) begin
        if (!rst) begin
            $display("Time=%0t PC=0x%08X IR=0x%08X State=%0d",
                $time, U_RISCV.U_PC.PC, U_RISCV.out_ins,
                U_RISCV.U_ControlUnit.state);
        end
    end

    always
        #(50) clk = ~clk;

    // 增加仿真时间, 多周期CPU每条指令需要3-5个时钟周期
    initial begin
        #50000;
        $display("===== Simulation Complete =====");
        $display("Final Register State:");
        $display("R[00-07]=%X %X %X %X %X %X %X %X", 0,
            U_RISCV.U_RF.register[1], U_RISCV.U_RF.register[2],
            U_RISCV.U_RF.register[3], U_RISCV.U_RF.register[4],
            U_RISCV.U_RF.register[5], U_RISCV.U_RF.register[6],
            U_RISCV.U_RF.register[7]);
        $display("R[08-15]=%X %X %X %X %X %X %X %X",
            U_RISCV.U_RF.register[8], U_RISCV.U_RF.register[9],
            U_RISCV.U_RF.register[10], U_RISCV.U_RF.register[11],
            U_RISCV.U_RF.register[12], U_RISCV.U_RF.register[13],
            U_RISCV.U_RF.register[14], U_RISCV.U_RF.register[15]);
        $display("R[16-23]=%X %X %X %X %X %X %X %X",
            U_RISCV.U_RF.register[16], U_RISCV.U_RF.register[17],
            U_RISCV.U_RF.register[18], U_RISCV.U_RF.register[19],
            U_RISCV.U_RF.register[20], U_RISCV.U_RF.register[21],
            U_RISCV.U_RF.register[22], U_RISCV.U_RF.register[23]);
        $display("R[24-31]=%X %X %X %X %X %X %X %X",
            U_RISCV.U_RF.register[24], U_RISCV.U_RF.register[25],
            U_RISCV.U_RF.register[26], U_RISCV.U_RF.register[27],
            U_RISCV.U_RF.register[28], U_RISCV.U_RF.register[29],
            U_RISCV.U_RF.register[30], U_RISCV.U_RF.register[31]);
        $finish;
    end

    initial begin
        $fsdbDumpvars(0,"riscv_sim") ; //记录设计波形
        $fsdbDumpMDA(0,"riscv_sim") ; //记录设计中数组的波形
    end

endmodule