import Charts
import SwiftUI

struct PerformanceChartView: View {
    let engine: DriftSimulationEngine

    var body: some View {
        TimelineView(.periodic(from: .now, by: 0.5)) { timeline in
            PerformanceSnapshotView(
                date: timeline.date,
                fps: engine.stats.latestFPS,
                history: engine.stats.history,
                speeds: engine.speedHistogram(),
                lineCount: engine.lineCount
            )
        }
    }
}

struct PerformanceSnapshotView: View {
    let date: Date
    let fps: Double
    let history: [FPSSample]
    let speeds: [SpeedBin]
    let lineCount: Int

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                HStack {
                    Text("FPS \(Int(fps.rounded()))")
                    Spacer()
                    Text("\(lineCount) 本")
                }
                .font(.title2.bold())
                .monospacedDigit()
                Text("フレームレート（直近 30 秒）")
                    .font(.headline)
                FPSChart(history: history)
                Text("線の先端の速さ（pt/秒）")
                    .font(.headline)
                SpeedChart(speeds: speeds)
            }
            .padding(24)
        }
    }
}

struct FPSChart: View {
    let history: [FPSSample]

    var body: some View {
        Chart(history) { (sample: FPSSample) in
            LineMark(
                x: .value("時刻", sample.id),
                y: .value("FPS", sample.fps)
            )
        }
        .chartXAxis(.hidden)
        .chartXScale(domain: xDomain)
        .chartYScale(domain: 0...130)
        .frame(height: 160)
    }

    private var xDomain: ClosedRange<Int> {
        let last: Int = max(history.last?.id ?? 0, FrameStats.historyLimit - 1)
        return (last - FrameStats.historyLimit + 1)...last
    }
}

struct SpeedChart: View {
    let speeds: [SpeedBin]

    var body: some View {
        Chart(speeds) { (bin: SpeedBin) in
            BarMark(
                x: .value("速さ", label(for: bin)),
                y: .value("本数", bin.count)
            )
        }
        .frame(height: 160)
    }

    private func label(for bin: SpeedBin) -> String {
        let suffix: String = bin.id == speeds.count - 1 ? "+" : ""
        return "\(Int(bin.lowerBound))\(suffix)"
    }
}
