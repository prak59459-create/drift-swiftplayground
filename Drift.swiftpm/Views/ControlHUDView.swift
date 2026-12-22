import SwiftUI

struct ControlHUDView: View {
    @Bindable var settings: DriftSettings
    @Binding var showsChart: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            ThemePickerRow(themes: settings.state.themes, selectedID: $settings.state.themeID)
            if settings.state.themeID == DriftTheme.customID {
                CustomColorRow(colors: $settings.state.customTheme.colors)
            }
            ParameterSliders(config: $settings.state.config)
            HStack {
                Button("初期値に戻す", systemImage: "arrow.counterclockwise") {
                    settings.resetConfig()
                }
                Spacer()
                Button("統計", systemImage: "chart.xyaxis.line") {
                    showsChart = true
                }
            }
            .buttonStyle(.bordered)
        }
        .padding(18)
        .frame(maxWidth: 560)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
    }
}

struct ThemePickerRow: View {
    let themes: [DriftTheme]
    @Binding var selectedID: String

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 10) {
                ForEach(themes) { (theme: DriftTheme) in
                    ThemeChip(theme: theme, isSelected: theme.id == selectedID) {
                        selectedID = theme.id
                    }
                }
            }
        }
    }
}

struct ThemeChip: View {
    let theme: DriftTheme
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 6) {
                Capsule()
                    .fill(gradient)
                    .frame(width: 84, height: 28)
                    .overlay {
                        Capsule().strokeBorder(Color.primary, lineWidth: isSelected ? 2 : 0)
                    }
                Text(theme.name)
                    .font(.caption)
                    .foregroundStyle(isSelected ? Color.primary : Color.secondary)
            }
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private var gradient: LinearGradient {
        let colors: [Color] = theme.colors.map { (color: RGBColor) -> Color in color.swiftUIColor }
        return LinearGradient(colors: colors, startPoint: .leading, endPoint: .trailing)
    }
}

struct CustomColorRow: View {
    @Binding var colors: [RGBColor]

    var body: some View {
        HStack(spacing: 20) {
            ForEach(colors.indices, id: \.self) { (index: Int) in
                ColorPicker("色 \(index + 1)", selection: binding(for: index), supportsOpacity: false)
                    .font(.caption)
                    .fixedSize()
            }
        }
    }

    private func binding(for index: Int) -> Binding<Color> {
        return Binding<Color>(
            get: { () -> Color in colors[index].swiftUIColor },
            set: { (color: Color) in colors[index] = RGBColor(color) }
        )
    }
}

struct ParameterSliders: View {
    @Binding var config: SimulationConfig

    var body: some View {
        VStack(spacing: 8) {
            ParameterSlider(
                title: "線の数", value: $config.lineCount,
                range: SimulationConfig.lineCountRange, step: 100, digits: 0
            )
            ParameterSlider(
                title: "速度", value: $config.speed,
                range: SimulationConfig.speedRange, step: 0.1, digits: 1
            )
            ParameterSlider(
                title: "波の細かさ", value: $config.waveScale,
                range: SimulationConfig.waveScaleRange, step: 0.1, digits: 1
            )
            ParameterSlider(
                title: "線の長さ", value: $config.lineLength,
                range: SimulationConfig.lineLengthRange, step: 5, digits: 0
            )
            ParameterSlider(
                title: "発光", value: $config.glow,
                range: SimulationConfig.glowRange, step: 0.05, digits: 2
            )
        }
    }
}

struct ParameterSlider: View {
    let title: String
    @Binding var value: Double
    let range: ClosedRange<Double>
    let step: Double
    let digits: Int

    var body: some View {
        HStack(spacing: 12) {
            Text(title)
                .frame(width: 88, alignment: .leading)
            Slider(value: $value, in: range, step: step) {
                Text(title)
            }
            Text(value, format: .number.precision(.fractionLength(digits)))
                .monospacedDigit()
                .frame(width: 56, alignment: .trailing)
        }
        .font(.subheadline)
    }
}

extension RGBColor {
    init(_ color: Color) {
        let resolved: Color.Resolved = color.resolve(in: EnvironmentValues())
        self.init(
            min(max(Double(resolved.red), 0), 1),
            min(max(Double(resolved.green), 0), 1),
            min(max(Double(resolved.blue), 0), 1)
        )
    }

    var swiftUIColor: Color {
        return Color(.sRGB, red: red, green: green, blue: blue, opacity: 1)
    }
}
