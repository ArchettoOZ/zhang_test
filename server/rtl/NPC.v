`include "ctrl_signal_def.v"
`include "instruction_def.v"
module NPC(NPCOp,Offset12,Offset20,PC,PC_IF,rs,jalr_target,PCA4, NPC);
    input [1:0] NPCOp;          //控制信号
    input [12:1] Offset12;      //比较指令的跳转偏移量
    input [20:1] Offset20;      //跳转指令的跳转偏移量
    input [31:0] PC;            //当前PC值(用于PC+4)
    input [31:0] PC_IF;         //取指时保存的PC(用于branch/jump偏移计算)
    input [31:0] rs;            //寄存器rs1的值(用于JALR)
    input [31:0] jalr_target;   //JALR目标地址 = rs1 + imm
    output reg [31:0] PCA4;     //PC_IF+4
    output reg [31:0] NPC;      //下一条指令的地址

    wire signed [12:0] Offset13;
    wire signed [20:0] Offset21;

    assign Offset13 = $signed({Offset12[12:1],1'b0}); //实际为13位
    assign Offset21 = $signed({Offset20[20:1],1'b0}); //实际为21位

    always@(*) begin
        case(NPCOp)
            `NPC_PC         : NPC = PC + 4;                              //顺序执行
            `NPC_Offset12   : NPC = $signed({1'b0,PC_IF}) + $signed(Offset13); //B-type分支
            `NPC_rs         : NPC = {jalr_target[31:1], 1'b0};          //JALR: (rs1+imm) & ~1
            `NPC_Offset20   : NPC = $signed({1'b0,PC_IF}) + $signed(Offset21); //JAL跳转
        endcase
        PCA4 = PC_IF + 4; //计算取指PC+4的值(用于JAL/JALR写回)
    end

    
endmodule