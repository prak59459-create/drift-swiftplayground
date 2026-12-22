import Foundation
import Observation

/// 保存対象の設定一式。
struct DriftState: Codable, Equatable, Sendable {
    var config: SimulationConfig = SimulationConfig()
    var themeID: String = DriftTheme.spectrum.id
    var customTheme: DriftTheme = DriftTheme.defaultCustom

    var themes: [DriftTheme] {
        return DriftTheme.presets + [customTheme]
    }

    var theme: DriftTheme {
        return themes.first { (theme: DriftTheme) -> Bool in theme.id == themeID } ?? DriftTheme.spectrum
    }

    func validated() -> DriftState {
        var result: DriftState = self
        result.config = config.validated()
        result.themeID = theme.id
        if customTheme.id != DriftTheme.customID || customTheme.colors.count != DriftTheme.defaultCustom.colors.count {
            result.customTheme = DriftTheme.defaultCustom
        }
        return result
    }
}

@MainActor
@Observable
final class DriftSettings {
    var state: DriftState {
        didSet {
            if state != oldValue { save() }
        }
    }

    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private let storageKey: String = "drift.state.v1"

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        let data: Data? = defaults.data(forKey: "drift.state.v1")
        let stored: DriftState? = data.flatMap { (data: Data) -> DriftState? in
            try? JSONDecoder().decode(DriftState.self, from: data)
        }
        self.state = (stored ?? DriftState()).validated()
    }

    func resetConfig() {
        state.config = SimulationConfig()
    }

    private func save() {
        guard let data: Data = try? JSONEncoder().encode(state) else { return }
        defaults.set(data, forKey: storageKey)
    }
}
