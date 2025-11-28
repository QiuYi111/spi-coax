# Manchester编解码Demo系统

基于SPI-Coax项目的Manchester编码器功能验证demo系统

## 🎯 项目目标

创建一个跨平台的测试系统，验证SPI-Coax项目中Manchester编码器的功能正确性：

- **发射端**: MAX10 FPGA实现Manchester编码器，发送8种固定测试模式
- **接收端**: Arduino UNO实现Manchester解码器，验证数据完整性
- **验证方法**: 固定数据对比，100%成功率验证

## 📁 文件结构

```
demo/
├── max10_manchester_encoder_demo.v          # MAX10 Manchester编码器
├── arduino_manchester_decoder_demo.ino      # Arduino解码器 (Arduino IDE版本)
├── platformio/                              # PlatformIO版本 (推荐)
│   └── arduino_manchester_decoder_demo/     # 完整PlatformIO项目
├── DEMO_SETUP_AND_TEST.md                   # 详细设置指南
├── test_demo_quickstart.py                  # Python测试脚本
└── README.md                                # 本文件
```

## 🚀 快速开始

### 1. 硬件准备
- MAX10 FPGA开发板 + Arduino UNO
- 杜邦线若干
- USB数据线2条

### 2. 软件部署

#### 方式1: PlatformIO (推荐)
```bash
cd platformio/arduino_manchester_decoder_demo
pio run --target upload && pio device monitor --baud 115200
```

#### 方式2: Arduino IDE (传统方式)
```bash
# MAX10: 使用Quartus编译 max10_manchester_encoder_demo.v
# Arduino: 用Arduino IDE打开 arduino_manchester_decoder_demo.ino
```

#### 方式3: Python测试脚本
```bash
python3 test_demo_quickstart.py --help
```

### 3. 硬件连接
```
MAX10 → Arduino
3.3V --- 3.3V
GND  --- GND
manch_out --- D2
```

### 4. 运行测试
1. 给MAX10和Arduino上电
2. 打开Arduino串口监视器 (115200 baud)
3. 按下MAX10的start_btn按钮
4. 观察测试结果

## 📊 预期结果

理想情况下应该看到：
```
Pattern 0 OK: 0x55
Pattern 1 OK: 0xAA
Pattern 2 OK: 0xFF
Pattern 3 OK: 0x00
Pattern 4 OK: 0x5A
Pattern 5 OK: 0xA5
Pattern 6 OK: 0x96
Pattern 7 OK: 0x69

Success rate: 100%
🎉 All patterns decoded successfully!
```

## 🔧 关键特性

### Manchester编码 (MAX10端)
- **时钟频率**: 50MHz → 1MHz (分频后)
- **编码方式**: bit=0 → 0→1, bit=1 → 1→0 (与原项目完全一致)
- **数据格式**: 8种固定测试模式，逐个发送
- **接口**: 简化的按钮控制，LED状态指示

### Manchester解码 (Arduino端)
- **解码方法**: 边沿检测 + 时序分析
- **中断驱动**: 外部中断0 (D2引脚)
- **错误检测**: 时序验证 + 数据对比
- **状态指示**: LED + 串口输出

### 测试验证
- **测试模式**: 8种精心选择的固定模式
- **验证方法**: 逐字节对比
- **成功率**: 理想条件下100%
- **调试工具**: 详细串口输出 + Python测试脚本

## ⚡ 技术亮点

### 1. 完全兼容原项目
- Manchester编码逻辑与`manchester_encoder_100m.v`完全一致
- 保持相同的时序和编码定义
- 确保demo结果能反映真实项目性能

### 2. Arduino友好设计
- 降低数据率适应Arduino处理能力
- 优化中断响应时间
- 提供丰富的调试信息

### 3. 实用主义测试方法
- 固定数据模式，问题定位精确
- 多种指示方式 (LED + 串口)
- 渐进式测试流程

## 🐛 常见问题

### 无数据接收
- 检查GND连接
- 确认MAX10正常工作
- 验证按钮连接

### 解码错误
- 缩短杜邦线长度 (<10cm)
- 检查电平匹配 (3.3V)
- 排除噪声干扰

### 时序问题
- 验证时钟分频设置
- 检查Arduino中断延迟
- 调整时序容差参数

## 📈 性能基准

| 指标 | 目标值 | 说明 |
|------|--------|------|
| 数据率 | 250kbps | 有效数据速率 |
| 成功率 | >95% | 理想条件100% |
| 传输时间 | ~256μs | 8字节完整传输 |
| 延迟 | <10μs | 编码到解码 |

## 🔄 工作流程

```mermaid
graph TB
    A[MAX10上电] --> B[等待start_btn]
    B --> C[发送测试模式0]
    C --> D[发送测试模式1]
    D --> E[...]
    E --> F[发送测试模式7]
    F --> G[传输完成]

    H[Arduino上电] --> I[等待数据]
    I --> J[检测边沿]
    J --> K[解码字节]
    K --> L[验证数据]
    L --> M{还有数据?}
    M -->|是| J
    M -->|否| N[显示结果]

    C -.-> J
    D -.-> J
    F -.-> J
```

## 🎯 验证结论

通过这个demo系统，你可以：

1. **验证编码器逻辑** - 确认Manchester编码实现正确
2. **测试信号完整性** - 评估基础硬件连接质量
3. **建立测试基线** - 为后续复杂测试提供参考
4. **快速问题诊断** - 通过固定模式快速定位问题

**只要这个demo能跑通，就说明Manchester编码器本身没有问题，后续的RHS2116协议问题就在其他地方。**

---

这就是Linus风格的解决方案：**用最简单的方式验证核心功能，避免在复杂协议中迷失方向**。先证明最基础的部分能工作，再逐步增加复杂性。