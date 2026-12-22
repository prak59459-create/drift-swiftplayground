import SwiftUI

struct DriftCanvasView: View {
    let engine: DriftSimulationEngine
    let config: SimulationConfig
    let theme: DriftTheme
    let isPaused: Bool
    let onTap: () -> Void

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 120.0, paused: isPaused)) { timeline in
            let time: Double = timeline.date.timeIntervalSinceReferenceDate
            Canvas(opaque: true) { (context: inout GraphicsContext, size: CGSize) in
                engine.advance(
                    to: time,
                    width: Float(size.width),
                    height: Float(size.height),
                    config: config,
                    theme: theme
                )
                let bounds: CGRect = CGRect(origin: .zero, size: size)
                context.fill(Path(bounds), with: .color(.black))
                DriftRenderer.draw(engine: engine, glow: config.glow, in: &context)
            }
        }
        .contentShape(Rectangle())
        .onTapGesture { onTap() }
        .gesture(vortexGesture)
        .accessibilityLabel(Text("Drift アニメーション"))
    }

    private var vortexGesture: some Gesture {
        DragGesture(minimumDistance: 8)
            .onChanged { (value: DragGesture.Value) in
                engine.touchMoved(x: Float(value.location.x), y: Float(value.location.y))
            }
            .onEnded { (_: DragGesture.Value) in
                engine.touchEnded()
            }
    }
}
