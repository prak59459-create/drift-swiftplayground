import Foundation

/// 格子に根元を固定した線を、ノイズから作った渦状の流れに追従させる。
/// 毎フレーム書き換わるため、あえて Observable にしない。
final class DriftSimulationEngine {
    static let colorCount: Int = 24
    static let layerCount: Int = 3
    static let maxVortexCount: Int = 8
    static let vortexLifetime: Float = 1.5
    static let vortexRadius: Float = 150
    /// 画面端が暗く抜けないよう、格子を画面の外まで広げる幅（pt）
    static let margin: Float = 48

    private struct Vortex {
        var x: Float = 0
        var y: Float = 0
        var directionX: Float = 0
        var directionY: Float = 0
        var spin: Float = 1
        var age: Float = DriftSimulationEngine.vortexLifetime
    }

    /// 1 フレーム分の減衰振動の厳密解。フレームレートに依存しない。
    private struct SpringStep {
        var positionFromOffset: Float
        var positionFromVelocity: Float
        var velocityFromOffset: Float
        var velocityFromVelocity: Float

        init(frequency: Float, damping: Float, dt: Float) {
            let decay: Float = damping * frequency
            let damped: Float = frequency * (1 - damping * damping).squareRoot()
            let envelope: Float = exp(-decay * dt)
            let cosine: Float = cos(damped * dt)
            let sine: Float = sin(damped * dt) / damped
            positionFromOffset = envelope * (cosine + decay * sine)
            positionFromVelocity = envelope * sine
            velocityFromOffset = -envelope * frequency * frequency * sine
            velocityFromVelocity = envelope * (cosine - decay * sine)
        }
    }

    // 層ごとの追従の速さと長さ。違いが布のような奥行きになる。
    private static let layerFrequency: [Float] = [3.2, 4.6, 6.4]
    private static let layerLength: [Float] = [1.0, 0.84, 0.68]

    private(set) var lineCount: Int = 0
    private(set) var columns: Int = 0
    private(set) var rows: Int = 0
    private(set) var rootX: UnsafeMutablePointer<Float> = .allocate(capacity: 1)
    private(set) var rootY: UnsafeMutablePointer<Float> = .allocate(capacity: 1)
    /// 根元から先端へのベクトル
    private(set) var offsetX: UnsafeMutablePointer<Float> = .allocate(capacity: 1)
    private(set) var offsetY: UnsafeMutablePointer<Float> = .allocate(capacity: 1)
    private(set) var layer: UnsafeMutablePointer<Int> = .allocate(capacity: 1)
    private(set) var colorIndex: UnsafeMutablePointer<Int> = .allocate(capacity: 1)
    private var velocityX: UnsafeMutablePointer<Float> = .allocate(capacity: 1)
    private var velocityY: UnsafeMutablePointer<Float> = .allocate(capacity: 1)
    private var targetX: UnsafeMutablePointer<Float> = .allocate(capacity: 1)
    private var targetY: UnsafeMutablePointer<Float> = .allocate(capacity: 1)
    private var potential: UnsafeMutablePointer<Float> = .allocate(capacity: 1)

    private(set) var palette: PaletteLUT = PaletteLUT(
        colors: DriftTheme.spectrum.colors,
        count: DriftSimulationEngine.colorCount
    )
    private(set) var stats: FrameStats = FrameStats()

    private let noise: FastNoise3D
    private var paletteColors: [RGBColor]?
    private var vortices: [Vortex] = Array(repeating: Vortex(), count: DriftSimulationEngine.maxVortexCount)
    private var nextVortex: Int = 0
    private var lastTouch: (x: Float, y: Float)?
    private var lastDirection: (x: Float, y: Float) = (0, 0)
    private var spin: Float = 1

    private var lastTime: Double?
    /// ノイズの時間軸。周期 256 で折り返す。
    private var phase: Double = 0
    private var colorPhase: Double = 0
    private var width: Float = 0
    private var height: Float = 0
    private var cellWidth: Float = 1
    private var cellHeight: Float = 1
    private var requestedCount: Int = 0

    init(seed: UInt64 = 20_191_007) {
        noise = FastNoise3D(seed: seed)
    }

    deinit {
        deallocateBuffers()
    }

    // MARK: - 更新

    /// 同じ時刻で再度呼ばれても状態は進まない。
    func advance(to time: Double, width: Float, height: Float, config: SimulationConfig, theme: DriftTheme) {
        guard width > 0, height > 0 else { return }
        let dt: Double = min(max(time - (lastTime ?? time), 0), 0.1)
        lastTime = time
        stats.recordFrame(at: time)
        updatePalette(theme: theme, dt: dt)

        phase = (phase + dt * config.speed * 0.07).truncatingRemainder(dividingBy: 256)
        colorPhase = (colorPhase + dt * config.speed * 0.012).truncatingRemainder(dividingBy: 1)

        let count: Int = Int(config.lineCount)
        let needsLayout: Bool = width != self.width || height != self.height || count != requestedCount
        let isFirstLayout: Bool = lineCount == 0
        if needsLayout {
            layout(width: width, height: height, count: count)
        }
        guard dt > 0 || needsLayout else { return }

        updateTargets(config: config)
        applyVortices(dt: Float(dt), length: Float(config.lineLength))
        if needsLayout && !isFirstLayout {
            snapToTargets()
        } else {
            integrate(dt: Float(dt))
        }
        updateColors()
    }

    private func updatePalette(theme: DriftTheme, dt: Double) {
        if paletteColors == nil {
            palette = PaletteLUT(colors: theme.colors, count: Self.colorCount)
            paletteColors = theme.colors
        } else if paletteColors != theme.colors {
            palette.transition(to: theme.colors)
            paletteColors = theme.colors
        }
        palette.advance(by: dt)
    }

    private func updateTargets(config: SimulationConfig) {
        let stride: Int = columns + 2
        let frequency: Float = Float(config.waveScale) / 480
        let stepX: Float = cellWidth * frequency
        let stepY: Float = cellHeight * frequency
        let z: Float = Float(phase)
        let field: UnsafeMutablePointer<Float> = potential

        for row: Int in 0..<(rows + 2) {
            let y: Float = (Float(row) - 0.5) * stepY + 8
            for column: Int in 0..<stride {
                let x: Float = (Float(column) - 0.5) * stepX + 8
                let broad: Float = noise.value(x, y, z)
                let fine: Float = noise.value(x * 2 + 37.3, y * 2 + 11.7, z * 2)
                field[row * stride + column] = broad + fine * 0.22
            }
        }

        let length: Float = Float(config.lineLength)
        let gradientX: Float = 1.25 / (2 * stepX)
        let gradientY: Float = 1.25 / (2 * stepY)
        for row: Int in 0..<rows {
            for column: Int in 0..<columns {
                let line: Int = row * columns + column
                let node: Int = (row + 1) * stride + column + 1
                // ポテンシャルの回転を取ると、湧き出しのない渦状の流れになる。
                let u: Float = (field[node + stride] - field[node - stride]) * gradientY
                let v: Float = (field[node - 1] - field[node + 1]) * gradientX
                let scale: Float = length / (1 + u * u + v * v).squareRoot()
                targetX[line] = u * scale
                targetY[line] = v * scale
            }
        }
    }

    private func integrate(dt: Float) {
        for layerIndex: Int in 0..<Self.layerCount {
            let step: SpringStep = SpringStep(frequency: Self.layerFrequency[layerIndex], damping: 0.72, dt: dt)
            let length: Float = Self.layerLength[layerIndex]
            for line: Int in 0..<lineCount where layer[line] == layerIndex {
                let goalX: Float = targetX[line] * length
                let goalY: Float = targetY[line] * length
                let deltaX: Float = offsetX[line] - goalX
                let deltaY: Float = offsetY[line] - goalY
                let speedX: Float = velocityX[line]
                let speedY: Float = velocityY[line]
                offsetX[line] = goalX + step.positionFromOffset * deltaX + step.positionFromVelocity * speedX
                offsetY[line] = goalY + step.positionFromOffset * deltaY + step.positionFromVelocity * speedY
                velocityX[line] = step.velocityFromOffset * deltaX + step.velocityFromVelocity * speedX
                velocityY[line] = step.velocityFromOffset * deltaY + step.velocityFromVelocity * speedY
            }
        }
    }

    private func snapToTargets() {
        for line: Int in 0..<lineCount {
            let length: Float = Self.layerLength[layer[line]]
            offsetX[line] = targetX[line] * length
            offsetY[line] = targetY[line] * length
        }
    }

    private func updateColors() {
        let shift: Float = Float(colorPhase) + 1
        let scaleX: Float = 0.22 / (cellWidth * Float(columns))
        let scaleY: Float = 0.14 / (cellHeight * Float(rows))
        let turns: Float = 1 / (2 * Float.pi)
        let count: Float = Float(Self.colorCount)
        for line: Int in 0..<lineCount {
            let angle: Float = atan2(offsetY[line], offsetX[line]) * turns
            let x: Float = (rootX[line] + Self.margin) * scaleX
            let y: Float = (rootY[line] + Self.margin) * scaleY
            let hue: Float = angle + x + y + shift
            colorIndex[line] = Int(hue * count) % Self.colorCount
        }
    }

    // MARK: - タッチ

    func touchMoved(x: Float, y: Float) {
        guard let previous: (x: Float, y: Float) = lastTouch else {
            lastTouch = (x, y)
            return
        }
        let deltaX: Float = x - previous.x
        let deltaY: Float = y - previous.y
        let distance: Float = (deltaX * deltaX + deltaY * deltaY).squareRoot()
        guard distance >= 24 else { return }

        let directionX: Float = deltaX / distance
        let directionY: Float = deltaY / distance
        let turn: Float = lastDirection.x * directionY - lastDirection.y * directionX
        if abs(turn) > 0.05 { spin = turn > 0 ? 1 : -1 }
        vortices[nextVortex] = Vortex(
            x: x,
            y: y,
            directionX: directionX,
            directionY: directionY,
            spin: spin,
            age: 0
        )
        nextVortex = (nextVortex + 1) % Self.maxVortexCount
        lastTouch = (x, y)
        lastDirection = (directionX, directionY)
    }

    func touchEnded() {
        lastTouch = nil
        lastDirection = (0, 0)
    }

    private func applyVortices(dt: Float, length: Float) {
        let radius: Float = Self.vortexRadius
        for index: Int in 0..<Self.maxVortexCount {
            let vortex: Vortex = vortices[index]
            guard vortex.age < Self.vortexLifetime else { continue }
            vortices[index].age += dt
            let life: Float = 1 - vortex.age / Self.vortexLifetime
            let strength: Float = life * life * length

            let firstColumn: Int = max(Int((vortex.x - radius + Self.margin) / cellWidth), 0)
            let lastColumn: Int = min(Int((vortex.x + radius + Self.margin) / cellWidth), columns - 1)
            let firstRow: Int = max(Int((vortex.y - radius + Self.margin) / cellHeight), 0)
            let lastRow: Int = min(Int((vortex.y + radius + Self.margin) / cellHeight), rows - 1)
            guard firstColumn <= lastColumn, firstRow <= lastRow else { continue }

            for row: Int in firstRow...lastRow {
                for column: Int in firstColumn...lastColumn {
                    let line: Int = row * columns + column
                    let rx: Float = (rootX[line] - vortex.x) / radius
                    let ry: Float = (rootY[line] - vortex.y) / radius
                    let squared: Float = rx * rx + ry * ry
                    guard squared < 1 else { continue }
                    let falloff: Float = (1 - squared) * (1 - squared) * strength
                    let swirlX: Float = -ry * vortex.spin * 2.2 + vortex.directionX * 0.5
                    let swirlY: Float = rx * vortex.spin * 2.2 + vortex.directionY * 0.5
                    let x: Float = targetX[line] + swirlX * falloff
                    let y: Float = targetY[line] + swirlY * falloff
                    let magnitude: Float = (x * x + y * y).squareRoot()
                    let limit: Float = length * 1.5
                    let scale: Float = magnitude > limit ? limit / magnitude : 1
                    targetX[line] = x * scale
                    targetY[line] = y * scale
                }
            }
        }
    }

    // MARK: - 統計

    /// 線の先端の速さ（pt/秒）の分布。
    func speedHistogram(binCount: Int = 12, binWidth: Double = 5) -> [SpeedBin] {
        var counts: [Int] = Array(repeating: 0, count: binCount)
        for line: Int in 0..<lineCount {
            let vx: Float = velocityX[line]
            let vy: Float = velocityY[line]
            let speed: Double = Double((vx * vx + vy * vy).squareRoot())
            counts[min(Int(speed / binWidth), binCount - 1)] += 1
        }
        return counts.enumerated().map { (index: Int, count: Int) -> SpeedBin in
            SpeedBin(
                id: index,
                lowerBound: Double(index) * binWidth,
                upperBound: Double(index + 1) * binWidth,
                count: count
            )
        }
    }

    // MARK: - メモリ

    private func layout(width: Float, height: Float, count: Int) {
        self.width = width
        self.height = height
        requestedCount = count
        let gridWidth: Float = width + Self.margin * 2
        let gridHeight: Float = height + Self.margin * 2
        let spacing: Float = (gridWidth * gridHeight / Float(count)).squareRoot()
        columns = max(Int((gridWidth / spacing).rounded()), 1)
        rows = max(Int((gridHeight / spacing).rounded()), 1)
        cellWidth = gridWidth / Float(columns)
        cellHeight = gridHeight / Float(rows)
        lineCount = columns * rows

        deallocateBuffers()
        rootX = Self.makeBuffer(lineCount, 0)
        rootY = Self.makeBuffer(lineCount, 0)
        offsetX = Self.makeBuffer(lineCount, 0)
        offsetY = Self.makeBuffer(lineCount, 0)
        velocityX = Self.makeBuffer(lineCount, 0)
        velocityY = Self.makeBuffer(lineCount, 0)
        targetX = Self.makeBuffer(lineCount, 0)
        targetY = Self.makeBuffer(lineCount, 0)
        layer = Self.makeBuffer(lineCount, 0)
        colorIndex = Self.makeBuffer(lineCount, 0)
        potential = Self.makeBuffer((columns + 2) * (rows + 2), 0)

        for line: Int in 0..<lineCount {
            rootX[line] = (Float(line % columns) + 0.5) * cellWidth - Self.margin
            rootY[line] = (Float(line / columns) + 0.5) * cellHeight - Self.margin
            let hash: UInt64 = (UInt64(line) &+ 1) &* 0x9E37_79B9_7F4A_7C15
            layer[line] = Int((hash >> 40) % UInt64(Self.layerCount))
        }
    }

    private static func makeBuffer<Element>(_ count: Int, _ value: Element) -> UnsafeMutablePointer<Element> {
        let buffer: UnsafeMutablePointer<Element> = .allocate(capacity: count)
        buffer.initialize(repeating: value, count: count)
        return buffer
    }

    private func deallocateBuffers() {
        rootX.deallocate()
        rootY.deallocate()
        offsetX.deallocate()
        offsetY.deallocate()
        velocityX.deallocate()
        velocityY.deallocate()
        targetX.deallocate()
        targetY.deallocate()
        layer.deallocate()
        colorIndex.deallocate()
        potential.deallocate()
    }
}
