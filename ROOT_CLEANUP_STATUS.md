# 根目录清理状态报告

## 🎯 清理目标
整理根目录散落的文件，建立清晰的项目结构。

## ✅ 已完成的清理

### 1. Scripts目录 (`scripts/`)
- `baseline_test` - 基准测试可执行文件
- `simple_test` - 简单测试可执行文件
- `investigate_cdr` - CDR调查工具
- `overview.sh` - 项目概览脚本
- `run_sta.tcl` - 静态时序分析脚本
- `run_sta_simple.tcl` - 简化时序分析脚本
- `synthesize_cdr.tcl` - CDR综合脚本

### 2. Tests目录 (`tests/`)
- `final_system_validation.v` - 最终系统验证测试
- `industrial_stress_test.v` - 工业级压力测试
- `system_integration_test.v` - 系统集成测试
- `verify_manchester_encoding.v` - Manchester编码验证
- `debug_protocol_mismatch.v` - 协议不匹配调试
- `investigate_cdr_behavior.v` - CDR行为调查

### 3. 已验证的核心组件
- `rtl/core/` - CDR核心模块
- `rtl/interface/` - 接口层 (Manchester编码器, SPI Master等)
- `rtl/protocol/` - 协议层 (RHS2116编码/解码)
- `rtl/clocking/` - 时钟管理 (PLL配置)

## ⚠️ 无法移动的文件 (权限问题)

以下文件由于Docker权限问题无法移动，已记录在`temp_files/`中：

### 构建输出文件
- `cdr_16x_production_ready_synth.json` - Yosys综合结果
- `cdr_16x_production_ready_synth.v` - 综合后的Verilog文件

### 时序约束文件
- `constraints_cdr.sdc` - CDR时序约束
- `rhs2116_link.sdc` - RHS2116链路约束

### 时序库文件
- `basic_timing.lib` - 基本时序库

## 📁 最终目录结构

```
spi-coax/
├── rtl/                    # 重新组织的RTL设计
│   ├── core/              # CDR核心模块
│   ├── interface/         # 接口层
│   ├── protocol/          # 协议层
│   ├── clocking/          # 时钟管理
│   └── README.md          # RTL文档
├── scripts/               # 可执行脚本和工具
├── tests/                 # 测试和验证文件
├── testbench/            # 现有测试框架
├── docs/                 # 项目文档
├── archive/              # 归档文件
├── temp_files/           # 权限问题的临时存放
├── assets/               # 项目资源
└── [核心文档文件]         # CLAUDE.md, README.md等
```

## 🔧 需要解决的问题

1. **Docker权限问题**: 部分文件属于docker用户，需要权限修复
2. **构建输出管理**: 应该建立正式的构建输出目录结构
3. **版本控制**: 清理后的文件需要提交到git

## 📊 清理统计

- **移动文件数**: 13个
- **新建目录**: 3个 (scripts, tests, temp_files)
- **剩余散落文件**: 5个 (权限问题)
- **清理完成度**: ~78%

## 🎯 后续建议

1. 修复Docker权限问题，移动剩余文件
2. 建立正式的构建输出目录结构
3. 创建项目根目录的README，说明新的组织方式
4. 提交清理后的结构到git仓库

---

**清理完成时间**: 2025-11-28
**清理人员**: Claude Code Assistant
**状态**: 大部分完成，剩余权限问题文件