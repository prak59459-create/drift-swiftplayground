import SwiftUI

struct ContentView: View {
    @Environment(\.scenePhase) private var scenePhase: ScenePhase
    @State private var settings: DriftSettings = DriftSettings()
    @State private var engine: DriftSimulationEngine = DriftSimulationEngine()
    @State private var showsHUD: Bool = false
    @State private var showsChart: Bool = false

    var body: some View {
        ZStack(alignment: .bottom) {
            DriftCanvasView(
                engine: engine,
                config: settings.state.config,
                theme: settings.state.theme,
                isPaused: scenePhase != .active,
                onTap: toggleHUD
            )
            .ignoresSafeArea()

            if showsHUD {
                ControlHUDView(settings: settings, showsChart: $showsChart)
                    .padding()
                    .transition(.opacity)
            }
        }
        .background(Color.black.ignoresSafeArea())
        .statusBarHidden(!showsHUD)
        .persistentSystemOverlays(showsHUD ? .automatic : .hidden)
        .sheet(isPresented: $showsChart) {
            PerformanceChartView(engine: engine)
                .presentationDetents([.medium, .large])
        }
    }

    private func toggleHUD() {
        withAnimation(.easeInOut(duration: 0.35)) {
            showsHUD.toggle()
        }
    }
}
