// SPDX-License-Identifier: GPL-3.0-only
import SwiftUI

private let brandCream = Color(red: 242/255, green: 238/255, blue: 227/255)
private let brandDark  = Color(red: 38/255, green: 40/255, blue: 38/255)
private let brandGreen = Color(red: 48/255, green: 190/255, blue: 86/255)

struct BrandMark: View {
    var size: CGFloat = 44
    var body: some View {
        RoundedRectangle(cornerRadius: size * 0.22, style: .continuous)
            .fill(brandCream)
            .overlay(
                Image(systemName: "waveform.path.ecg")
                    .font(.system(size: size * 0.5, weight: .bold))
                    .foregroundStyle(brandGreen)
            )
            .frame(width: size, height: size)
    }
}

struct AboutView: View {
    private var version: String {
        (Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String) ?? "0.1.0"
    }
    private var build: String {
        (Bundle.main.infoDictionary?["CFBundleVersion"] as? String) ?? "1"
    }

    var body: some View {
        List {
            Section {
                HStack(spacing: 12) {
                    BrandMark(size: 44)
                    VStack(alignment: .leading, spacing: 3) {
                        Text("BattLab").font(.headline)
                        Text("电池底层遥测体检").font(.caption).foregroundStyle(.secondary)
                    }
                }
                .padding(.vertical, 6)

                Link(destination: URL(string: "https://github.com/huami1314")!) {
                    Label("GitHub", systemImage: "chevron.left.forwardslash.chevron.right")
                }
            }

            Section {
                LabeledContent("数据来源", value: "系统分析日志")
                LabeledContent("访问方式", value: "纯只读")
                LabeledContent("支持系统", value: "iOS 16 – 27.3")
            } footer: {
                Text("BattLab 只读取「设置 → 隐私与安全性 → 分析与改进」每天生成的本地分析日志，不写入任何系统文件，无变砖风险。")
            }

            Section {
                NavigationLink {
                    MetricsGuideView()
                } label: {
                    Label("字段与口径说明", systemImage: "list.bullet.rectangle")
                }
            } header: {
                Text("数据说明")
            }

            Section {
                Link(destination: URL(string: "https://github.com/lostfnm/hotd0g")!) {
                    HStack(spacing: 12) {
                        Image(systemName: "externaldrive.badge.checkmark")
                            .font(.title3).foregroundStyle(brandGreen)
                        VStack(alignment: .leading, spacing: 4) {
                            Text("hotd0g").font(.headline).foregroundStyle(.primary)
                            Text("Simon Münch · lostfnm").font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer()
                        Image(systemName: "arrow.up.right").font(.caption).foregroundStyle(.tertiary)
                    }
                    .padding(.vertical, 6)
                }
            } header: {
                Text("特别鸣谢")
            }

            Section { } footer: {
                aboutFooter.padding(.top, 8)
            }
        }
        .navigationTitle("关于")
        .navigationBarTitleDisplayMode(.inline)
    }

    private var aboutFooter: some View {
        let year = Calendar.current.component(.year, from: .now)
        return VStack(spacing: 8) {
            Text("Version: \(version) (\(build))")
                .foregroundStyle(.secondary)
            Text("Developed by huamidev")
                .foregroundStyle(.secondary.opacity(0.7))
            Text("© \(String(year)) huamidev. All rights reserved.")
                .foregroundStyle(.secondary.opacity(0.5))
        }
        .font(.caption)
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
    }
}

struct MetricsGuideView: View {
    var body: some View {
        List {
            Section("健康度口径") {
                guideRow("真实容量保持",
                         "当前满充 NCC ÷ 历史峰值 FCC，永远 ≤100%，反映真实衰减。")
                guideRow("Apple 官方健康度",
                         "日志里的 MaximumCapacityPercent，等于 NCC ÷ 设计容量；设置内封顶 100%，超容电芯可能显示 101%。")
            }
            Section("要当心的字段") {
                guideRow("温度区间",
                         "MaximumTemperature / MinimumTemperature 是电量计记录的一生极值，不随当天变化，不能当实时温度曲线。")
                guideRow("制造批次代码",
                         "WeekMfd 的编码在不同机型上不统一，这里只展示原始值，不换算成具体日期以免误导。")
            }
            Section("验机相关") {
                guideRow("电芯来源",
                         "BatterySerialChanged = 0 表示电芯序列号未变过，即原装未更换。")
                guideRow("意外关机",
                         "LifetimeUPOCount 为一生因电压骤降导致的意外关机次数，0 为佳。")
                guideRow("安全事件",
                         "SafetyEvent0–18 共 19 项过压 / 过温等保护触发计数，全 0 为正常。")
                guideRow("电芯内阻",
                         "WeightedRa 为加权内阻（mΩ），越低越健康；RaTable 为各电量档内阻分布。")
            }
        }
        .navigationTitle("字段与口径")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func guideRow(_ title: String, _ body: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.subheadline.weight(.medium))
            Text(body).font(.caption).foregroundStyle(.secondary)
        }
        .padding(.vertical, 2)
    }
}
