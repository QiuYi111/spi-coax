#!/bin/bash
# ============================================================================
# SPI-Coax ECP5项目目录概览
# ============================================================================

echo "🚀 SPI-Coax ECP5 Soft-LVDS架构 - 项目概览"
echo "=============================================="
echo

echo "📁 核心目录结构:"
tree -I '.git|*.vcd|*.out|*.vvp|build|__pycache__|*.exe' -L 2 --dirsfirst

echo
echo "🏗️ ECP5核心模块 (rtl/):"
echo "  rtl/cdr/           - 16x数字CDR模块"
echo "  rtl/pll/           - ECP5 PLL配置"
echo "  rtl/decoder/       - ECP5接收器"
echo "  rtl/common/        - 通用功能模块"
echo "  rtl/legacy/        - 归档模块 (MAX 10架构)"

echo
echo "🧪 测试框架 (testbench/):"
echo "  testbench/cocotb/   - Python验证框架"
echo "  testbench/waves/    - 波形文件存储"

echo
echo "📚 文档体系 (docs/):"
echo "  docs/specs/         - 技术规格文档"
echo "  docs/reports/       - 测试和开发报告"
echo "  docs/tutorials/     - 教程和分析"

echo
echo "📊 项目统计:"
echo "  RTL模块: $(find rtl/ -name "*.v" | grep -v tb_ | wc -l) 个"
echo "  Python测试: $(find testbench/cocotb/ -name "*.py" | wc -l) 个"
echo "  测试bench: $(find rtl/legacy/ -name "tb_*.v" | wc -l) 个"
echo "  技术文档: $(find docs/ -name "*.md" | wc -l) 个"

echo
echo "🎯 快速开始命令:"
echo "  make help          - 显示所有可用命令"
echo "  make test-cdr      - 运行CDR基础测试"
echo "  make docker-run    - 启动开发环境"
echo "  make docs          - 查看文档列表"

echo
echo "📈 性能提升 (vs MAX 10):"
echo "  ✅ 4x 时序分辨率 (2ns → 0.5ns)"
echo "  ✅ 4x 抖动容限 (±6% → ±25%)"
echo "  ✅ 5x 传输距离 (3m → 15m+)"
echo "  ✅ 60% 成本降低"

echo
echo "🔗 更多信息:"
echo "  完整文档: docs/specs/README_ECP5.md"
echo "  项目索引: docs/specs/PROJECT_INDEX_ECP5.md"
echo "  测试报告: docs/reports/"