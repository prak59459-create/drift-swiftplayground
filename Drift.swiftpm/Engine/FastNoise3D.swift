import Foundation

/// 順列テーブルと勾配テーブルを事前計算した 3D パーリンノイズ。各軸とも周期は 256。
final class FastNoise3D {
    private let permutation: UnsafeMutablePointer<Int>
    private let gradientX: UnsafeMutablePointer<Float>
    private let gradientY: UnsafeMutablePointer<Float>
    private let gradientZ: UnsafeMutablePointer<Float>

    init(seed: UInt64) {
        permutation = UnsafeMutablePointer<Int>.allocate(capacity: 512)
        gradientX = UnsafeMutablePointer<Float>.allocate(capacity: 512)
        gradientY = UnsafeMutablePointer<Float>.allocate(capacity: 512)
        gradientZ = UnsafeMutablePointer<Float>.allocate(capacity: 512)

        var table: [Int] = Array(0..<256)
        var state: UInt64 = seed
        for index: Int in stride(from: 255, to: 0, by: -1) {
            state = state &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
            let other: Int = Int((state >> 33) % UInt64(index + 1))
            table.swapAt(index, other)
        }

        let directions: [(Float, Float, Float)] = [
            (1, 1, 0), (-1, 1, 0), (1, -1, 0), (-1, -1, 0),
            (1, 0, 1), (-1, 0, 1), (1, 0, -1), (-1, 0, -1),
            (0, 1, 1), (0, -1, 1), (0, 1, -1), (0, -1, -1)
        ]
        for index: Int in 0..<512 {
            let hash: Int = table[index & 255]
            let direction: (Float, Float, Float) = directions[hash % 12]
            (permutation + index).initialize(to: hash)
            (gradientX + index).initialize(to: direction.0)
            (gradientY + index).initialize(to: direction.1)
            (gradientZ + index).initialize(to: direction.2)
        }
    }

    deinit {
        permutation.deallocate()
        gradientX.deallocate()
        gradientY.deallocate()
        gradientZ.deallocate()
    }

    /// おおむね -1...1 の連続値を返す。
    func value(_ x: Float, _ y: Float, _ z: Float) -> Float {
        var ix: Int = Int(x)
        var iy: Int = Int(y)
        var iz: Int = Int(z)
        if x < Float(ix) { ix -= 1 }
        if y < Float(iy) { iy -= 1 }
        if z < Float(iz) { iz -= 1 }

        let fx: Float = x - Float(ix)
        let fy: Float = y - Float(iy)
        let fz: Float = z - Float(iz)
        let gx: Float = fx - 1
        let gy: Float = fy - 1
        let gz: Float = fz - 1

        let u: Float = fx * fx * fx * (fx * (fx * 6 - 15) + 10)
        let v: Float = fy * fy * fy * (fy * (fy * 6 - 15) + 10)
        let w: Float = fz * fz * fz * (fz * (fz * 6 - 15) + 10)

        let p: UnsafeMutablePointer<Int> = permutation
        let xi: Int = ix & 255
        let yi: Int = iy & 255
        let zi: Int = iz & 255
        let a: Int = p[xi] + yi
        let b: Int = p[xi + 1] + yi
        let aa: Int = p[a] + zi
        let ab: Int = p[a + 1] + zi
        let ba: Int = p[b] + zi
        let bb: Int = p[b + 1] + zi

        let n000: Float = gradientX[aa] * fx + gradientY[aa] * fy + gradientZ[aa] * fz
        let n100: Float = gradientX[ba] * gx + gradientY[ba] * fy + gradientZ[ba] * fz
        let n010: Float = gradientX[ab] * fx + gradientY[ab] * gy + gradientZ[ab] * fz
        let n110: Float = gradientX[bb] * gx + gradientY[bb] * gy + gradientZ[bb] * fz
        let n001: Float = gradientX[aa + 1] * fx + gradientY[aa + 1] * fy + gradientZ[aa + 1] * gz
        let n101: Float = gradientX[ba + 1] * gx + gradientY[ba + 1] * fy + gradientZ[ba + 1] * gz
        let n011: Float = gradientX[ab + 1] * fx + gradientY[ab + 1] * gy + gradientZ[ab + 1] * gz
        let n111: Float = gradientX[bb + 1] * gx + gradientY[bb + 1] * gy + gradientZ[bb + 1] * gz

        let x00: Float = n000 + u * (n100 - n000)
        let x10: Float = n010 + u * (n110 - n010)
        let x01: Float = n001 + u * (n101 - n001)
        let x11: Float = n011 + u * (n111 - n011)
        let y0: Float = x00 + v * (x10 - x00)
        let y1: Float = x01 + v * (x11 - x01)
        return y0 + w * (y1 - y0)
    }
}
