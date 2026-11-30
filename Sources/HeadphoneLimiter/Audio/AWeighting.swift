import Foundation

/// IEC 61672 A-weighting as three biquads, made digital with the bilinear transform and normalised to 0 dB at 1 kHz.
/// Above ~10 kHz the bilinear transform reads slightly low at 44.1/48 kHz, which barely matters for loudness of music.
/// Double precision keeps the 20 Hz double pole accurate and costs nothing extra on Apple silicon.
struct AWeightingFilter {
    private struct Biquad {
        var b0 = 0.0, b1 = 0.0, b2 = 0.0, a1 = 0.0, a2 = 0.0
        var z1 = 0.0, z2 = 0.0

        /// Analog section (n2 s² + n1 s + n0) / (d2 s² + d1 s + d0) mapped with s = k (1 − z⁻¹)/(1 + z⁻¹).
        init(n: (Double, Double, Double), d: (Double, Double, Double), k: Double) {
            let k2 = k * k
            let a0 = d.0 * k2 + d.1 * k + d.2
            b0 = (n.0 * k2 + n.1 * k + n.2) / a0
            b1 = (2 * n.2 - 2 * n.0 * k2) / a0
            b2 = (n.0 * k2 - n.1 * k + n.2) / a0
            a1 = (2 * d.2 - 2 * d.0 * k2) / a0
            a2 = (d.0 * k2 - d.1 * k + d.2) / a0
        }

        mutating func process(_ x: Double) -> Double {
            let y = b0 * x + z1
            z1 = b1 * x - a1 * y + z2
            z2 = b2 * x - a2 * y
            return y
        }

        func magnitude(at frequency: Double, sampleRate: Double) -> Double {
            let w = 2 * Double.pi * frequency / sampleRate
            let (c1, s1, c2, s2) = (cos(w), -sin(w), cos(2 * w), -sin(2 * w))
            let numRe = b0 + b1 * c1 + b2 * c2, numIm = b1 * s1 + b2 * s2
            let denRe = 1 + a1 * c1 + a2 * c2, denIm = a1 * s1 + a2 * s2
            return sqrt((numRe * numRe + numIm * numIm) / (denRe * denRe + denIm * denIm))
        }
    }

    // Stored sections rather than an array: no bounds or uniqueness checks per sample.
    private var low: Biquad
    private var mid: Biquad
    private var high: Biquad
    private let gain: Double

    init(sampleRate: Double) {
        let (f1, f2, f3, f4) = (20.598997, 107.65265, 737.86223, 12194.217)
        let (w1, w2, w3, w4) = (2 * Double.pi * f1, 2 * Double.pi * f2, 2 * Double.pi * f3, 2 * Double.pi * f4)
        let k = 2 * sampleRate
        low = Biquad(n: (1, 0, 0), d: (1, 2 * w1, w1 * w1), k: k)
        mid = Biquad(n: (1, 0, 0), d: (1, w2 + w3, w2 * w3), k: k)
        high = Biquad(n: (0, 0, w4 * w4), d: (1, 2 * w4, w4 * w4), k: k)
        gain = 1 / [low, mid, high].reduce(1.0) { $0 * $1.magnitude(at: 1000, sampleRate: sampleRate) }
    }

    mutating func process(_ x: Double) -> Double {
        high.process(mid.process(low.process(x * gain)))
    }
}
