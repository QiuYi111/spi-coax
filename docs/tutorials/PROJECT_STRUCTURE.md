# SPI-Coax 项目目录结构指南

## 📁 标准FPGA项目结构

本项目采用专业的RTL目录结构，符合FPGA开发项目的最佳实践。

```
spi-coax/
├── 🏗️ rtl/                           # RTL源代码 (Register Transfer Level)
│   ├── cdr/                          # 时钟数据恢复模块
│   │   ├── cdr_16x_digital_simple.v # 生产级16x CDR (推荐使用)
│   │   └── cdr_16x_digital.v        # 完整功能CDR (含SystemVerilog特性)
│   ├── pll/                          # 时钟管理模块
│   │   └── pll_ecp5.v               # ECP5 PLL配置
│   ├── decoder/                      # 接收器模块
│   │   └── rhs2116_link_decoder_ecp5.v # ECP5接收器
│   ├── common/                       # 通用功能模块
│   │   ├── frame_sync_100m.v        # 帧同步
│   │   ├── async_fifo_generic.v     # 异步FIFO
│   │   ├── frame_packer_100m.v      # 帧打包
│   │   ├── manchester_encoder_100m.v # 曼彻斯特编码
│   │   ├── spi_master_rhs2116.v     # SPI控制器
│   │   └── rhs2116_link_encoder.v   # 发送器
│   └── legacy/                       # 归档模块 (MAX 10架构)
│       ├── cdr_4x_oversampling.v    # 原4x CDR (已废弃)
│       ├── rhs2116_link_decoder.v   # 原MAX 10接收器
│       └── tb_*.v                   # 测试bench文件
├── 🧪 testbench/                     # 验证和测试框架
│   ├── cocotb/                       # Python验证框架 (推荐)
│   │   ├── test_cdr_16x_jitter.py   # 抖动压力测试
│   │   └── test_ecp5_integration.py # 系统集成测试
│   └── waves/                        # 波形文件存储
├── 📚 docs/                          # 技术文档体系
│   ├── specs/                        # 技术规格文档
│   ├── reports/                      # 测试和开发报告
│   └── tutorials/                    # 教程和分析
├── 🔧 scripts/                       # 构建和工具脚本
├── 📜 archive/                       # 其他归档文件
└── 📄 Makefile                       # 自动化构建工具
```

## 🎯 目录说明

### rtl/ - RTL源代码
采用标准的模块化设计，每个功能模块独立目录：

#### rtl/cdr/ - 时钟数据恢复
- `cdr_16x_digital_simple.v`: 生产就绪版本，使用标准Verilog
- `cdr_16x_digital.v`: 研究版本，包含SystemVerilog特性

#### rtl/pll/ - 时钟管理
- `pll_ecp5.v`: ECP5专用PLL配置，包含仿真模型

#### rtl/decoder/ - 接收器
- `rhs2116_link_decoder_ecp5.v`: ECP5架构的完整接收器

#### rtl/common/ - 通用模块
可复用的功能模块：
- 帧同步和异步FIFO
- 曼彻斯特编码器
- SPI控制器
- 数据打包器

#### rtl/legacy/ - 归档模块
保留MAX 10架构的旧实现，用于对比和参考

### testbench/ - 验证框架

#### testbench/cocotb/ - Python验证
推荐的现代验证方法，提供：
- 自动化测试执行
- 复杂场景模拟
- 统计分析和报告生成

#### testbench/waves/ - 波形存储
仿真输出波形文件的统一存储位置

### docs/ - 文档体系

#### docs/specs/ - 技术规格
核心架构和设计文档：
- `README_ECP5.md`: 完整使用指南
- `PROJECT_INDEX_ECP5.md`: 项目索引和模块概览
- `TurnAround.md`: 架构迁移技术报告

#### docs/reports/ - 测试报告
详细的验证和测试结果：
- 单模块测试报告
- 集成测试报告
- 开发完成总结

#### docs/tutorials/ - 教程和分析
学习材料和深度分析：
- 环境配置指南
- 技术分析报告
- 问题排查文档

## 🛠️ 开发工作流

### 1. 新模块开发
```bash
# 创建新的RTL模块
mkdir rtl/new_module
# 添加Verilog文件
# 对应的测试放在testbench/cocotb/
```

### 2. 模块修改
- 主要RTL文件：`rtl/*/`
- 测试文件：`testbench/cocotb/`
- 文档更新：`docs/specs/`

### 3. 构建和测试
```bash
make help          # 查看所有命令
make test-cdr      # 测试CDR模块
make docker-run    # 启动开发环境
```

## 📊 项目统计

根据最新的目录重构：
- **RTL模块**: 35个Verilog文件
- **Python测试**: 13个测试脚本
- **测试bench**: 11个Verilog测试
- **技术文档**: 24个Markdown文档

## 🎯 设计原则

### 模块化设计
- 每个功能模块独立目录
- 清晰的接口定义
- 最小化模块间耦合

### 版本管理
- ECP5架构在rtl/主目录
- MAX 10架构在rtl/legacy/
- 清晰的演进路径

### 测试策略
- Python验证框架为主
- Verilog testbench为辅
- 完整的覆盖率要求

### 文档体系
- 技术规格与代码同步更新
- 测试报告自动生成
- 教程材料便于新成员上手

## 🔗 相关文档

- [快速开始指南](../specs/README_ECP5.md)
- [开发环境配置](test_suite_readme.md)
- [测试框架说明](../reports/TEST_REPORT_INTEGRATION.md)

---

**最后更新**: 2025-11-26
**适用版本**: ECP5 Architecture v1.0
**维护状态**: Production Ready