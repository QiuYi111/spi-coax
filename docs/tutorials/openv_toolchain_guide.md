# OpenV工具链完整使用指南

## 🎯 概述

OpenV是一个专门为芯片设计和验证打造的完整Docker开发环境，集成了业界领先的开源EDA工具链和Python验证框架。本文档提供完整的使用指南。

## 🛠️ 工具链组件

### 核心EDA工具
- **Icarus Verilog 11.0** - Verilog仿真器（CocoTB兼容，推荐）
- **Verilator 4.038** - Verilog/SystemVerilog综合和仿真工具（独立使用）
- **Yosys 0.9** - 逻辑综合框架
- **OpenSTA 2.7.0** - 静态时序分析
- **GTKWave** - 波形查看器
- **Verible v0.0-4023** - SystemVerilog工具链（lint/format）

### Python验证生态
- **Python 3.10.12** - 主要编程环境
- **CocoTB 2.0.1** - 协同仿真验证框架（与Icarus Verilog完美集成）
- **CocoTB-Bus 0.3.0** - 总线验证库
- **pytest 9.0.1** - Python测试框架

### 开发工具
- **GCC/G++ 11.4.0** - C/C++编译器
- **GNU Make 4.3** - 构建系统
- **Git 2.34.1** - 版本控制

## 🚀 快速开始

### 1. 拉取Docker镜像

```bash
# AMD64架构（推荐）
docker pull crpi-5901rc39czlvlzc5.cn-beijing.personal.cr.aliyuncs.com/open-v/openv-dev:amd64-latest

# ARM64架构（Apple Silicon）
docker pull crpi-5901rc39czlvlzc5.cn-beijing.personal.cr.aliyuncs.com/open-v/openv-dev:latest
```

### 2. 启动开发环境

```bash
# 基本使用
docker run -it --rm -v $(pwd):/workspace \
  crpi-5901rc39czlvlzc5.cn-beijing.personal.cr.aliyuncs.com/open-v/openv-dev:amd64-latest

# 后台运行（推荐）
docker run -it -d --name openv-dev \
  -v $(pwd):/workspace \
  crpi-5901rc39czlvlzc5.cn-beijing.personal.cr.aliyuncs.com/open-v/openv-dev:amd64-latest

# 进入运行中的容器
docker exec -it openv-dev bash
```

### 3. 激活环境

```bash
# 必须激活Python环境
source /opt/asic_env/bin/activate
```

## 📝 工具使用指南

### Icarus Verilog仿真

#### 基本编译和运行
```bash
# 编译Verilog文件
iverilog -o simulation module.v tb_module.v

# 运行仿真
vvp simulation

# 生成波形文件
iverilog -o simulation -g2012 module.v tb_module.v
vvp simulation +vcd
```

#### 调试选项
```bash
# 显示编译详情
iverilog -v module.v tb_module.v

# 指定时间精度
iverilog -s top_module -t ps module.v tb_module.v
```

### Verilator综合和仿真

#### 基本使用
```bash
# 检查语法
verilator --lint-only -Wall module.v

# 编译成C++可执行文件
verilator --binary --cc -Wall module.v

# 运行仿真
./obj_dir/Vmodule

# 生成波形
verilator --binary --cc --trace module.v
./obj_dir/Vmodule +vcd
```

#### 高级选项
```bash
# SystemVerilog支持
verilator --binary --cc -Wall -sv module.sv

# 包含目录
verilator --binary --cc -Wall -Iinclude module.v

# 优化级别
verilator --binary --cc -O3 module.v
```

### Yosys逻辑综合

#### 基本综合流程
```bash
# 交互式Yosys
yosys

# 命令行综合
yosys -p "read -sv design.v; synth; write -aiverilog design_synth.v"

# 针对特定FPGA
yosys -p "read -sv design.v; synth -top top -family ecp5; write_edif design.edif"
```

#### 综合脚本示例
```tcl
# synthesis.tcl
read -sv design.v
hierarchy -check -top top
proc -nomap
opt
memory -nomap
techmap -map +/ecp5/cells_map.v
abc -dff -liberty /usr/local/share/ecp5/cells.lib
clean
write_json design.json
write_edif design.edif
```

### OpenSTA时序分析

#### 基本时序分析
```bash
# 交互式STA
sta

# 读取设计和分析
sta -f analysis.tcl
```

#### 时序约束示例
```tcl
# constraints.sdc
read_liberty /path/to/standard_cells.lib
read_verilog design.v
link_design top

create_clock clk -period 10 -waveform {0 5}
set_input_delay 2 -clock clk [get_ports data_in]
set_output_delay 2 -clock clk [get_ports data_out]

report_checks -path_delay max
report_checks -path_delay min
```

### CocoTB验证框架

#### 环境配置
```bash
# 必须激活Python环境
source /opt/asic_env/bin/activate

# 检查CocoTB版本
python3 -c "import cocotb; print('CocoTB version:', cocotb.__version__)"
```

#### 创建CocoTB测试
```python
# test_module.py
import cocotb
from cocotb.triggers import Timer, RisingEdge, FallingEdge
from cocotb.clock import Clock

@cocotb.test()
async def test_basic_function(dut):
    """基本功能测试"""

    # 创建时钟
    cocotb.start_soon(Clock(dut.clk, 10, units="ns").start())

    # 复位序列
    dut.reset.value = 1
    await Timer(10, unit="ns")
    dut.reset.value = 0
    await Timer(10, unit="ns")

    # 测试逻辑
    for i in range(100):
        await RisingEdge(dut.clk)
        # 验证逻辑
```

#### CocoTB Makefile配置
```makefile
# Makefile (推荐使用Icarus Verilog)
SIM = icarus
TOPLEVEL_LANG = verilog
COCOTB_TEST_MODULES = test_module
COCOTB_TOPLEVEL = design_module
VERILOG_SOURCES = design.v

# 可选：额外选项
COMPILE_ARGS += -Wall
SIM_ARGS += -g2012

include $(shell cocotb-config --makefiles)/Makefile.sim
```

#### 运行CocoTB测试
```bash
# 运行所有测试
make

# 运行特定测试
make SIM=icarus COCOTB_TESTCASE=test_specific_function

# 清理构建文件
make clean
```

### Verible工具链

#### 代码格式化
```bash
# 格式化单个文件
verible-verilog-format --inplace module.v

# 格式化整个项目
find . -name "*.v" -exec verible-verilog-format --inplace {} +

# 检查但不修改
verible-verilog-format module.v > formatted_module.v
```

#### 代码检查
```bash
# 基本lint检查
verible-verilog-lint module.v

# 严格检查
verible-verilog-lint --lint_fatal module.v

# 自定义规则
verible-verilog-lint --rules my_rules.config module.v
```

## 🔄 完整工作流程

### 1. 基本仿真验证
```bash
# 1.1 语法检查
verilator --lint-only -Wall design.v

# 1.2 功能仿真
iverilog -o tb_sim design.v tb_design.v
vvp tb_sim

# 1.3 查看波形
gtkwave tb_sim.vcd
```

### 2. CocoTB高级验证
```bash
# 2.1 激活环境
source /opt/asic_env/bin/activate

# 2.2 运行Python测试
cd testbench
make  # 使用配置好的Makefile

# 2.3 查看测试结果
cat results.xml
```

### 3. 综合到FPGA
```bash
# 3.1 Yosys综合
yosys -p "read -sv design.v; synth -family ecp5; write_edif design.edif"

# 3.2 时序分析
sta -f constraints.sdc

# 3.3 生成报告
yosys -p "read -sv design.v; synth; show -format png -prefix design"
```

## 🚨 重要注意事项

### 版本兼容性详解
- **❌ CocoTB 2.0.1 + Verilator 4.038**: 版本不兼容（需要Verilator ≥ 5.036）
- **✅ CocoTB 2.0.1 + Icarus Verilog 11.0**: 完美兼容，推荐使用
- **✅ Verilator 4.038**: 可独立使用（语法检查、综合），但不能与CocoTB集成
- **⚠️  其他商业仿真器**: 未安装（ModelSim、VCS、Questa等）
- **❌ GHDL**: VHDL仿真器未安装

### 环境激活
```bash
# 每次进入容器后必须激活
source /opt/asic_env/bin/activate

# 验证激活成功
which python3  # 应该显示 /opt/asic_env/bin/python3
```

### 路径和权限
```bash
# 确保工作目录挂载正确
-v $(pwd):/workspace

# 避免权限问题
sudo chown -R $USER:$USER .
```

## 📁 项目结构示例

```
my_project/
├── src/
│   ├── rtl/
│   │   ├── top.v
│   │   ├── module1.v
│   │   └── module2.v
│   └── tb/
│       ├── tb_top.py
│       ├── tb_module1.py
│       └── Makefile
├── scripts/
│   ├── synthesis.tcl
│   ├── constraints.sdc
│   └── run_regression.sh
├── doc/
│   └── README.md
├── Makefile          # 主Makefile
└── Dockerfile        # 可选自定义配置
```

## 🔧 高级配置

### 自定义Docker配置
```dockerfile
# Dockerfile
FROM crpi-5901rc39czlvlzc5.cn-beijing.personal.cr.aliyuncs.com/open-v/openv-dev:amd64-latest

# 安装额外工具
RUN apt-get update && apt-get install -y \
    python3-numpy \
    python3-matplotlib

# 复制项目文件
COPY . /workspace
WORKDIR /workspace

# 默认命令
CMD ["source", "/opt/asic_env/bin/activate", "&&", "bash"]
```

### Docker Compose配置
```yaml
# docker-compose.yml
version: '3.8'
services:
  openv-dev:
    image: crpi-5901rc39czlvlzc5.cn-beijing.personal.cr.aliyuncs.com/open-v/openv-dev:amd64-latest
    container_name: openv-dev-workspace
    volumes:
      - .:/workspace
      - ~/.gitconfig:/root/.gitconfig:ro
    working_dir: /workspace
    stdin_open: true
    tty: true
    command: /bin/bash
```

### 自动化脚本
```bash
#!/bin/bash
# run_regression.sh

echo "Starting regression tests..."

# 激活环境
source /opt/asic_env/bin/activate

# 语法检查
echo "Running syntax checks..."
find . -name "*.v" -exec verilator --lint-only -Wall {} \;

# 功能仿真
echo "Running functional simulation..."
iverilog -o sim_tb src/rtl/*.v src/tb/*.v
vvp sim_tb

# CocoTB测试
echo "Running CocoTB tests..."
cd src/tb && make

# 综合
echo "Running synthesis..."
yosys -p "read -sv src/rtl/*.v; synth -top top; write_edif synthesized.edif"

echo "Regression complete!"
```

## 🐛 故障排除

### 常见问题

#### 1. CocoTB导入错误
```bash
# 确保激活环境
source /opt/asic_env/bin/activate

# 检查Python路径
which python3  # 应该指向 /opt/asic_env/bin/python3
```

#### 2. Verilator版本不兼容
```bash
# 检查版本
verilator --version

# 使用Icarus替代CocoTB + Verilator
SIM = icarus  # 在Makefile中
```

#### 3. 权限问题
```bash
# 修复文件权限
sudo chown -R $USER:$USER .

# 重新启动容器
docker run --rm -v $(pwd):/workspace openv-dev
```

#### 4. 内存不足
```bash
# 增加Docker内存限制（在Docker Desktop中设置）
# 最小4GB，推荐8GB
```

### 调试技巧

#### 查看详细输出
```bash
# Icarus Verilog详细输出
iverilog -v -o sim design.v tb_design.v

# Yosys详细模式
yosys -l yosys.log -p "read -sv design.v; synth"

# CocoTB调试
export COCOTB_LOG_LEVEL=DEBUG
make
```

#### 检查工具可用性
```bash
# 检查所有工具
for tool in iverilog verilator yosys sta gtkwave; do
    echo "$tool: $(which $tool) - $($tool --version 2>/dev/null | head -1)"
done
```

## 🎯 **工具兼容性和推荐工作流程**

### 完整工具兼容性矩阵

| 工具组合 | 状态 | 说明 | 推荐用途 |
|---------|------|------|----------|
| **Icarus Verilog + CocoTB** | ✅ 完全兼容 | 版本完美匹配 | 高级验证、Python测试 |
| **Verilator 4.038 + CocoTB** | ❌ 版本不兼容 | 需要Verilator ≥ 5.036 | 不推荐集成 |
| **Verilator 4.038 (独立)** | ✅ 完全可用 | 语法检查、综合 | 代码质量、性能验证 |
| **Yosys + OpenSTA** | ✅ 工作流兼容 | 需要手动文件转换 | FPGA/ASIC综合到时序 |
| **Verible + 任何工具** | ✅ 前端兼容 | 代码质量和格式化 | 所有项目通用 |

### 推荐的完整验证工作流程

#### **阶段1: 代码质量检查**
```bash
# 1.1 代码格式化
verible-verilog-format --inplace src/rtl/*.v

# 1.2 静态代码检查
verible-verilog-lint src/rtl/*.v

# 1.3 语法验证（独立Verilator）
verilator --lint-only -Wall src/rtl/*.v
```

#### **阶段2: 功能验证（推荐CocoTB + Icarus）**
```bash
# 2.1 激活Python环境
source /opt/asic_env/bin/activate

# 2.2 运行CocoTB测试
cd testbench
make  # 使用Icarus Verilog

# 2.3 传统Verilog仿真（备选）
iverilog -o sim src/rtl/*.v tb_*.v
vvp sim
```

#### **阶段3: 综合验证**
```bash
# 3.1 Yosys逻辑综合
yosys -p "read -sv src/rtl/*.v; synth -top top; write_edif design.edif"

# 3.2 时序分析
sta -f constraints.sdc
```

#### **阶段4: 波形分析**
```bash
# 4.1 生成波形（Icarus）
vvp sim +dumpfile=wave.vcd

# 4.2 查看波形
gtkwave wave.vcd
```

### 替代工作流程

#### **方案A: 轻量级验证**
- 使用场景：快速功能验证
- 工具组合：Icarus Verilog + GTKWave
- 优点：简单快速，无需Python环境
- 缺点：缺乏高级验证功能

```bash
iverilog -o tb_sim src/rtl/*.v tb_design.v
vvp tb_sim +dumpfile=wave.vcd
gtkwave wave.vcd
```

#### **方案B: 代码质量优先**
- 使用场景：生产代码质量保证
- 工具组合：Verilator + Verible + Yosys
- 优点：严格的语法和风格检查
- 缺点：缺乏Python验证生态

```bash
verilator --lint-only -Wall src/rtl/*.v
verible-verilog-lint src/rtl/*.v
yosys -p "read -sv src/rtl/*.v; synth"
```

#### **方案C: 现代验证方法**
- 使用场景：复杂系统验证
- 工具组合：CocoTB + pytest + Icarus
- 优点：Python生态系统，高级验证功能
- 缺点：需要Python环境知识

```bash
source /opt/asic_env/bin/activate
cd testbench
pytest -v  # 运行所有Python测试
```

### 特殊场景处理

#### **遇到Verilator集成需求时**
1. **使用独立Verilator进行语法检查**：
   ```bash
   verilator --lint-only -Wall design.v
   ```

2. **生成C++模型用于性能分析**：
   ```bash
   verilator -cc design.v
   make -C obj_dir -f Vdesign.mk
   ```

3. **配合Icarus进行功能验证**：
   ```bash
   # 用Icarus做功能验证
   iverilog -o sim design.v tb_design.v
   vvp sim

   # 用Verilator做性能验证
   verilator -cc design.v
   ```

#### **处理大型项目时**
```bash
# 使用Makefile管理复杂项目
make syntax-check    # Verilator + Verible
make sim-icarus      # Icarus仿真
make sim-cocotb      # CocoTB验证
make synthesis       # Yosys综合
make sta            # OpenSTA时序分析
make all            # 运行完整流程
```

## 📚 更多资源

- [CocoTB官方文档](https://docs.cocotb.org/)
- [Yosys文档](https://yosyshq.net/yosys/)
- [Verilator用户指南](https://www.veripool.org/wiki/verilator)
- [OpenSTA手册](https://github.com/The-OpenROAD-Project/OpenSTA)

## 🤝 贡献和反馈

如有问题或建议，请通过以下方式联系：
- GitHub Issues
- 项目Wiki
- 社区论坛

---

**注意**: 本工具链专为开发和学习设计，使用时请遵守相关工具的许可证要求。