# Manchester Decoder Demo - PlatformIO版本

基于PlatformIO框架的Arduino UNO Manchester解码器

## 📁 项目结构

```
platformio/arduino_manchester_decoder_demo/
├── src/
│   └── main.cpp                    # 主程序
├── include/
│   └── manchester_decoder.h        # Manchester解码器类定义
├── lib/
│   └── ManchesterDecoder/          # 自定义库
│       ├── library.json
│       ├── ManchesterDecoder.h
│       └── ManchesterDecoder.cpp
├── test/
│   └── unit_tests.cpp              # 单元测试
├── platformio.ini                  # PlatformIO配置文件
└── README.md                       # 本文件
```

## 🚀 快速开始

### 1. 环境要求
- PlatformIO CLI或VSCode PlatformIO插件
- Arduino UNO开发板
- Python 3.6+ (用于串口监控脚本)

### 2. 编译和上传
```bash
# 进入项目目录
cd platformio/arduino_manchester_decoder_demo

# 编译
pio run

# 上传到Arduino UNO
pio run --target upload

# 监控串口输出
pio device monitor --baud 115200
```

### 3. 一步完成
```bash
# 编译+上传+监控
pio run --target upload && pio device monitor --baud 115200
```

## ⚙️ 配置说明

`platformio.ini`配置了：
- Arduino UNO开发板
- 16MHz时钟频率
- USB上传协议
- 详细的编译警告
- 单元测试框架

## 🔧 开发工作流

### 代码修改后
```bash
# 重新编译和上传
pio run --target upload

# 监控输出
pio device monitor
```

### 调试模式
```bash
# 启用详细日志输出
pio run --target upload --environment uno_debug
```

### 运行单元测试
```bash
# 上传并运行测试
pio test -e uno

# 查看测试结果
pio test -e uno --upload-port /dev/ttyUSB0
```

## 📊 验证测试

1. 按照硬件连接方案连接MAX10和Arduino UNO
2. 上传代码后打开串口监控器
3. 按下MAX10的start_btn按钮
4. 观察串口输出中的解码结果

预期输出：
```
Manchester Decoder Demo - Starting up...
Ready to receive Manchester data...
Press the start button on MAX10 to begin transmission

Pattern 0 OK: 0x55
Pattern 1 OK: 0xAA
...
Success rate: 100%
🎉 All patterns decoded successfully!
```