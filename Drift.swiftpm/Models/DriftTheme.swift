import Foundation

struct RGBColor: Codable, Equatable, Sendable {
    var red: Double
    var green: Double
    var blue: Double

    init(_ red: Double, _ green: Double, _ blue: Double) {
        self.red = red
        self.green = green
        self.blue = blue
    }

    func mixed(with other: RGBColor, amount: Double) -> RGBColor {
        let r: Double = red + (other.red - red) * amount
        let g: Double = green + (other.green - green) * amount
        let b: Double = blue + (other.blue - blue) * amount
        return RGBColor(r, g, b)
    }
}

struct DriftTheme: Codable, Equatable, Identifiable, Sendable {
    var id: String
    var name: String
    /// 循環パレット。末尾の色は先頭の色へ滑らかにつながる。
    var colors: [RGBColor]

    static let customID: String = "custom"

    static let spectrum: DriftTheme = DriftTheme(
        id: "spectrum",
        name: "スペクトラム",
        colors: [
            RGBColor(0.98, 0.26, 0.36),
            RGBColor(1.00, 0.62, 0.20),
            RGBColor(0.46, 0.86, 0.40),
            RGBColor(0.16, 0.66, 0.98),
            RGBColor(0.60, 0.34, 0.96)
        ]
    )

    static let aurora: DriftTheme = DriftTheme(
        id: "aurora",
        name: "オーロラ",
        colors: [
            RGBColor(0.10, 0.90, 0.58),
            RGBColor(0.16, 0.72, 0.88),
            RGBColor(0.36, 0.32, 0.92),
            RGBColor(0.70, 0.30, 0.84),
            RGBColor(0.20, 0.62, 0.70)
        ]
    )

    static let sunset: DriftTheme = DriftTheme(
        id: "sunset",
        name: "サンセット",
        colors: [
            RGBColor(1.00, 0.72, 0.30),
            RGBColor(1.00, 0.42, 0.24),
            RGBColor(0.92, 0.22, 0.42),
            RGBColor(0.52, 0.20, 0.62),
            RGBColor(0.94, 0.40, 0.46)
        ]
    )

    static let deepSea: DriftTheme = DriftTheme(
        id: "deepSea",
        name: "ディープシー",
        colors: [
            RGBColor(0.06, 0.26, 0.72),
            RGBColor(0.08, 0.52, 0.86),
            RGBColor(0.24, 0.86, 0.88),
            RGBColor(0.70, 0.94, 0.96),
            RGBColor(0.10, 0.40, 0.66)
        ]
    )

    static let defaultCustom: DriftTheme = DriftTheme(
        id: DriftTheme.customID,
        name: "カスタム",
        colors: [
            RGBColor(1.00, 0.36, 0.62),
            RGBColor(0.98, 0.84, 0.44),
            RGBColor(0.30, 0.78, 0.94)
        ]
    )

    static let presets: [DriftTheme] = [spectrum, aurora, sunset, deepSea]
}
