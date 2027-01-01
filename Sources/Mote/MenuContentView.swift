import AppKit
import MoteCore
import SwiftUI

struct MenuContentView: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Image(systemName: "memorychip.fill")
                    .font(.title2)
                    .foregroundStyle(.tint)
                VStack(alignment: .leading, spacing: 1) {
                    Text("Mote").font(.headline)
                    Text("本地运行 · 无网络 · 无遥测")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Circle()
                    .fill(model.isKeyboardLocked ? Color.orange : Color.green)
                    .frame(width: 7, height: 7)
            }

            if let notice = model.notice {
                VStack(alignment: .leading, spacing: 8) {
                    Text(notice)
                        .font(.caption)
                        .fixedSize(horizontal: false, vertical: true)
                    HStack {
                        Button("打开权限设置") { model.openAccessibilitySettings() }
                        Button("重新检查") { model.refreshPermissions() }
                    }
                    .controlSize(.small)
                }
                .padding(10)
                .background(Color.orange.opacity(0.12), in: RoundedRectangle(cornerRadius: 10))
            }

            HStack(spacing: 10) {
                MetricCard(
                    title: "内存已用",
                    value: model.memory.map { ByteFormatting.string($0.usedBytes) } ?? "—",
                    detail: model.memory.map { "\(Int($0.usedPercentage.rounded()))% · 共 \(ByteFormatting.string($0.totalBytes))" } ?? "正在读取",
                    icon: "memorychip"
                )
                MetricCard(
                    title: "最高温度",
                    value: model.temperature.hottest.map { String(format: "%.1f°C", $0.celsius) } ?? "—",
                    detail: model.temperature.hottest?.name ?? model.temperature.message ?? "暂不可用",
                    icon: "thermometer.medium"
                )
            }

            if let footprint = model.processFootprintBytes {
                Text("Mote 自身物理内存 \(ByteFormatting.string(footprint))")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .trailing)
            }

            Divider()

            VStack(alignment: .leading, spacing: 8) {
                Toggle("外接鼠标自然滚动", isOn: $model.scrollEnabled)
                    .font(.body.weight(.medium))
                Text(model.scrollEnabled
                     ? (model.scrollReverser.isRunning ? "仅反转传统滚轮，触控板保持不变" : "等待辅助功能授权")
                     : "已停用")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Divider()

            if model.isKeyboardLocked {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("键盘已锁定").font(.body.weight(.semibold))
                        Text("\(model.remainingSeconds) 秒后自动解锁 · Esc 立即结束")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Button("解锁") { model.stopKeyboardCleaning() }
                        .buttonStyle(.borderedProminent)
                }
            } else {
                HStack(spacing: 10) {
                    Button {
                        model.toggleKeyboardCleaning()
                    } label: {
                        Label("键盘清洁", systemImage: "keyboard")
                            .frame(maxWidth: .infinity)
                    }
                    Button {
                        model.toggleBlackScreen()
                    } label: {
                        Label("黑屏清洁", systemImage: "display")
                            .frame(maxWidth: .infinity)
                    }
                }
                .controlSize(.large)
            }

            if model.isKeyboardLocked {
                Button(model.isBlackScreenVisible ? "退出黑屏" : "同时开启黑屏") {
                    model.toggleBlackScreen()
                }
                .frame(maxWidth: .infinity)
            }

            Divider()

            HStack {
                Button {
                    model.showSettings()
                } label: {
                    Label("设置", systemImage: "gearshape")
                }
                Spacer()
                Button("退出") { NSApp.terminate(nil) }
                    .foregroundStyle(.secondary)
            }
            .controlSize(.small)
        }
        .padding(16)
        .frame(width: 350)
        .onAppear { model.refreshProcessFootprint() }
    }
}

private struct MetricCard: View {
    let title: String
    let value: String
    let detail: String
    let icon: String

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Label(title, systemImage: icon)
                .font(.caption)
                .foregroundStyle(.secondary)
            Text(value)
                .font(.system(.title3, design: .rounded).weight(.semibold))
                .monospacedDigit()
                .minimumScaleFactor(0.8)
            Text(detail)
                .font(.caption2)
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .truncationMode(.tail)
        }
        .padding(11)
        .frame(maxWidth: .infinity, minHeight: 94, alignment: .topLeading)
        .background(Color.primary.opacity(0.055), in: RoundedRectangle(cornerRadius: 12))
    }
}

struct BlackScreenView: View {
    let onExit: () -> Void
    @State private var controlsVisible = true

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            VStack {
                Spacer()
                if controlsVisible {
                    VStack(spacing: 12) {
                        Text("屏幕清洁中")
                            .font(.headline)
                            .foregroundStyle(.white.opacity(0.8))
                        Button("结束黑屏", action: onExit)
                            .buttonStyle(.plain)
                            .padding(.horizontal, 20)
                            .padding(.vertical, 9)
                            .background(.white.opacity(0.16), in: Capsule())
                            .foregroundStyle(.white)
                        Text("纯黑遮罩 + 临时最低亮度 · Esc 退出 · 点击黑色区域隐藏提示")
                            .font(.caption)
                            .foregroundStyle(.white.opacity(0.45))
                    }
                    .padding(.bottom, 50)
                    .transition(.opacity)
                }
            }
        }
        .contentShape(Rectangle())
        .onTapGesture {
            withAnimation(.easeOut(duration: 0.2)) { controlsVisible.toggle() }
        }
        .task {
            do { try await Task.sleep(nanoseconds: 4_000_000_000) } catch { return }
            withAnimation(.easeOut(duration: 0.4)) { controlsVisible = false }
        }
        .environment(\.colorScheme, .dark)
    }
}
