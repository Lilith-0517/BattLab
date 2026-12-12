// SPDX-License-Identifier: GPL-3.0-only
import Charts
import SwiftUI
import UniformTypeIdentifiers

@MainActor
final class BatteryViewModel: ObservableObject {
    @Published var report: BatteryReport?
    @Published var errorMessage: String?
    @Published var logs: [String] = []
    @Published var loading = false

    func refreshFromSystem() async {
        guard !loading else { return }
        loading = true
        errorMessage = nil
        let outcome = await Task.detached(priority: .userInitiated) {
            PowerlogReader.loadFromSystem()
        }.value
        report = outcome.report
        errorMessage = outcome.error
        logs = outcome.logs
        loading = false
    }

    func importFile(_ url: URL) async {
        guard !loading else { return }
        loading = true
        errorMessage = nil
        let outcome = await Task.detached(priority: .userInitiated) {
            PowerlogReader.loadFromImportedFile(url)
        }.value
        report = outcome.report
        errorMessage = outcome.error
        logs = outcome.logs
        loading = false
    }
}

struct ContentView: View {
    @StateObject private var vm = BatteryViewModel()
    @State private var showImporter = false
    @State private var showAbout = false
    @State private var showRawTelemetry = false
    @State private var showDiagLogs = false
    @State private var copied = false
    @State private var copiedRaw = false

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVStack(spacing: 14) {
                    if vm.loading && vm.report == nil {
                        CardBox {
                            HStack(spacing: 12) {
                                ProgressView()
                                Text("正在解析底层电池遥测数据…")
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                                Spacer()
                            }
                        }
                    }

                    if let err = vm.errorMessage {
                        CardBox {
                            VStack(alignment: .leading, spacing: 10) {
                                Label("未能读取系统日志", systemImage: "exclamationmark.triangle.fill")
                                    .font(.headline)
                                    .foregroundStyle(.orange)
                                Text(err)
                                    .font(.footnote)
                                    .foregroundStyle(.secondary)
                                HStack {
                                    Button("重试读取") {
                                        Task { await vm.refreshFromSystem() }
                                    }
                                    .buttonStyle(.borderedProminent)
                                    Button("导入日志") {
                                        showImporter = true
                                    }
                                    .buttonStyle(.bordered)
                                }
                            }
                        }
                    }

                    if let r = vm.report {
                        coreMetricGrid(r)
                        capacityDetailCard(r)
                        trendCard(r)
                        resistanceCard(r)
                        lifetimeExtremesCard(r)
                        rawTelemetryCard(r)
                    }

                    diagnosticsCard()
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
            }
            .background(Color(uiColor: .systemGroupedBackground))
            .navigationTitle("BattLab")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button { showAbout = true } label: {
                        Image(systemName: "info.circle")
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        Task { await vm.refreshFromSystem() }
                    } label: {
                        if vm.loading { ProgressView() }
                        else { Image(systemName: "arrow.clockwise") }
                    }
                    .disabled(vm.loading)
                }
            }
            .refreshable {
                await vm.refreshFromSystem()
            }
            .sheet(isPresented: $showAbout) {
                NavigationStack { AboutView() }
            }
            .task {
                if vm.report == nil {
                    await vm.refreshFromSystem()
                }
            }
            .fileImporter(
                isPresented: $showImporter,
                allowedContentTypes: [.data, .item],
                allowsMultipleSelection: false
            ) { result in
                if case .success(let urls) = result, let url = urls.first {
                    Task { await vm.importFile(url) }
                }
            }
        }
    }

    // MARK: - 1. 核心数据网格

    private func coreMetricGrid(_ r: BatteryReport) -> some View {
        let retention = r.actualRetentionPercent
        let ra = r.weightedRa
        let cols = [GridItem(.flexible(), spacing: 10),
                    GridItem(.flexible(), spacing: 10),
                    GridItem(.flexible(), spacing: 10)]
        return CardBox {
            VStack(alignment: .leading, spacing: 12) {
                SectionHeader(icon: "waveform.path.ecg", color: .green, title: "核心体检")
                LazyVGrid(columns: cols, spacing: 10) {
                    metricTile(
                        value: retention.map { String(format: "%.1f", $0) } ?? "--",
                        unit: "%", label: "真实容量保持",
                        note: "相对峰值", accent: healthColor(retention))
                    metricTile(
                        value: r.cycleCount.map(String.init) ?? "--",
                        unit: "次", label: "循环次数",
                        note: "累计充放电", accent: .primary)
                    metricTile(
                        value: ra.map(String.init) ?? "--",
                        unit: "mΩ", label: "电芯内阻",
                        note: raVerdict(ra), accent: raColor(ra))
                    metricTile(
                        value: r.nominalCapacity.map(String.init) ?? "--",
                        unit: "mAh", label: "当前满充",
                        note: "实测 NCC", accent: .primary)
                    metricTile(
                        value: r.maxFCC.map(String.init) ?? "--",
                        unit: "mAh", label: "历史峰值",
                        note: "≈出厂满充", accent: .primary)
                    metricTile(
                        value: r.designCapacity.map(String.init) ?? "--",
                        unit: "mAh", label: "设计容量",
                        note: r.designInferred ? "反推" : "标称", accent: .secondary)
                }
            }
        }
    }

    private func metricTile(value: String, unit: String, label: String, note: String, accent: Color) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(alignment: .firstTextBaseline, spacing: 2) {
                Text(value)
                    .font(.system(.title2, design: .rounded).weight(.bold).monospacedDigit())
                    .foregroundStyle(accent)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                Text(unit)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            Text(label).font(.caption.weight(.medium))
            Text(note).font(.caption2).foregroundStyle(.secondary).lineLimit(1)
        }
        .frame(maxWidth: .infinity, minHeight: 72, alignment: .leading)
        .padding(10)
        .background(Color(uiColor: .secondarySystemGroupedBackground),
                    in: RoundedRectangle(cornerRadius: 11, style: .continuous))
    }

    // MARK: - 3. 容量明细

    private func capacityDetailCard(_ r: BatteryReport) -> some View {
        CardBox {
            VStack(alignment: .leading, spacing: 12) {
                SectionHeader(icon: "battery.100", color: .blue, title: "容量明细")
                VStack(spacing: 0) {
                    detailRow("Apple 官方健康度",
                              r.systemHealthPercent.map { String(format: "%.0f%%", $0) } ?? "--",
                              note: "设置内封顶 100%")
                    detailRow("当前满充容量 NCC",
                              r.nominalCapacity.map { "\($0) mAh" } ?? "--")
                    detailRow("原始最大容量",
                              r.rawMaxCapacity.map { "\($0) mAh" } ?? "--",
                              note: "AppleRawMaxCapacity")
                    detailRow("满充区间 FCC",
                              fccRange(r))
                    detailRow("化学满充 Qmax",
                              r.qmaxCell0.map { "\($0) mAh" } ?? "--",
                              note: qmaxRange(r))
                    detailRow("上次 Qmax 校准",
                              r.cycleCountLastQmax.map { "第 \($0) 次循环" } ?? "--",
                              last: true)
                }
            }
        }
    }

    private func detailRow(_ label: String, _ value: String, note: String? = nil, last: Bool = false) -> some View {
        VStack(spacing: 0) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 1) {
                    Text(label).font(.subheadline)
                    if let note { Text(note).font(.caption2).foregroundStyle(.secondary) }
                }
                Spacer(minLength: 10)
                Text(value)
                    .font(.subheadline.bold().monospacedDigit())
                    .foregroundStyle(.primary)
            }
            .padding(.vertical, 9)
            if !last { Divider() }
        }
    }

    // MARK: - 4. 趋势（只画真正随天变化的）

    @ViewBuilder
    private func trendCard(_ r: BatteryReport) -> some View {
        let capSamples = r.samples.filter { $0.nominalMah != nil }
        let socSamples = r.samples.filter { $0.dailyMinSoc != nil && $0.dailyMaxSoc != nil }
        CardBox {
            VStack(alignment: .leading, spacing: 12) {
                SectionHeader(icon: "chart.xyaxis.line", color: .indigo, title: "历史趋势")
                if capSamples.count >= 2 {
                    Text("满充容量（mAh）").font(.caption.weight(.medium)).foregroundStyle(.secondary)
                    Chart(capSamples) { s in
                        LineMark(x: .value("日期", s.date),
                                 y: .value("满充", s.nominalMah ?? 0))
                            .foregroundStyle(.blue)
                            .interpolationMethod(.monotone)
                        PointMark(x: .value("日期", s.date),
                                  y: .value("满充", s.nominalMah ?? 0))
                            .foregroundStyle(.blue)
                            .symbolSize(28)
                    }
                    .chartYScale(domain: .automatic(includesZero: false))
                    .frame(height: 150)
                }
                if socSamples.count >= 2 {
                    Text("每日电量区间（%）").font(.caption.weight(.medium)).foregroundStyle(.secondary)
                        .padding(.top, 4)
                    Chart(socSamples) { s in
                        BarMark(
                            x: .value("日期", s.date, unit: .day),
                            yStart: .value("最低", s.dailyMinSoc ?? 0),
                            yEnd: .value("最高", s.dailyMaxSoc ?? 0),
                            width: .fixed(10))
                            .foregroundStyle(.teal)
                            .cornerRadius(3)
                    }
                    .chartYScale(domain: 0...100)
                    .frame(height: 130)
                    Text("每条柱子是当天用到的最低与充到的最高电量，长期维持在 20–80% 最护电池。")
                        .font(.caption2).foregroundStyle(.secondary)
                }
                if capSamples.count < 2 && socSamples.count < 2 {
                    Text("只解析到 1 天日志，趋势图需要至少 2 天的记录。开启「共享 iPhone 分析」后每天会自动积累。")
                        .font(.footnote).foregroundStyle(.secondary)
                }
            }
        }
    }

    // MARK: - 5. 内阻分布（Ra Table）

    @ViewBuilder
    private func resistanceCard(_ r: BatteryReport) -> some View {
        if !r.raTable.isEmpty {
            // 第 15 档是放电截止点（阻值极高，画进去会压扁其它），单独说明不入图
            let charted = r.raTable.filter { $0.id <= 13 }
            CardBox {
                VStack(alignment: .leading, spacing: 12) {
                    HStack(alignment: .firstTextBaseline) {
                        SectionHeader(icon: "chart.bar.xaxis", color: .orange, title: "内阻分布")
                        Spacer()
                        if let ra = r.weightedRa {
                            Text("加权 \(ra) mΩ")
                                .font(.caption.bold().monospacedDigit())
                                .foregroundStyle(raColor(r.weightedRa))
                        }
                    }
                    Chart(charted) { p in
                        BarMark(
                            x: .value("档位", "R\(p.id)"),
                            y: .value("内阻", p.resistanceMOhm),
                            width: .fixed(12))
                            .foregroundStyle(.orange)
                            .cornerRadius(2)
                    }
                    .frame(height: 140)
                    Text("R1–R13 是不同电量下的电芯内阻（mΩ），越低越健康；R14/R15 为放电截止档，阻值天然偏高，未计入。")
                        .font(.caption2).foregroundStyle(.secondary)
                }
            }
        }
    }

    // MARK: - 6. 寿命极值（一生累计，非实时）

    private func lifetimeExtremesCard(_ r: BatteryReport) -> some View {
        CardBox {
            VStack(alignment: .leading, spacing: 12) {
                SectionHeader(icon: "gauge.with.dots.needle.67percent", color: .pink, title: "寿命极值")
                Text("以下为电量计记录的一生累计极值，不随当天变化。")
                    .font(.caption2).foregroundStyle(.secondary)
                VStack(spacing: 0) {
                    detailRow("电压区间", voltageRange(r))
                    detailRow("峰值充电",
                              r.maxChargeCurrentMA.map { "\($0) mA" } ?? "--",
                              note: r.peakChargePowerW.map { String(format: "约 %.0f W", $0) })
                    detailRow("峰值放电",
                              r.maxDischargeCurrentMA.map { "\($0) mA" } ?? "--",
                              note: r.peakDischargePowerW.map { String(format: "约 %.0f W", $0) })
                    detailRow("温度区间",
                              tempRange(r),
                              note: r.avgTempC.map { String(format: "均温 %.0f℃", $0) })
                    detailRow("累计工作时长",
                              r.totalOperatingHours.map { "\($0) 小时" } ?? "--")
                    detailRow("制造批次代码",
                              r.weekMfd.map(String.init) ?? "--",
                              note: "WeekMfd 原始值", last: true)
                }
            }
        }
    }

    // MARK: - 7. 全部底层字段

    private func rawTelemetryCard(_ r: BatteryReport) -> some View {
        CardBox {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text("全部底层电池字段（\(r.rawTelemetry.count) 项）")
                        .font(.subheadline.weight(.medium))
                    Spacer()
                    Button {
                        let text = r.rawTelemetry.map { "\($0.key) = \($0.value)" }.joined(separator: "\n")
                        UIPasteboard.general.string = text
                        copiedRaw = true
                        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { copiedRaw = false }
                    } label: {
                        Label(copiedRaw ? "已复制" : "一键复制",
                              systemImage: copiedRaw ? "checkmark" : "doc.on.doc")
                            .font(.caption.weight(.semibold))
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.small)
                }

                DisclosureGroup(showRawTelemetry ? "收起字段列表" : "展开查看全部字段", isExpanded: $showRawTelemetry) {
                    VStack(alignment: .leading, spacing: 6) {
                        ForEach(r.rawTelemetry) { item in
                            HStack(alignment: .firstTextBaseline) {
                                Text(item.key)
                                    .font(.caption.monospaced())
                                    .foregroundStyle(.secondary)
                                Spacer(minLength: 8)
                                Text(item.value)
                                    .font(.caption.bold().monospacedDigit())
                            }
                            Divider()
                        }
                    }
                    .padding(.top, 8)
                }
                .font(.footnote)
            }
        }
    }

    // MARK: - 8. 诊断

    private func diagnosticsCard() -> some View {
        CardBox {
            DisclosureGroup("诊断日志（纯只读 · 零风险）", isExpanded: $showDiagLogs) {
                VStack(alignment: .leading, spacing: 8) {
                    Text(vm.logs.joined(separator: "\n"))
                        .font(.caption2.monospaced())
                        .foregroundStyle(.secondary)
                        .textSelection(.enabled)
                        .padding(.top, 6)
                    Button {
                        UIPasteboard.general.string = vm.logs.joined(separator: "\n")
                        copied = true
                        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { copied = false }
                    } label: {
                        Label(copied ? "已复制" : "复制诊断日志", systemImage: copied ? "checkmark" : "doc.on.doc")
                            .font(.footnote)
                    }
                }
            }
            .font(.subheadline.weight(.medium))
        }
    }

    // MARK: - 取值与判级

    private func healthColor(_ pct: Double?) -> Color {
        guard let p = pct else { return .primary }
        if p >= 90 { return .green }
        if p >= 80 { return .yellow }
        return .orange
    }

    private func raColor(_ ra: Int?) -> Color {
        guard let v = ra else { return .primary }
        if v <= 50 { return .green }
        if v <= 85 { return .yellow }
        return .orange
    }

    private func raVerdict(_ ra: Int?) -> String {
        guard let v = ra else { return "—" }
        if v <= 50 { return "极佳" }
        if v <= 85 { return "良好" }
        if v <= 120 { return "一般" }
        return "偏高"
    }

    private func fccRange(_ r: BatteryReport) -> String {
        guard let lo = r.minFCC, let hi = r.maxFCC else { return "--" }
        return "\(lo) – \(hi) mAh"
    }

    private func qmaxRange(_ r: BatteryReport) -> String? {
        guard let lo = r.minQmax, let hi = r.maxQmax else { return nil }
        return "区间 \(lo) – \(hi)"
    }

    private func voltageRange(_ r: BatteryReport) -> String {
        guard let lo = r.minPackVoltageMV, let hi = r.maxPackVoltageMV else { return "--" }
        return "\(lo) – \(hi) mV"
    }

    private func tempRange(_ r: BatteryReport) -> String {
        guard let lo = r.minTempC, let hi = r.maxTempC else { return "--" }
        return String(format: "%.1f – %.1f ℃", lo, hi)
    }
}

private struct CardBox<Content: View>: View {
    @ViewBuilder let content: Content
    var body: some View {
        content
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color(uiColor: .systemBackground), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .shadow(color: .black.opacity(0.04), radius: 6, y: 2)
    }
}

private struct SectionHeader: View {
    let icon: String
    let color: Color
    let title: String

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: icon)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.white)
                .frame(width: 26, height: 26)
                .background(color, in: RoundedRectangle(cornerRadius: 7, style: .continuous))
            Text(title)
                .font(.headline)
        }
    }
}
