# ============================================================================
# SPI-Coax ECP5 Architecture Makefile
# ============================================================================
# 开发和测试自动化脚本
# 支持: 编译、测试、仿真、文档生成
# ============================================================================

.PHONY: all clean test test-cdr test-integration help docs docker-run

# 默认目标
all: test

# 项目目录
RTL_DIR = rtl
TEST_DIR = testbench
DOCS_DIR = docs

# 工具配置
IVERILOG = iverilog
VVP = vvp
GTKWAVE = gtkwave
COCOTB = cocotb-test
DOCKER_IMG = crpi-5901rc39czlvlzc5.cn-beijing.personal.cr.aliyuncs.com/open-v/openv-dev:amd64-latest

# RTL源文件
CDR_SRC = $(RTL_DIR)/cdr/cdr_16x_digital_simple.v
PLL_SRC = $(RTL_DIR)/pll/pll_ecp5.v
DECODER_SRC = $(RTL_DIR)/decoder/rhs2116_link_decoder_ecp5.v
COMMON_SRC = $(RTL_DIR)/common/frame_sync_100m.v $(RTL_DIR)/common/async_fifo_generic.v

# 测试文件
CDR_TB = $(RTL_DIR)/legacy/tb_simple_ecp5.v
SYSTEM_TB = $(RTL_DIR)/legacy/tb_ecp5_system.v

# 输出文件
CDR_TEST = build/cdr_test
SYSTEM_TEST = build/system_test
WAVES_DIR = $(TEST_DIR)/waves

# ============================================================================
# 帮助信息
# ============================================================================
help:
	@echo "SPI-Coax ECP5 Architecture - 构建和测试工具"
	@echo "==========================================="
	@echo "可用目标:"
	@echo "  all          - 运行所有测试 (默认)"
	@echo "  test-cdr     - CDR模块功能测试"
	@echo "  test-system  - 完整系统集成测试"
	@echo "  test-cocotb  - CocoTB高级测试"
	@echo "  compile      - 编译所有测试"
	@echo "  waves        - 查看测试波形"
	@echo "  clean        - 清理构建文件"
	@echo "  docs         - 生成文档"
	@echo "  docker-run   - 启动openV开发环境"
	@echo "  help         - 显示此帮助信息"
	@echo
	@echo "示例:"
	@echo "  make test-cdr     # 运行CDR基础测试"
	@echo "  make docker-run   # 启动开发环境"
	@echo "  make clean test   # 清理并重新运行测试"

# ============================================================================
# 环境准备
# ============================================================================
docker-run:
	@echo "启动openV Docker开发环境..."
	docker run -it --rm -v $(PWD):/workspace $(DOCKER_IMG)

build-dir:
	@mkdir -p build
	@mkdir -p $(WAVES_DIR)

# ============================================================================
# 编译目标
# ============================================================================
compile: $(CDR_TEST) $(SYSTEM_TEST)

$(CDR_TEST): $(CDR_TB) $(CDR_SRC) | build-dir
	@echo "编译CDR测试..."
	$(IVERILOG) -o $@ $^

$(SYSTEM_TEST): $(SYSTEM_TB) $(CDR_SRC) $(PLL_SRC) $(DECODER_SRC) $(COMMON_SRC) | build-dir
	@echo "编译系统测试..."
	$(IVERILOG) -o $@ $^

# ============================================================================
# 测试目标
# ============================================================================
test: test-cdr test-system

test-cdr: $(CDR_TEST)
	@echo "运行CDR模块功能测试..."
	@echo "============================="
	$(VVP) $<

test-system: $(SYSTEM_TEST)
	@echo "运行完整系统集成测试..."
	@echo "============================="
	$(VVP) $<

test-cocotb:
	@echo "运行CocoTB高级测试..."
	@echo "============================="
	SIM=iverilog TOPLEVEL_LANG=verilog MODULE=cdr_16x_digital_simple $(COCOTB)

# ============================================================================
# 波形查看
# ============================================================================
waves:
	@if [ -f "$(WAVES_DIR)/tb_simple_ecp5.vcd" ]; then \
		echo "查看CDR测试波形..."; \
		$(GTKWAVE) $(WAVES_DIR)/tb_simple_ecp5.vcd; \
	else \
		echo "波形文件不存在，请先运行测试: make test-cdr"; \
	fi

# ============================================================================
# 文档生成
# ============================================================================
docs:
	@echo "生成项目文档..."
	@echo "================="
	@echo "可用文档:"
	@echo "  $(DOCS_DIR)/specs/README_ECP5.md           - 完整架构指南"
	@echo "  $(DOCS_DIR)/specs/PROJECT_INDEX_ECP5.md    - 项目索引"
	@echo "  $(DOCS_DIR)/reports/TEST_REPORT_CDR_16X.md  - CDR测试报告"
	@echo "  $(DOCS_DIR)/reports/TEST_REPORT_INTEGRATION.md - 集成测试报告"
	@echo "  $(DOCS_DIR)/specs/TurnAround.md             - 迁移技术报告"

# ============================================================================
# 代码检查
# ============================================================================
check:
	@echo "检查代码质量..."
	@echo "================="
	@if command -v verilator >/dev/null 2>&1; then \
		echo "运行Verilator语法检查..."; \
		verilator --lint-only -Wall $(SRC_DIR)/cdr/cdr_16x_digital_simple.v; \
	else \
		echo "Verilator未安装，跳过语法检查"; \
	fi

# 统计代码行数
stats:
	@echo "项目代码统计:"
	@echo "============="
	@echo "Verilog代码行数:"
	@find $(SRC_DIR) -name "*.v" -exec wc -l {} + | tail -1
	@echo "测试代码行数:"
	@find $(TEST_DIR) -name "*.v" -exec wc -l {} + | tail -1
	@echo "Python测试代码行数:"
	@find $(TEST_DIR) -name "*.py" -exec wc -l {} + | tail -1 2>/dev/null || echo "无Python测试文件"

# ============================================================================
# 清理目标
# ============================================================================
clean:
	@echo "清理构建文件..."
	rm -rf build/
	rm -f *.vcd
	rm -f *.out
	@echo "清理完成"

clean-all: clean
	@echo "清理所有生成文件..."
	rm -f $(WAVES_DIR)/*.vcd
	@echo "全部清理完成"

# ============================================================================
# 安装依赖
# ============================================================================
install-deps:
	@echo "安装开发依赖..."
	@if command -v apt-get >/dev/null 2>&1; then \
		echo "使用apt-get安装..."; \
		sudo apt-get update && sudo apt-get install -y iverilog gtkwave python3-pip; \
	fi
	@if command -v pip3 >/dev/null 2>&1; then \
		echo "安装CocoTB..."; \
		pip3 install cocotb; \
	fi
	@echo "依赖安装完成"

# ============================================================================
# 发布准备
# ============================================================================
release: clean test docs
	@echo "准备发布版本..."
	@echo "================="
	@echo "✅ 代码清理完成"
	@echo "✅ 测试通过"
	@echo "✅ 文档生成完成"
	@echo "准备发布压缩包..."
	@tar -czf spi-coax-ecp5-v1.0.tar.gz \
		--exclude='.git' \
		--exclude='build' \
		--exclude='*.vcd' \
		--exclude='archive' \
		.
	@echo "✅ 发布包已生成: spi-coax-ecp5-v1.0.tar.gz"

# ============================================================================
# 开发者工具
# ============================================================================
# 快速重新编译并测试
retest: clean test

# 持续测试（用于开发调试）
watch:
	@echo "监控文件变化并自动测试..."
	@echo "按Ctrl+C停止监控"
	@while true; do \
		inotifywait -e modify $(SRC_DIR)/cdr/cdr_16x_digital_simple.v $(TEST_DIR)/verilog/tb_simple_ecp5.v 2>/dev/null && \
		echo "检测到文件变化，重新运行测试..." && \
		make test-cdr; \
	done

# 性能基准测试
benchmark: $(CDR_TEST)
	@echo "运行性能基准测试..."
	@echo "========================="
	@time $(VVP) $< > benchmark.log 2>&1
	@echo "基准测试完成，结果保存在 benchmark.log"

# ============================================================================
# 默认目标
# ============================================================================
.DEFAULT_GOAL := help