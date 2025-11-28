# Manchester编解码Demo系统设置指南

## 🎯 系统概述

本demo系统用于验证Manchester编码器的功能正确性：
- **发射端**: MAX10 FPGA发送固定的8种测试模式
- **接收端**: Arduino UNO解码并验证数据完整性
- **连接方式**: 杜邦线（短距离，功能验证）

## 🛠️ 硬件准备

### MAX10开发板要求
- MAX10 FPGA开发板（如DE10-Lite或其他MAX10板）
- 50MHz主时钟（板载晶振）
- 2个按钮：复位和启动测试
- 3个LED：TX状态指示和模式ID显示

### Arduino UNO要求
- Arduino UNO R3
- USB数据线
- 杜邦线若干

### 硬件连接图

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

MAX10内部连接:
- clk_50m: 板载50MHz晶振
- rst_n: 复位按钮（低电平有效）
- start_btn: 启动测试按钮（高电平触发）
- led_tx: 板载LED（当D13为高时亮起）
- led_pattern[2:0]: 3个LED显示当前测试模式ID
```

### 详细连接说明

| MAX10引脚 | Arduino引脚 | 信号说明 | 注意事项 |
|----------|-------------|----------|----------|
| 3.3V | 3.3V | 电源供电 | 确保电平匹配 |
| GND | GND | 地线 | 必须连接 |
| manch_out | D2 | Manchester数据 | 使用外部中断引脚 |
| - | D13 | TX状态LED | Arduino内置LED |
| - | D12 | 错误指示LED | 红色LED推荐 |
| - | D11 | 成功指示LED | 绿色LED推荐 |

## 📋 软件部署

### 1. MAX10 FPGA部署

#### Quartus项目设置
```bash
# 创建新项目
quartus_sh --flow compile max10_manchester_encoder_demo.v

# 或使用Quartus GUI:
# 1. File → New Project Wizard
# 2. 选择max10_manchester_encoder_demo.v作为顶层文件
# 3. 选择MAX10器件型号
# 4. 分配引脚（见下表）
# 5. 编译并生成.bit文件
```

#### 引脚分配（示例，根据具体开发板调整）
```verilog
// 在Quartus Assignment Editor中设置：
// clk_50m → PIN_50 (板载50MHz晶振)
// rst_n → PIN_41 (复位按钮)
// start_btn → PIN_42 (启动按钮)
// manch_out → PIN_100 (GPIO引脚)
// led_tx → PIN_100 (板载LED)
// led_pattern[0] → PIN_101
// led_pattern[1] → PIN_102
// led_pattern[2] → PIN_103
```

#### 编译和烧录
```bash
# 编译
quartus_map max10_manchester_encoder_demo
quartus_fit max10_manchester_encoder_demo
quartus_asm max10_manchester_encoder_demo

# 烧录到MAX10
quartus_pgm -c USB-Blaster -m JTAG -o "p;demo_top.sof"
```

### 2. Arduino UNO部署

#### Arduino IDE设置
1. 打开Arduino IDE
2. File → Open → `arduino_manchester_decoder_demo.ino`
3. 设置Board: "Arduino UNO"
4. 设置Port: 选择正确的COM端口
5. 点击Upload上传代码

#### 串口监视器设置
- 波特率: 115200
- 行结束符: No line ending
- 自动滚动: 开启

## 🧪 测试流程

### 测试前检查
1. **电源检查**: 确保MAX10和Arduino都正确供电
2. **连接检查**: 验证所有连线正确无误，特别是GND连接
3. **电平检查**: 确认使用3.3V连接，避免5V损坏MAX10
4. **串口检查**: Arduino IDE的串口监视器已打开

### 测试步骤

#### 第一步：系统启动
```text
MAX10: 上电 → LED状态未知
Arduino: 串口显示 "Manchester Decoder Demo - Starting up..."
Arduino: 串口显示 "Ready to receive Manchester data..."
```

#### 第二步：启动传输
```text
1. 按下MAX10上的start_btn按钮
2. 观察MAX10的led_tx LED开始闪烁
3. 观察Arduino的D13 LED同步闪烁
4. 串口监视器显示解码进度
```

#### 第三步：观察解码过程
```text
Arduino串口输出示例:
Pattern 0 OK: 0x55
Pattern 1 OK: 0xAA
Pattern 2 OK: 0xFF
Pattern 3 OK: 0x00
Pattern 4 OK: 0x5A
Pattern 5 OK: 0xA5
Pattern 6 OK: 0x96
Pattern 7 OK: 0x69
```

#### 第四步：结果分析
```text
=== Manchester Decoder Test Results ===
Patterns received: 8/8
Pattern 0: Expected 0x55, Received 0x55 ✓
Pattern 1: Expected 0xAA, Received 0xAA ✓
...
Success rate: 100%
🎉 All patterns decoded successfully!
```

## 🔍 故障排除

### 常见问题及解决方案

#### 1. 无数据接收
**症状**: Arduino串口显示"Ready to receive..."但无其他输出
**可能原因**:
- GND未连接
- MAX10未正常工作
- 按钮引脚配置错误
**解决方法**:
```bash
# 检查GND连接
万用表测量MAX10 GND ↔ Arduino GND 电阻应该 < 1Ω

# 检查MAX10工作状态
观察MAX10电源LED是否亮起
按下start_btn后观察led_pattern是否有变化
```

#### 2. 解码错误率高
**症状**: Success rate < 100%，大量Pattern error
**可能原因**:
- 杜邦线太长导致信号衰减
- 时钟频率不匹配
- 噪声干扰
**解决方法**:
```bash
# 缩短连线长度
杜邦线长度 < 10cm

# 检查时钟设置
在MAX10代码中确认50MHz输入正确
用示波器检查clk_1m输出频率约为1.56MHz

# 添加信号调理
在manch_out和Arduino D2之间加入100Ω串联电阻
```

#### 3. 时序错误
**症状**: Serial输出"Transmission timeout"或"Timing error"
**可能原因**:
- Arduino中断响应延迟
- MAX10时钟分频不正确
**解决方法**:
```bash
# 优化Arduino中断
在Arduino IDE中禁用其他中断源
降低波特率到9600进行调试

# 验证MAX10时钟
修改BIT_TIME_US常量进行校准
```

#### 4. 电平不匹配
**症状**: 不规则解码错误，间歇性失败
**可能原因**:
- MAX10输出3.3V，Arduino期望5V
**解决方法**:
```bash
# 使用Arduino 3.3V供电
将Arduino连接到外部3.3V电源，不使用USB供电

# 添加电平转换器
使用TXB0108等双向电平转换芯片
```

### 调试工具

#### 示波器检查点
```text
检查点1: MAX10 clk_50m
- 频率: 50MHz
- 幅度: 3.3V
- 波形: 方波

检查点2: MAX10 clk_1m (内部信号)
- 频率: ~1.56MHz (50MHz/32)
- 占空比: ~50%

检查点3: MAX10 manch_out
- 波形: Manchester编码
- 幅度: 3.3V
- 数据率: ~500kbps

检查点4: Arduino D2
- 波形: 应与MAX10 manch_out相同
- 幅度: 3.3V
```

#### 逻辑分析仪检查
```bash
# 使用Saleae或类似逻辑分析仪
通道0: clk_1m (如可访问)
通道1: manch_out
采样率: 至少4MHz
触发: manch_out边沿
```

## 📊 性能基准

### 预期性能指标
- **数据率**: 250kbps (实际数据) → 500kbps (Manchester线率)
- **成功率**: >95% (理想条件下应达到100%)
- **传输时间**: ~256μs (8字节 × 8位 × 4μs/位)
- **延迟**: <10μs (从MAX10输出到Arduino解码)

### 不同条件下的性能对比
| 条件 | 预期成功率 | 说明 |
|------|------------|------|
| 理想条件 (5cm杜邦线) | 100% | 实验室环境 |
| 一般条件 (10cm杜邦线) | >95% | 正常工作环境 |
| 恶劣条件 (20cm杜邦线) | >80% | 有噪声干扰 |
| 极限条件 (30cm+杜邦线) | <50% | 信号严重衰减 |

## 🎯 验证清单

### 基础功能验证
- [ ] MAX10编译无错误
- [ ] Arduino编译无错误
- [ ] 硬件连接正确
- [ ] 系统能正常启动
- [ ] 按钮能触发传输

### 数据完整性验证
- [ ] 8种测试模式全部发送
- [ ] 解码成功率 >95%
- [ ] LED指示正确工作
- [ ] 串口输出正确显示结果

### 稳定性验证
- [ ] 连续测试10次成功率 >90%
- [ ] 不同时间段测试结果一致
- [ ] 电源重启后功能正常

### 性能验证
- [ ] 传输时间符合预期
- [ ] 延迟在可接受范围内
- [ ] CPU占用率合理

## 🚀 下一步扩展

### 1. 性能优化
- 提高数据率到1Mbps
- 优化中断响应时间
- 实现硬件CRC校验

### 2. 功能扩展
- 支持自定义测试模式
- 添加双向通信功能
- 实现实时误码率统计

### 3. 硬件改进
- 使用真正的同轴电缆
- 添加差分信号传输
- 集成专业的收发器芯片

这个demo系统为验证Manchester编码器提供了简单而有效的测试平台，通过固定模式的对比验证，能够快速发现编码器逻辑中的任何问题。