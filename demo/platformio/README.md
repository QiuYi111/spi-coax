# PlatformIO版本的Manchester Demo系统

针对PlatformIO用户的完整Manchester编解码测试系统

## 🚀 快速开始

### 环境要求
- PlatformIO CLI或VSCode PlatformIO插件
- Arduino UNO开发板
- MAX10 FPGA开发板

### 一键部署
```bash
# 克隆项目到你的工作目录
cd /your/workspace
git clone [your-repo] .

# 进入PlatformIO项目目录
cd demo/platformio/arduino_manchester_decoder_demo

# 编译并上传
pio run --target upload

# 监控串口输出
pio device monitor --baud 115200
```

### 或者一次性执行
```bash
# 编译+上传+监控
pio run --target upload && pio device monitor --baud 115200
```

## 📁 项目结构

```
platformio/arduino_manchester_decoder_demo/
├── src/
│   └── main.cpp                    # 主程序入口
├── include/
│   └── manchester_decoder.h        # 解码器类定义
├── lib/
│   └── ManchesterDecoder/          # 自定义解码器库
│       ├── library.json
│       ├── ManchesterDecoder.h
│       └── ManchesterDecoder.cpp
├── test/
│   └── unit_tests.cpp              # 单元测试
├── platformio.ini                  # PlatformIO配置
└── README.md                       # 本文件
```

## ⚙️ 配置说明

### 支持的环境
- `uno` - Arduino UNO (默认)
- `uno_debug` - 调试版本 (启用详细日志)
- `uno_test` - 单元测试版本
- `nano` - Arduino Nano
- `promicro` - Arduino Pro Micro

### 编译选项
```bash
# 标准编译
pio run

# 调试版本 (启用DEBUG_MANCHESTER和VERBOSE_LOGGING)
pio run -e uno_debug

# 运行单元测试
pio test -e uno

# 查看所有可用环境
pio project config
```

## 🔧 开发工作流

### 日常开发
```bash
# 1. 修改代码
vim src/main.cpp

# 2. 编译检查
pio run

# 3. 上传到Arduino
pio run --target upload

# 4. 监控输出
pio device monitor

# 5. 或者一次性执行
pio run --target upload && pio device monitor
```

### 调试模式
```bash
# 使用调试环境编译和上传
pio run -e uno_debug --target upload

# 监控时会显示更详细的调试信息
pio device monitor --baud 115200
```

### 运行测试
```bash
# 上传并运行单元测试
pio test -e uno --upload-port /dev/ttyUSB0

# 查看测试结果
pio test -e uno
```

## 📊 验证测试流程

### 1. 硬件连接
```
MAX10 → Arduino UNO
3.3V --- 3.3V
GND  --- GND
manch_out --- D2 (外部中断0)
```

### 2. 软件部署
```bash
# 编译上传
pio run --target upload

# 监控输出
pio device monitor --baud 115200
```

### 3. 运行测试
1. 给MAX10和Arduino上电
2. 按下MAX10的start_btn按钮
3. 观察串口输出

### 4. 预期结果
```
Manchester Decoder Demo - Starting up...
PlatformIO Version - Arduino UNO

Ready to receive Manchester data...
Press the start button on MAX10 to begin transmission

Pattern 0 OK: 0x55
Pattern 1 OK: 0xAA
Pattern 2 OK: 0xFF
Pattern 3 OK: 0x00
Pattern 4 OK: 0x5A
Pattern 5 OK: 0xA5
Pattern 6 OK: 0x96
Pattern 7 OK: 0x69

=== Manchester Decoder Test Results ===
Patterns received: 8/8
Success rate: 100%
🎉 All patterns decoded successfully!
```

## 🐛 故障排除

### 编译错误
```bash
# 清理构建缓存
pio run --target clean

# 重新编译
pio run

# 检查依赖
pio lib install
```

### 上传失败
```bash
# 检查设备连接
pio device list

# 指定正确的端口
pio run --target upload --upload-port /dev/ttyUSB0

# 检查驱动
# Linux: sudo usermod -a -G dialout $USER
# macOS: 检查USB驱动
# Windows: 安装Arduino驱动
```

### 串口监控问题
```bash
# 检查波特率
pio device monitor --baud 115200

# 指定设备
pio device monitor --port /dev/ttyUSB0 --baud 115200

# 检查权限 (Linux)
sudo chmod 666 /dev/ttyUSB0
```

### 解码失败
1. **检查硬件连接**: 确认GND连接正确
2. **检查电平**: 使用3.3V而不是5V
3. **缩短连线**: 杜邦线长度<10cm
4. **启用调试模式**: `pio run -e uno_debug --target upload`
5. **查看详细日志**: 观察时序分析输出

## 🔍 调试功能

### 启用调试模式
```bash
# 使用调试环境编译
pio run -e uno_debug --target upload

# 监控时会显示:
# - 详细的边沿检测信息
# - 时序分析数据
# - 状态机转换过程
# - 错误诊断信息
```

### 调试输出示例
```
ManchesterDecoder initialized
Input pin: 2
Bit time: 4us
Edge: HIGH @ 2005us
Transmission started
Bit decoded: 1 (pos: 0)
Bit decoded: 0 (pos: 1)
...
Pattern 0 OK: 0x55
All patterns received - test completed
```

## 🧪 单元测试

### 运行所有测试
```bash
pio test -e uno
```

### 特定测试
```bash
pio test -e uno --filter test_initialization
pio test -e uno --filter test_timing_configuration
```

### 测试覆盖
- 初始化测试
- 时序配置测试
- 模式设置测试
- 成功率计算测试
- 重置功能测试
- 内存管理测试

## 📈 性能优化

### 不同配置的性能对比

| 环境 | Flash使用 | RAM使用 | 特点 |
|------|-----------|---------|------|
| `uno` | ~4KB | ~400B | 标准配置，平衡性能 |
| `uno_debug` | ~6KB | ~600B | 详细调试，开发调试 |
| `uno_test` | ~5KB | ~500B | 包含测试框架 |

### 优化建议
1. **生产环境**: 使用`uno`环境
2. **开发调试**: 使用`uno_debug`环境
3. **性能测试**: 使用`pio remote test`进行远程测试

## 🔄 与Arduino IDE版本的对比

| 特性 | Arduino IDE | PlatformIO |
|------|-------------|------------|
| 依赖管理 | 手动 | 自动 |
| 多环境支持 | ❌ | ✅ |
| 单元测试 | ❌ | ✅ |
| 调试功能 | 有限 | 完整 |
| 持续集成 | ❌ | ✅ |
| 库管理 | 基础 | 专业 |

PlatformIO版本提供了更专业的开发体验，特别适合团队协作和持续集成场景。

## 🚀 扩展功能

### 添加新的测试模式
```cpp
// 在main.cpp中修改
const uint8_t CUSTOM_PATTERNS[] = {
  0x12, 0x34, 0x56, 0x78  // 你的自定义模式
};

void setup() {
  decoder.setExpectedPatterns(CUSTOM_PATTERNS, sizeof(CUSTOM_PATTERNS));
}
```

### 自定义时序参数
```cpp
void setup() {
  // 设置更快的比特时间
  decoder.setTiming(2, 0, 500);  // 2us bit time, 0 tolerance, 500ms timeout
}
```

### 集成到CI/CD
```yaml
# .github/workflows/platformio.yml
name: PlatformIO CI
on: [push, pull_request]
jobs:
  build:
    runs-on: ubuntu-latest
    steps:
    - uses: actions/checkout@v2
    - name: PlatformIO
      run: |
        pip install platformio
        pio run
        pio test
```

这个PlatformIO版本提供了更专业、更完整的开发体验，特别适合需要持续集成和团队协作的项目。