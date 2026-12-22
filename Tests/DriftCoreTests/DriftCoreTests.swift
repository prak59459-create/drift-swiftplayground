import Foundation
import Testing
@testable import DriftCore

private func run(
    _ engine: DriftSimulationEngine,
    seconds: Double,
    fps: Double,
    start: Double = 0,
    config: SimulationConfig = SimulationConfig(),
    theme: DriftTheme = .spectrum
) {
    for frame: Int in 0...Int((seconds * fps).rounded()) {
        engine.advance(to: start + Double(frame) / fps, width: 1180, height: 820, config: config, theme: theme)
    }
}

private func isFinite(_ engine: DriftSimulationEngine) -> Bool {
    return (0..<engine.lineCount).allSatisfy { (line: Int) -> Bool in
        engine.offsetX[line].isFinite && engine.offsetY[line].isFinite
            && (0..<DriftSimulationEngine.colorCount).contains(engine.colorIndex[line])
    }
}

@Suite struct NoiseTests {
    @Test func isDeterministicBoundedAndContinuous() {
        let first: FastNoise3D = FastNoise3D(seed: 1)
        let second: FastNoise3D = FastNoise3D(seed: 1)
        var largest: Float = 0
        for index: Int in 0..<50_000 {
            let x: Float = Float(index) * 0.0137 - 30
            let y: Float = Float(index % 977) * 0.031 - 12
            let z: Float = Float(index % 311) * 0.047
            let value: Float = first.value(x, y, z)
            #expect(value == second.value(x, y, z))
            #expect(abs(first.value(x + 0.001, y, z) - value) < 0.01)
            largest = max(largest, abs(value))
        }
        #expect(largest <= 1.05)
        #expect(largest > 0.5)
    }

    @Test func repeatsEvery256AlongTime() {
        let noise: FastNoise3D = FastNoise3D(seed: 9)
        #expect(abs(noise.value(3.3, 4.7, 0) - noise.value(3.3, 4.7, 255.9999)) < 0.001)
    }
}

@Suite struct PaletteTests {
    @Test func fadesFromCurrentToTargetWithoutJump() {
        let from: [RGBColor] = [RGBColor(0, 0, 0)]
        let to: [RGBColor] = [RGBColor(1, 1, 1)]
        var palette: PaletteLUT = PaletteLUT(colors: from, count: 4)
        palette.transition(to: to)
        #expect(palette.current[0] == from[0])
        palette.advance(by: PaletteLUT.fadeDuration / 2)
        #expect(abs(palette.current[0].red - 0.5) < 1e-9)
        palette.transition(to: from)
        #expect(abs(palette.current[0].red - 0.5) < 1e-9)
        palette.advance(by: PaletteLUT.fadeDuration)
        #expect(palette.current[0] == from[0])
    }

    @Test func expandsCyclically() {
        let table: [RGBColor] = PaletteLUT.expand([RGBColor(0, 0, 0), RGBColor(1, 1, 1)], count: 4)
        #expect(table.map(\.red) == [0, 0.5, 1, 0.5])
        #expect(PaletteLUT.expand([], count: 3).count == 3)
    }
}

@Suite struct EngineTests {
    @Test func matchesAcrossFrameRates() {
        let slow: DriftSimulationEngine = DriftSimulationEngine()
        let fast: DriftSimulationEngine = DriftSimulationEngine()
        run(slow, seconds: 10, fps: 60)
        run(fast, seconds: 10, fps: 120)
        #expect(slow.lineCount == fast.lineCount)
        for line: Int in 0..<slow.lineCount {
            #expect(abs(slow.offsetX[line] - fast.offsetX[line]) < 1)
            #expect(abs(slow.offsetY[line] - fast.offsetY[line]) < 1)
        }
    }

    @Test func staysFiniteAcrossResizesTouchesAndExtremes() {
        let engine: DriftSimulationEngine = DriftSimulationEngine()
        let sizes: [(Float, Float)] = [(1180, 820), (820, 1180), (320, 1366), (1, 1), (0, 0), (1376, 1032)]
        var config: SimulationConfig = SimulationConfig()
        var time: Double = 0
        for (index, size): (Int, (Float, Float)) in sizes.enumerated() {
            config.lineCount = index % 2 == 0 ? 500 : 2_500
            config.lineLength = index % 2 == 0 ? 160 : 20
            config.waveScale = index % 2 == 0 ? 0.5 : 3
            config.speed = 3
            for step: Int in 0..<120 {
                time += step == 60 ? 5 : 1.0 / 60
                engine.touchMoved(x: Float(step) * 40 - 500, y: Float(step * step) - 200)
                engine.advance(to: time, width: size.0, height: size.1, config: config, theme: .aurora)
            }
            engine.touchEnded()
            #expect(isFinite(engine))
        }
    }

    @Test func gridMatchesRequestedCount() {
        let engine: DriftSimulationEngine = DriftSimulationEngine()
        for count: Double in [500, 1_000, 2_000, 2_500] {
            var config: SimulationConfig = SimulationConfig()
            config.lineCount = count
            run(engine, seconds: 0, fps: 60, config: config)
            #expect(abs(Double(engine.lineCount) - count) / count < 0.05)
        }
    }

    @Test func sameTimestampDoesNotAdvance() {
        let engine: DriftSimulationEngine = DriftSimulationEngine()
        run(engine, seconds: 1, fps: 60)
        let before: Float = engine.offsetX[100]
        run(engine, seconds: 0, fps: 60, start: 1)
        #expect(engine.offsetX[100] == before)
    }

    @Test func touchDisturbsNearbyLinesThenFades() {
        let touched: DriftSimulationEngine = DriftSimulationEngine()
        let plain: DriftSimulationEngine = DriftSimulationEngine()
        run(touched, seconds: 2, fps: 60)
        run(plain, seconds: 2, fps: 60)
        touched.touchMoved(x: 560, y: 410)
        touched.touchMoved(x: 600, y: 410)
        touched.touchEnded()
        func largestDifference() -> Float {
            return (0..<plain.lineCount).map { (line: Int) -> Float in
                max(abs(touched.offsetX[line] - plain.offsetX[line]), abs(touched.offsetY[line] - plain.offsetY[line]))
            }.max() ?? 0
        }
        run(touched, seconds: 0.4, fps: 60, start: 2)
        run(plain, seconds: 0.4, fps: 60, start: 2)
        #expect(largestDifference() > 10)
        #expect(touched.offsetX[0] == plain.offsetX[0])
        run(touched, seconds: 5, fps: 60, start: 2.4)
        run(plain, seconds: 5, fps: 60, start: 2.4)
        #expect(largestDifference() < 0.5)
    }

    @Test func countsFramesAndSpeeds() {
        let engine: DriftSimulationEngine = DriftSimulationEngine()
        run(engine, seconds: 40, fps: 60)
        #expect(abs(engine.stats.latestFPS - 60) < 1)
        #expect(engine.stats.history.count == FrameStats.historyLimit)
        let total: Int = engine.speedHistogram().reduce(0) { (sum: Int, bin: SpeedBin) -> Int in sum + bin.count }
        #expect(total == engine.lineCount)
    }

    @Test func benchmark() {
        let engine: DriftSimulationEngine = DriftSimulationEngine()
        var config: SimulationConfig = SimulationConfig()
        config.lineCount = 2_500
        run(engine, seconds: 1, fps: 60, config: config)
        let elapsed: Duration = ContinuousClock().measure {
            run(engine, seconds: 5, fps: 100, start: 1, config: config)
        }
        print("engine update: \(elapsed / 500) / frame, \(engine.lineCount) lines")
    }
}

@MainActor
@Suite struct SettingsTests {
    @Test func persistsAndValidates() throws {
        let name: String = "drift.tests.\(UUID().uuidString)"
        let defaults: UserDefaults = try #require(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }

        let settings: DriftSettings = DriftSettings(defaults: defaults)
        #expect(settings.state == DriftState())
        settings.state.config.speed = 2
        settings.state.themeID = DriftTheme.customID
        settings.state.customTheme.colors[1] = RGBColor(0, 1, 0)
        let reloaded: DriftSettings = DriftSettings(defaults: defaults)
        #expect(reloaded.state == settings.state)
        #expect(reloaded.state.theme.colors[1] == RGBColor(0, 1, 0))

        settings.state.config.lineCount = 99_999
        settings.state.themeID = "missing"
        let repaired: DriftSettings = DriftSettings(defaults: defaults)
        #expect(repaired.state.config.lineCount == 2_500)
        #expect(repaired.state.theme == .spectrum)

        defaults.set(Data("broken".utf8), forKey: "drift.state.v1")
        #expect(DriftSettings(defaults: defaults).state == DriftState())
    }
}
