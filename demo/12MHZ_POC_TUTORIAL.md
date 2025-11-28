# SPI-Coax Manchester编解码 PoC 教程 (12MHz MAX10)

## 🎯 概述

本教程指导你在12MHz MAX10 FPGA和Arduino UNO上搭建Manchester编解码概念验证系统，验证SPI-Coax项目的核心通信协议可行性。

### 📋 项目目标
- ✅ 验证Manchester编码算法正确性
- ✅ 测试FPGA-Arduino通信链路
- ✅ 建立完整的调试和验证方法论
- ✅ 为后续高速系统开发奠定基础

### 🏗️ 系统架构
```
MAX10 (12MHz) → Manchester编码 → Arduino解码 → 验证报告
     ↓                                ↓
  测试模式生成                      串口输出
```

---

## 🛠️ 硬件准备

### 必需硬件清单

| 器件 | 规格要求 | 用途 |
|------|---------|------|
| **MAX10 FPGA开发板** | 12MHz主时钟，至少3个GPIO | Manchester编码器 |
| **Arduino UNO** | R3版本，ATmega328P | Manchester解码器 |
| **杜邦线** | 公对母，10-15cm | 信号连接 |
| **USB数据线** | 2条 | 编程和供电 |
| **LED** | 3个（红、绿、黄） | 状态指示（可选） |
| **电阻** | 220Ω × 3 | LED限流电阻（可选） |

### 开发环境要求

**MAX10开发环境：**
- Intel Quartus Prime Lite Edition
- USB-Blaster或兼容的JTAG编程器

**Arduino开发环境：**
- Arduino IDE 1.8.19+ 或 Arduino IDE 2.0+
- Python 3.6+ （用于自动化测试）

---

## 🔌 硬件连接

### 基础连接图
```
MAX10开发板                    Arduino UNO
+-----------+                +-------------+
|           |                |             |
| 3.3V -----+----------------+ 3.3V        |
|           |                |             |
| GND ------+----------------+ GND         |
|           |                |             |
| manch_out +----------------+ D2          |
| (GPIO)    |                | (INT0)      |
|           |                |             |
+-----------+                +-------------+
```

### 详细连接表

| MAX10引脚 | Arduino引脚 | 信号类型 | 说明 |
|-----------|------------|----------|------|
| 3.3V | 3.3V | 电源 | 电平匹配，避免5V损坏MAX10 |
| GND | GND | 地线 | 必须连接，否则信号无效 |
| **manch_out** | **D2** | 数据 | 外部中断0引脚，用于精确时序 |
| rst_n | 任意按钮 | 复位 | MAX10复位按钮（低电平有效） |
| start_btn | 任意按钮 | 启动 | MAX10测试启动按钮（高电平触发） |
| led_tx | Arduino D13 | 状态 | 传输活动指示（可选） |

### MAX10引脚分配示例

根据具体MAX10开发板调整，以下是常见的引脚分配：

```verilog
// 在Quartus Assignment Editor中设置：
// clk_12m → PIN_XX (板载12MHz晶振或外部时钟)
// rst_n → PIN_XX (复位按钮)
// start_btn → PIN_XX (启动按钮)
// manch_out → PIN_XX (GPIO引脚)
// led_tx → PIN_XX (板载LED)
// led_pattern[0] → PIN_XX (模式LED0)
// led_pattern[1] → PIN_XX (模式LED1)
// led_pattern[2] → PIN_XX (模式LED2)
```

---

## 💻 软件部署

### 第一步：MAX10 FPGA编程

#### 1.1 创建Quartus项目

```bash
# 1. 启动Quartus Prime Lite Edition
# 2. File → New Project Wizard
# 3. 设置项目名称：manchester_poc_12mhz
# 4. 选择MAX10器件型号
# 5. 添加源文件：max10_manchester_encoder_demo.v
# 6. 完成向导
```

#### 1.2 设置引脚分配

1. **打开Pin Planner**: `Assignments → Pin Planner`
2. **分配引脚**: 根据你的开发板布局分配引脚
3. **保存分配**: `Ctrl+S`

#### 1.3 编译项目

```bash
# 方法1：使用Quartus GUI
# Processing → Start Compilation

# 方法2：使用命令行
quartus_map manchester_poc_12mhz
quartus_fit manchester_poc_12mhz
quartus_asm manchester_poc_12mhz
quartus_sta manchester_poc_12mhz
```

#### 1.4 烧录到MAX10

```bash
# 连接USB-Blaster
# Tools → Programmer
# 选择 .sof 文件
# 点击 Start 开始烧录
```

### 第二步：Arduino编程

#### 2.1 Arduino IDE设置

1. **安装Arduino IDE**:
   ```bash
   # 下载并安装Arduino IDE
   # https://www.arduino.cc/en/software
   ```

2. **打开项目文件**:
   ```
   File → Open → arduino_manchester_decoder_d