import Foundation

struct SimulationConfig: Codable, Equatable, Sendable {
    /// 線の数（格子に合わせるため実際の本数は近似値）
    var lineCount: Double = 2_000
    /// 流れの進行速度の倍率
    var speed: Double = 1.0
    /// 波の細かさの倍率
    var waveScale: Double = 1.0
    /// 線の最大長（pt）
    var lineLength: Double = 80
    /// 発光の強さ
    var glow: Double = 0.6

    static let lineCountRange: ClosedRange<Double> = 500...2_500
    static let speedRange: ClosedRange<Double> = 0.1...3.0
    static let waveScaleRange: ClosedRange<Double> = 0.5...3.0
    static let lineLengthRange: ClosedRange<Double> = 20...160
    static let glowRange: ClosedRange<Double> = 0.2...1.0

    func validated() -> SimulationConfig {
        var result: SimulationConfig = self
        result.lineCount = Self.clamp(lineCount, to: Self.lineCountRange)
        result.speed = Self.clamp(speed, to: Self.speedRange)
        result.waveScale = Self.clamp(waveScale, to: Self.waveScaleRange)
        result.lineLength = Self.clamp(lineLength, to: Self.lineLengthRange)
        result.glow = Self.clamp(glow, to: Self.glowRange)
        return result
    }

    private static func clamp(_ value: Double, to range: ClosedRange<Double>) -> Double {
        return min(max(value, range.lowerBound), range.upperBound)
    }
}
