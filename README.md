# zhang_test — 多周期 RISC-V CPU 源码说明

本仓库包含一个教学/实验性质的多周期 RISC-V CPU 实现（Verilog）。

- RTL 源码：server/rtl
- 指令/测试程序：server/hex
- 仿真脚本与文件：server/sim
- 测试平台（Testbench）：server/tb

## 运行（快速）
在 `server/sim` 中使用 `Makefile`：

```bash
cd server/sim
make test
```

（`riscv_sim.v` 会使用 `../hex/code.hex` 初始化指令存储）

## 关键文件
- [server/rtl/riscv.v](server/rtl/riscv.v) — 顶层 CPU 实例与模块互连
- [server/rtl/*.v](server/rtl/) — 各个子模块的实现
- [server/rtl/includes/ctrl_signal_def.v](server/rtl/includes/ctrl_signal_def.v) — 控制信号宏定义
- [server/tb/riscv_sim.v](server/tb/riscv_sim.v) — 测试平台 (加载 `server/hex/code.hex`)
- [server/hex/code.hex](server/hex/code.hex) — 测试机器码
- [server/sim/Makefile](server/sim/Makefile) — 仿真流程

---

## 模块说明（端口与信号注释）
下列模块按文件名列出；每个模块的端口均来源于源码注释与定义。

**`riscv`** — [server/rtl/riscv.v](server/rtl/riscv.v)
- 说明：顶层多周期 CPU，实例化控制器、PC、IM、IR、RF、ALU、DM 等。
- 顶层端口：
  - `clk` (input) — 时钟
  - `rst` (input) — 异步复位
- 顶层关键内部信号（用于模块互连，均在 `riscv.v` 中声明）：
  - `PC` / `NPC` / `PCA4` (`[31:0]`) — 程序计数与下一地址
  - `out_ins` / `in_ins` (`[31:0]`) — 指令总线（IM <-> IR）
  - `RFWrite` (wire) — 寄存器写使能
  - `DMCtrl` (wire) — 数据存储器读/写控制
  - `IRWrite`, `InsMemRW`, `PCWrite` (wire) — IF/ID 控制信号
  - `ALUSrcA` (1 bit), `ALUSrcB` (2 bits) — ALU 输入选择
  - `ALUOp` (4 bits) — ALU 操作码
  - `WDSel` (2 bits), `RegSel` (2 bits) — 写回与写寄存器选择

---

**`ControlUnit`** — [server/rtl/ControlUnit.v](server/rtl/ControlUnit.v)
- 说明：多周期控制状态机（S_IF, S_ID, S_EX, S_MEM, S_WB），根据 opcode / funct 域产生控制信号。
- 端口：
  - `rst` (input) — 复位
  - `clk` (input) — 时钟
  - `zero` (input) — ALU 零标志
  - `opcode` (input, `[6:0]`) — 指令 opcode
  - `Funct7` (input, `[6:0]`) — funct7 域
  - `Funct3` (input, `[2:0]`) — funct3 域
  - 输出控制信号（均为 output reg）：
    - `PCWrite` (1 bit) — PC 写使能
    - `InsMemRW` (1 bit) — 指令存储器读使能
    - `IRWrite` (1 bit) — IR 写使能
    - `RFWrite` (1 bit) — 寄存器堆写使能
    - `DMCtrl` (1 bit) — 数据存储器读/写选择（参考 `ctrl_signal_def.v`）
    - `ExtSel` (1 bit) — 立即数符号/零扩展选择
    - `ALUSrcA` (1 bit), `ALUSrcB` (2 bits) — ALU 输入选择
    - `RegSel` (2 bits) — 写寄存器来源选择（rd/rt/31）
    - `NPCOp` (2 bits) — PC 下一地址选择
    - `WDSel` (2 bits) — 写回数据来源选择（ALU/MEM/PC）
    - `ALUOp` (4 bits) — ALU 操作编码

---

**`PC`** — [server/rtl/PC.v](server/rtl/PC.v)
- 说明：程序计数寄存器（受 `PCWrite` 控制）。
- 端口：
  - `clk` (input)
  - `rst` (input) — 复位后 `PC` = 0
  - `PCWrite` (input) — 写使能
  - `NPC` (input, `[31:0]`) — 下一条地址
  - `PC` (output reg, `[31:0]`) — 当前 PC

---

**`NPC`** — [server/rtl/NPC.v](server/rtl/NPC.v)
- 说明：计算下一条指令地址（PC+4 / branch / jal / jalr）。
- 端口：
  - `NPCOp` (input, `[1:0]`) — 选择类型（`NPC_PC` / `NPC_Offset12` / `NPC_rs` / `NPC_Offset20`）
  - `Offset12` (input, `[12:1]`) — B-type 偏移域（源码按位域组织）
  - `Offset20` (input, `[20:1]`) — JAL 偏移域
  - `PC` (input, `[31:0]`) — 当前 PC
  - `PC_IF` (input, `[31:0]`) — IF 阶段保存的 PC（用于偏移计算）
  - `rs` (input, `[31:0]`) — 寄存器 rs 的值（JALR 计算）
  - `jalr_target` (input, `[31:0]`) — ALU 输出作为 jalr 目标
  - `PCA4` (output reg, `[31:0]`) — PC_IF + 4
  - `NPC` (output reg, `[31:0]`) — 计算得到的下一地址

---

**`IM`** — [server/rtl/IM.v](server/rtl/IM.v)
- 说明：指令存储（在仿真中由 `riscv_sim.v` 用 `code.hex` 初始化）。
- 端口：
  - `InsMemRW` (input) — 指令存储器读取使能（源码中用于触发读取）
  - `addr` (input, `[11:2]`) — 地址位（使用高位寻址，范围对应 memory[0:1023]）
  - `Ins` (output reg, `[31:0]`) — 读出的指令

---

**`IR`** — [server/rtl/IR.v](server/rtl/IR.v)
- 说明：指令寄存器；在 IF 阶段当 `IRWrite` 为高时锁存从 IM 输入的指令。
- 端口：
  - `in_ins` (input, `[31:0]`) — 从 IM 的指令数据
  - `clk` (input)
  - `IRWrite` (input) — 写使能
  - `out_ins` (output reg, `[31:0]`) — 输出供译码使用的指令

---

**`RF`（寄存器堆）** — [server/rtl/RF.v](server/rtl/RF.v)
- 说明：32x32 寄存器堆，`R[0]` 恒为 0。写在时钟上升沿执行（当 `WR != 0 && RFWrite==1`）。
- 端口：
  - `RR1` (input, `[4:0]`) — 读取寄存器 1 地址
  - `RR2` (input, `[4:0]`) — 读取寄存器 2 地址
  - `WR` (input, `[4:0]`) — 写寄存器地址
  - `WD` (input, `[31:0]`) — 写数据
  - `RFWrite` (input) — 写使能
  - `clk` (input)
  - `RD1` (output, `[31:0]`) — 读出寄存器 1 的数据
  - `RD2` (output, `[31:0]`) — 读出寄存器 2 的数据

---

**`MUX_3to1` / `MUX_3to1_LMD` / `MUX_3to1_B` / `MUX_2to1_A`** — 多路选择器
- `MUX_3to1` ([server/rtl/MUX_3to1.v])：选择写寄存器地址（`X/Y/Z` → `out`，`control` 为 `RegSel`）
  - `X, Y, Z` (input, `[4:0]`), `control` (input, `[1:0]`), `out` (output, `[4:0]`)
- `MUX_3to1_LMD` ([server/rtl/MUX_3to1_LMD.v])：写回数据选择（ALU/MEM/PC+4）
  - `X, Y, Z` (input, `[31:0]`), `control` (input, `[1:0]`), `out` (output reg, `[31:0]`)
- `MUX_3to1_B` ([server/rtl/MUX_3to1_B.v])：给 ALU B 端选择（B / Imm / Offset）
  - `X` (input, `[31:0]`), `Y` (input, `[31:0]`), `Z` (input, `[11:0]`), `control` (input, `[1:0]`), `out` (output signed `[31:0]`)
- `MUX_2to1_A` ([server/rtl/MUX_2to1_A.v])：ALU A 端选择（`X` 或 `Y`）
  - `X, Y` (input, `[31:0]`), `control` (input, `1`), `out` (output `[31:0]`)

---

**`ALU`** — [server/rtl/ALU.v](server/rtl/ALU.v)
- 说明：算术逻辑单元，支持 ADD/SUB/AND/OR/XOR/SLL/SRL/SRA/BR（比较）等。
- 端口：
  - `A` (input `[31:0]`)
  - `B` (input `[31:0]`)
  - `ALUOp` (input `[3:0]`) — 操作选择（见 `ctrl_signal_def.v` 中的 `ALUOp_*` 宏）
  - `ALU_result` (output reg `[31:0]`)
  - `zero` (output) — 结果是否为 0（用于分支判断）

---

**`Flopr`** — [server/rtl/Flopr.v](server/rtl/Flopr.v)
- 说明：带复位的寄存器，用作阶段之间的数据锁存（例如锁存 RD1/RD2/ALU_result）。
- 端口：
  - `clk`, `rst` (input)
  - `in_data` (input `[31:0]`)
  - `out_data` (output reg `[31:0]`)

---

**`DM`（数据存储器）** — [server/rtl/DM.v](server/rtl/DM.v)
- 说明：简单同步数据存储器，`memory[0:1023]`，地址使用 `Addr[11:2]` 对应 1024 个字地址。
- 端口：
  - `Addr` (input `[11:2]`) — 地址切片（10 位，索引 0..1023）
  - `WD` (input `[31:0]`) — 写数据
  - `clk` (input)
  - `DMCtrl` (input) — 读/写 控制（`DMCtrl_WR` / `DMCtrl_RD`）
  - `RD` (output reg `[31:0]`) — 读数据

---

## 控制/指令宏
重要宏定义位于 [server/rtl/includes/ctrl_signal_def.v](server/rtl/includes/ctrl_signal_def.v) 与 [server/rtl/includes/instruction_def.v](server/rtl/includes/instruction_def.v)。
举例：
- `NPC_PC` / `NPC_Offset12` / `NPC_rs` / `NPC_Offset20` — NPC 选择
- `ALUSrcB_B` / `ALUSrcB_Imm` / `ALUSrcB_Offset` — ALU B 源选择
- `WDSel_FromALU` / `WDSel_FromMEM` / `WDSel_FromPC` — 写回数据来源
- `DMCtrl_RD` / `DMCtrl_WR` — DM 读/写
- 指令类型 `INSTR_RTYPE_OP` / `INSTR_ITYPE_OP` / `INSTR_LW_OP` / `INSTR_SW_OP` / `INSTR_BTYPE_OP` / `INSTR_JAL_OP` / `INSTR_JALR_OP` 定义在 `instruction_def.v` 中

---

## 信号通路（简化流程图）
下面的流程图为简化视图，表示主要数据/控制流向（非时序流水图）。

```mermaid
flowchart LR
  PC[PC]
  IM["IM\n(address -> memory[0:1023])"]
  IR["IR\n(out_ins)"]
  CTRL[ControlUnit]
  RF["RF\n(RD1/RD2)"]
  FLOP_A["Flopr A\n(RD1_r)"]
  FLOP_B["Flopr B\n(RD2_r)"]
  MUX_A[MUX_2to1_A]
  MUX_B[MUX_3to1_B]
  ALU[ALU]
  FLOP_ALU["Flopr ALUOut"]
  MUX_WD["MUX_3to1_LMD\n(writeback)"]
  DM[DM]
  MUX_WR["MUX_3to1\n(write reg select)"]
  NPC[NPC]

  PC --> IM
  IM --> IR
  IR --> CTRL
  IR --> RF
  RF --> FLOP_A
  RF --> FLOP_B

  FLOP_A --> MUX_A
  FLOP_B --> MUX_B
  MUX_A --> ALU
  MUX_B --> ALU
  ALU --> FLOP_ALU
  FLOP_ALU --> MUX_WD
  DM --> MUX_WD
  MUX_WD --> RF

  CTRL --> MUX_A
  CTRL --> MUX_B
  CTRL --> MUX_WD
  CTRL --> MUX_WR
  MUX_WR --> RF

  PC --> NPC
  CTRL --> PC
```

图注：箭头表示数据或控制方向；锁存（`Flopr`）代表跨时钟阶段的数据保持；`ControlUnit` 基于 opcode/funct 控制 MUX 与写使能。

---

## 仿真与测试
- 仿真：在 `server/sim` 运行 `make test`（使用 VCS 方式编译/运行），`files.f` 列出了 RTL 与 TB。
- 测试程序：`server/hex/code.hex`，`server/tb/riscv_sim.v` 在初始化时将其加载到 `U_RISCV.U_IM.memory`。

---




