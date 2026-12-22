import SwiftUI

/// 全ての線を「色 × 区間」ごとの Path にまとめ、最大 72 回の塗りつぶしで描画する。
enum DriftRenderer {
    private static let segmentCount: Int = 3
    private static let segmentOpacity: [Double] = [0.3, 0.65, 1.0]
    private static let layerWidth: [CGFloat] = [3.6, 2.8, 2.0]

    static func draw(engine: DriftSimulationEngine, glow: Double, in context: inout GraphicsContext) {
        let colorCount: Int = DriftSimulationEngine.colorCount
        var paths: [Path] = Array(repeating: Path(), count: colorCount * segmentCount)
        for line: Int in 0..<engine.lineCount {
            appendLine(line, of: engine, to: &paths)
        }

        let strength: Double = 0.4 + glow * 0.6
        context.blendMode = .plusLighter
        for colorIndex: Int in 0..<colorCount {
            let color: RGBColor = engine.palette.current[colorIndex]
            for segment: Int in 0..<segmentCount {
                let path: Path = paths[colorIndex * segmentCount + segment]
                guard !path.isEmpty else { continue }
                let shading: Color = Color(
                    .sRGB,
                    red: color.red,
                    green: color.green,
                    blue: color.blue,
                    opacity: segmentOpacity[segment] * strength
                )
                context.fill(path, with: .color(shading))
            }
        }
    }

    /// 根元で細く先端で太い針の形を 3 区間に分けて追加する。頂点の回り方向は常に同じ。
    private static func appendLine(_ line: Int, of engine: DriftSimulationEngine, to paths: inout [Path]) {
        let dx: CGFloat = CGFloat(engine.offsetX[line])
        let dy: CGFloat = CGFloat(engine.offsetY[line])
        let length: CGFloat = (dx * dx + dy * dy).squareRoot()
        guard length > 0.5 else { return }

        let x: CGFloat = CGFloat(engine.rootX[line])
        let y: CGFloat = CGFloat(engine.rootY[line])
        let fullWidth: CGFloat = layerWidth[engine.layer[line]]
        let halfWidth: CGFloat = fullWidth * min(length / 40, 1) * 0.5
        let nx: CGFloat = -dy / length * halfWidth
        let ny: CGFloat = dx / length * halfWidth

        let ax: CGFloat = x + dx * 0.4
        let ay: CGFloat = y + dy * 0.4
        let bx: CGFloat = x + dx * 0.75
        let by: CGFloat = y + dy * 0.75
        let cx: CGFloat = x + dx
        let cy: CGFloat = y + dy
        let base: Int = engine.colorIndex[line] * segmentCount

        paths[base].move(to: CGPoint(x: x, y: y))
        paths[base].addLine(to: CGPoint(x: ax + nx * 0.4, y: ay + ny * 0.4))
        paths[base].addLine(to: CGPoint(x: ax - nx * 0.4, y: ay - ny * 0.4))
        paths[base].closeSubpath()

        paths[base + 1].move(to: CGPoint(x: ax + nx * 0.4, y: ay + ny * 0.4))
        paths[base + 1].addLine(to: CGPoint(x: bx + nx * 0.75, y: by + ny * 0.75))
        paths[base + 1].addLine(to: CGPoint(x: bx - nx * 0.75, y: by - ny * 0.75))
        paths[base + 1].addLine(to: CGPoint(x: ax - nx * 0.4, y: ay - ny * 0.4))
        paths[base + 1].closeSubpath()

        // 先端は線幅ぶん膨らむ曲線で丸める。
        let tip: CGPoint = CGPoint(x: cx + ny * 2, y: cy - nx * 2)
        paths[base + 2].move(to: CGPoint(x: bx + nx * 0.75, y: by + ny * 0.75))
        paths[base + 2].addLine(to: CGPoint(x: cx + nx, y: cy + ny))
        paths[base + 2].addQuadCurve(to: CGPoint(x: cx - nx, y: cy - ny), control: tip)
        paths[base + 2].addLine(to: CGPoint(x: bx - nx * 0.75, y: by - ny * 0.75))
        paths[base + 2].closeSubpath()
    }
}
