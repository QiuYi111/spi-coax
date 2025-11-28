#!/usr/bin/env python3
"""
Manchester Demo Quick Test Script
用于快速验证demo系统的功能

使用方法:
python3 test_demo_quickstart.py --help
"""

import serial
import time
import sys
import argparse
from datetime import datetime

class ManchesterDemoTester:
    def __init__(self, port='/dev/ttyUSB0', baudrate=115200):
        self.port = port
        self.baudrate = baudrate
        self.serial_conn = None
        self.expected_patterns = [0x55, 0xAA, 0xFF, 0x00, 0x5A, 0xA5, 0x96, 0x69]
        self.test_results = []

    def connect_serial(self):
        """连接Arduino串口"""
        try:
            self.serial_conn = serial.Serial(
                port=self.port,
                baudrate=self.baudrate,
                timeout=2,
                write_timeout=2
            )
            print(f"✅ 成功连接到 {self.port}")
            return True
        except Exception as e:
            print(f"❌ 连接失败: {e}")
            return False

    def disconnect_serial(self):
        """断开串口连接"""
        if self.serial_conn and self.serial_conn.is_open:
            self.serial_conn.close()
            print("🔌 串口连接已断开")

    def wait_for_ready(self, timeout=10):
        """等待Arduino准备就绪"""
        print("⏳ 等待Arduino准备就绪...")
        start_time = time.time()

        while time.time() - start_time < timeout:
            if self.serial_conn.in_waiting > 0:
                line = self.serial_conn.readline().decode('utf-8').strip()
                print(f"Arduino: {line}")

                if "Ready to receive" in line:
                    print("✅ Arduino已准备就绪")
                    return True
                elif "Starting up" in line:
                    continue

            time.sleep(0.1)

        print("❌ 等待超时")
        return False

    def start_transmission_guide(self):
        """提示用户开始传输"""
        print("\n" + "="*50)
        print("🚀 请按以下步骤开始测试:")
        print("1. 确保MAX10和Arduino都已上电")
        print("2. 确认连接线缆正确连接")
        print("3. 按下MAX10上的start_btn按钮")
        print("4. 观察LED指示灯状态")
        print("5. 等待测试结果...")
        print("="*50 + "\n")

    def monitor_test_results(self, timeout=30):
        """监控测试结果"""
        print("📊 监控测试结果...")
        start_time = time.time()
        patterns_received = []

        while time.time() - start_time < timeout:
            if self.serial_conn.in_waiting > 0:
                line = self.serial_conn.readline().decode('utf-8').strip()
                print(f"Arduino: {line}")

                # 解析模式接收情况
                if "Pattern" in line and "OK:" in line:
                    try:
                        # 提取模式值，例如 "Pattern 0 OK: 0x55"
                        parts = line.split()
                        pattern_id = int(parts[1])
                        pattern_value = int(parts[4], 16)
                        patterns_received.append((pattern_id, pattern_value))
                    except:
                        pass

                # 检查测试完成
                if "Test Results" in line or "Success rate" in line:
                    return self.parse_final_results()

                # 检查错误
                if "Pattern error" in line or "timeout" in line:
                    print("⚠️  检测到错误或超时")

            time.sleep(0.1)

        print("⏰ 监控超时")
        return None

    def parse_final_results(self):
        """解析最终测试结果"""
        time.sleep(1)  # 等待剩余输出

        results = {
            'patterns_received': 0,
            'total_patterns': 8,
            'success_rate': 0,
            'correct_patterns': 0,
            'detailed_results': []
        }

        # 读取所有剩余数据
        remaining_data = ""
        while self.serial_conn.in_waiting > 0:
            remaining_data += self.serial_conn.readline().decode('utf-8')

        lines = remaining_data.split('\n')

        for line in lines:
            line = line.strip()

            if "Patterns received:" in line:
                # 例如 "Patterns received: 8/8"
                try:
                    parts = line.split(':')[1].split('/')
                    results['patterns_received'] = int(parts[0])
                    results['total_patterns'] = int(parts[1])
                except:
                    pass

            elif "Success rate:" in line:
                # 例如 "Success rate: 100%"
                try:
                    rate_str = line.split(':')[1].strip()
                    results['success_rate'] = int(rate_str.replace('%', ''))
                except:
                    pass

            elif "Pattern" in line and ":" in line:
                # 例如 "Pattern 0: Expected 0x55, Received 0x55 ✓"
                try:
                    parts = line.split()
                    pattern_id = int(parts[1])
                    expected = int(parts[3], 16)
                    received = int(parts[5], 16)
                    correct = '✓' in line

                    results['detailed_results'].append({
                        'id': pattern_id,
                        'expected': expected,
                        'received': received,
                        'correct': correct
                    })

                    if correct:
                        results['correct_patterns'] += 1
                except:
                    pass

        return results

    def generate_report(self, results):
        """生成测试报告"""
        if not results:
            print("❌ 无法生成报告：无测试结果")
            return

        print("\n" + "="*60)
        print("📋 Manchester编解码Demo测试报告")
        print("="*60)
        print(f"测试时间: {datetime.now().strftime('%Y-%m-%d %H:%M:%S')}")
        print(f"端口: {self.port}")
        print()

        # 总体结果
        print("📊 总体结果:")
        print(f"  接收模式数: {results['patterns_received']}/{results['total_patterns']}")
        print(f"  成功率: {results['success_rate']}%")
        print(f"  正确模式: {results['correct_patterns']}")

        # 详细结果
        if results['detailed_results']:
            print("\n📝 详细结果:")
            for result in results['detailed_results']:
                status = "✅" if result['correct'] else "❌"
                print(f"  模式 {result['id']}: 期望 0x{result['expected']:02X}, "
                      f"接收 0x{result['received']:02X} {status}")

        # 结论
        print("\n🎯 测试结论:")
        if results['success_rate'] == 100 and results['patterns_received'] == 8:
            print("  🎉 完美！所有模式都成功解码")
            print("  ✅ Manchester编码器工作正常")
        elif results['success_rate'] >= 80:
            print("  ⚠️  大部分模式成功，但仍有改进空间")
            print("  🔧 建议检查连接质量和信号完整性")
        else:
            print("  ❌ 成功率过低，需要检查系统设置")
            print("  🔍 请查看硬件连接和时钟配置")

        print("="*60)

    def run_full_test(self):
        """运行完整测试"""
        print("🧪 开始Manchester编解码Demo测试")

        # 连接串口
        if not self.connect_serial():
            return False

        try:
            # 等待准备就绪
            if not self.wait_for_ready():
                return False

            # 指导用户开始传输
            self.start_transmission_guide()

            # 监控测试结果
            results = self.monitor_test_results()

            # 生成报告
            self.generate_report(results)

            return results is not None

        except KeyboardInterrupt:
            print("\n⏹️  测试被用户中断")
            return False
        except Exception as e:
            print(f"❌ 测试过程中发生错误: {e}")
            return False
        finally:
            self.disconnect_serial()

def main():
    parser = argparse.ArgumentParser(description='Manchester编解码Demo测试脚本')
    parser.add_argument('--port', '-p', default='/dev/ttyUSB0',
                       help='Arduino串口设备 (默认: /dev/ttyUSB0)')
    parser.add_argument('--baudrate', '-b', type=int, default=115200,
                       help='波特率 (默认: 115200)')
    parser.add_argument('--list', '-l', action='store_true',
                       help='列出可用串口')

    args = parser.parse_args()

    if args.list:
        import serial.tools.list_ports
        print("🔍 可用串口:")
        for port in serial.tools.list_ports.comports():
            print(f"  {port.device}: {port.description}")
        return

    # 创建测试器并运行
    tester = ManchesterDemoTester(port=args.port, baudrate=args.baudrate)
    success = tester.run_full_test()

    sys.exit(0 if success else 1)

if __name__ == "__main__":
    main()