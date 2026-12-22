import Foundation

/// 循環パレットを固定数の色へ展開し、テーマ切り替え時に数秒かけて補間する。
struct PaletteLUT {
    static let fadeDuration: Double = 2.5

    private(set) var current: [RGBColor]
    private var source: [RGBColor]
    private var target: [RGBColor]
    private var elapsed: Double = PaletteLUT.fadeDuration

    init(colors: [RGBColor], count: Int) {
        let table: [RGBColor] = Self.expand(colors, count: count)
        current = table
        source = table
        target = table
    }

    /// 現在表示中の色を起点に、新しいパレットへの遷移を始める。
    mutating func transition(to colors: [RGBColor]) {
        source = current
        target = Self.expand(colors, count: current.count)
        elapsed = 0
    }

    mutating func advance(by dt: Double) {
        guard elapsed < Self.fadeDuration else { return }
        elapsed = min(elapsed + dt, Self.fadeDuration)
        let linear: Double = elapsed / Self.fadeDuration
        let eased: Double = linear * linear * (3 - 2 * linear)
        for index: Int in 0..<current.count {
            current[index] = source[index].mixed(with: target[index], amount: eased)
        }
    }

    static func expand(_ colors: [RGBColor], count: Int) -> [RGBColor] {
        guard let first: RGBColor = colors.first else {
            return Array(repeating: RGBColor(1, 1, 1), count: count)
        }
        var table: [RGBColor] = Array(repeating: first, count: count)
        for index: Int in 0..<count {
            let position: Double = Double(index) / Double(count) * Double(colors.count)
            let lower: Int = Int(position)
            let upper: Int = (lower + 1) % colors.count
            table[index] = colors[lower].mixed(with: colors[upper], amount: position - Double(lower))
        }
        return table
    }
}
