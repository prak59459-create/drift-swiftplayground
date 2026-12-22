import Foundation

struct FPSSample: Identifiable, Equatable {
    var id: Int
    var fps: Double
}

struct SpeedBin: Identifiable, Equatable {
    var id: Int
    var lowerBound: Double
    var upperBound: Double
    var count: Int
}

/// 描画フレーム数を 0.5 秒ごとに集計する。
struct FrameStats {
    static let window: Double = 0.5
    static let historyLimit: Int = 60

    private(set) var history: [FPSSample] = []
    private var windowStart: Double?
    private var lastTime: Double = 0
    private var frames: Int = 0
    private var nextID: Int = 0

    init() {
        history.reserveCapacity(Self.historyLimit + 1)
    }

    var latestFPS: Double {
        return history.last?.fps ?? 0
    }

    mutating func recordFrame(at time: Double) {
        guard let start: Double = windowStart, time - lastTime < 1, time >= lastTime else {
            windowStart = time
            lastTime = time
            frames = 0
            return
        }
        guard time > lastTime else { return }
        lastTime = time
        frames += 1
        let elapsed: Double = time - start
        guard elapsed >= Self.window else { return }
        history.append(FPSSample(id: nextID, fps: Double(frames) / elapsed))
        if history.count > Self.historyLimit { history.removeFirst() }
        nextID += 1
        windowStart = time
        frames = 0
    }
}
