import Foundation

/// Alle Maße in „Katzen-Einheiten“: Ursprung zwischen den Pfoten, y nach oben, Blick nach rechts.
/// Eine Pose ist eine reine Zahlensammlung, dadurch lässt sich zwischen zwei Posen weich überblenden.
struct Pose {
    // Rumpf: zwei Kreise (Hinterteil, Brust), dazwischen eine Hülle
    var rearX: CGFloat = -19, rearY: CGFloat = 27, rearR: CGFloat = 14.5
    var chestX: CGFloat = 9, chestY: CGFloat = 28, chestR: CGFloat = 14
    var headX: CGFloat = 22, headY: CGFloat = 47, headTilt: CGFloat = 0
    // Beine: Hüfte und Pfote; n = vorne im Bild (nah), f = hinten im Bild (fern)
    var nfHX: CGFloat = 10, nfHY: CGFloat = 20, nfX: CGFloat = 10, nfY: CGFloat = 5
    var ffHX: CGFloat = 16, ffHY: CGFloat = 20, ffX: CGFloat = 17, ffY: CGFloat = 5.5
    var nbHX: CGFloat = -22, nbHY: CGFloat = 20, nbX: CGFloat = -24, nbY: CGFloat = 5
    var fbHX: CGFloat = -15, fbHY: CGFloat = 20, fbX: CGFloat = -15, fbY: CGFloat = 5.5
    // Oberschenkel (nur im Sitzen und Liegen sichtbar)
    var hauX: CGFloat = -19, hauY: CGFloat = 24, hauR: CGFloat = 0
    // Schwanz als kubische Kurve
    var t0X: CGFloat = -30, t0Y: CGFloat = 32
    var t1X: CGFloat = -42, t1Y: CGFloat = 34
    var t2X: CGFloat = -44, t2Y: CGFloat = 50
    var t3X: CGFloat = -38, t3Y: CGFloat = 60
    var tailFront: CGFloat = 0
    // Gesicht
    var eyeOpen: CGFloat = 1, happy: CGFloat = 0, pupil: CGFloat = 0.5
    var lookX: CGFloat = 0, lookY: CGFloat = 0
    var mouth: CGFloat = 0, tongue: CGFloat = 0, earBack: CGFloat = 0, blush: CGFloat = 0
    // Ganzer Körper
    var squash: CGFloat = 1, rot: CGFloat = 0, pawFront: CGFloat = 0

    static let felder: [WritableKeyPath<Pose, CGFloat>] = [
        \.rearX, \.rearY, \.rearR, \.chestX, \.chestY, \.chestR, \.headX, \.headY, \.headTilt,
        \.nfHX, \.nfHY, \.nfX, \.nfY, \.ffHX, \.ffHY, \.ffX, \.ffY,
        \.nbHX, \.nbHY, \.nbX, \.nbY, \.fbHX, \.fbHY, \.fbX, \.fbY,
        \.hauX, \.hauY, \.hauR,
        \.t0X, \.t0Y, \.t1X, \.t1Y, \.t2X, \.t2Y, \.t3X, \.t3Y, \.tailFront,
        \.eyeOpen, \.happy, \.pupil, \.lookX, \.lookY, \.mouth, \.tongue, \.earBack, \.blush,
        \.squash, \.rot, \.pawFront,
    ]

    static func mix(_ a: Pose, _ b: Pose, _ t: CGFloat) -> Pose {
        if t >= 1 { return b }
        var r = a
        for k in felder { r[keyPath: k] = a[keyPath: k] + (b[keyPath: k] - a[keyPath: k]) * t }
        return r
    }
}

@inline(__always) func welle(_ t: Double, _ hz: Double, _ phase: Double = 0) -> CGFloat {
    CGFloat(sin((t * hz + phase) * 2 * .pi))
}
func klemm(_ v: CGFloat, _ lo: CGFloat, _ hi: CGFloat) -> CGFloat { min(max(v, lo), hi) }
func weich(_ t: CGFloat) -> CGFloat { let x = klemm(t, 0, 1); return x * x * (3 - 2 * x) }

extension Pose {
    /// Schrittlänge (halber Weg einer Pfote am Boden) und Bodenanteil: daraus folgt der Weg pro Zyklus,
    /// damit die Pfoten beim Laufen nicht rutschen.
    static let schrittGehen: CGFloat = 9, bodenGehen: CGFloat = 0.62
    static let schrittRennen: CGFloat = 16, bodenRennen: CGFloat = 0.42
    static var wegProZyklusGehen: CGFloat { 2 * schrittGehen / bodenGehen }
    static var wegProZyklusRennen: CGFloat { 2 * schrittRennen / bodenRennen }

    private static func pfote(_ phase: CGFloat, _ s: CGFloat, _ boden: CGFloat, _ hub: CGFloat) -> (CGFloat, CGFloat) {
        let p = phase - floor(phase)
        if p < boden { return (s - 2 * s * p / boden, 0) }
        let q = (p - boden) / (1 - boden)
        return (-s + 2 * s * weich(q), sin(q * .pi) * hub)
    }

    static func stehen(_ t: Double) -> Pose {
        var p = Pose()
        p.t3X += welle(t, 0.35) * 5; p.t2X += welle(t, 0.35, -0.1) * 2
        p.headY += welle(t, 0.3) * 0.5
        return p
    }

    static func gehen(_ phase: CGFloat, _ t: Double) -> Pose {
        var p = Pose()
        let s = schrittGehen, b = bodenGehen
        let nb = pfote(phase, s, b, 6), nf = pfote(phase + 0.75, s, b, 6)
        let fb = pfote(phase + 0.5, s, b, 6), ff = pfote(phase + 0.25, s, b, 6)
        p.nbX = -22 + nb.0; p.nbY += nb.1; p.nfX = 11 + nf.0; p.nfY += nf.1
        p.fbX = -16 + fb.0; p.fbY += fb.1; p.ffX = 17 + ff.0; p.ffY += ff.1
        let w = sin(phase * 4 * .pi)
        p.rearY += w * 0.9; p.chestY -= w * 0.9; p.headY += 1 - w * 0.8
        p.headX += 1 + cos(phase * 4 * .pi) * 0.8
        p.t2X += sin(phase * 2 * .pi) * 3; p.t3X += sin(phase * 2 * .pi - 0.8) * 6
        return p
    }

    static func rennen(_ phase: CGFloat, _ t: Double) -> Pose {
        var p = Pose()
        let s = schrittRennen, b = bodenRennen
        let nb = pfote(phase, s, b, 9), fb = pfote(phase + 0.1, s, b, 9)
        let nf = pfote(phase + 0.5, s, b, 9), ff = pfote(phase + 0.6, s, b, 9)
        p.nbX = -22 + nb.0; p.nbY += nb.1; p.fbX = -17 + fb.0; p.fbY += fb.1
        p.nfX = 13 + nf.0; p.nfY += nf.1; p.ffX = 18 + ff.0; p.ffY += ff.1
        let w = sin(phase * 2 * .pi)
        p.rearX -= 2 - w * 2; p.chestX += 3 + w * 2
        p.rearY += 1 + w * 3; p.chestY += 1 - w * 3
        p.headX += 7 + w * 2; p.headY -= 3 + w * 1.5; p.headTilt = -0.06
        p.t0Y += 2; p.t1X = -44; p.t1Y = 38; p.t2X = -54; p.t2Y = 42; p.t3X = -60; p.t3Y = 46 + w * 4
        p.earBack = 0.35; p.pupil = 0.8
        return p
    }

    static func sitzen(_ t: Double) -> Pose {
        var p = Pose()
        let a = welle(t, 0.28) * 0.5
        p.rearX = -9; p.rearY = 17; p.rearR = 17
        p.chestX = 5; p.chestY = 30 + a * 0.6; p.chestR = 13 + a * 0.4
        p.headX = 9; p.headY = 53 + a
        p.nfHX = 8; p.nfHY = 26; p.nfX = 9; p.nfY = 5
        p.ffHX = 13; p.ffHY = 26; p.ffX = 18; p.ffY = 5.5
        p.nbHX = -8; p.nbHY = 9; p.nbX = -2; p.nbY = 5
        p.fbHX = -4; p.fbHY = 9; p.fbX = 4; p.fbY = 6
        p.hauX = -9; p.hauY = 14.5; p.hauR = 12.5
        p.t0X = -22; p.t0Y = 9
        let w = welle(t, 0.22) * 4
        p.t1X = -36; p.t1Y = 2; p.t2X = -46; p.t2Y = 14 + w * 0.5; p.t3X = -39 + w; p.t3Y = 27 + w * 0.3
        return p
    }

    static func liegen(_ t: Double) -> Pose {
        var p = Pose()
        let a = welle(t, 0.22) * 0.6
        p.rearX = -14; p.rearY = 16.5 + a * 0.4; p.rearR = 16.5 + a * 0.4
        p.chestX = 9; p.chestY = 15.5; p.chestR = 14.5
        p.headX = 19; p.headY = 33 + a; p.eyeOpen = 0.62; p.pupil = 0.3
        p.nfHX = 12; p.nfHY = 9; p.nfX = 23; p.nfY = 5
        p.ffHX = 16; p.ffHY = 9; p.ffX = 30; p.ffY = 5.5
        p.nbHX = -14; p.nbHY = 8; p.nbX = -4; p.nbY = 5
        p.fbHX = -8; p.fbHY = 9; p.fbX = -4; p.fbY = 6
        p.hauX = -14; p.hauY = 14; p.hauR = 12
        p.t0X = -28; p.t0Y = 9; p.t1X = -42; p.t1Y = 3; p.t2X = -50; p.t2Y = 6; p.t3X = -56; p.t3Y = 13 + welle(t, 0.15) * 4
        return p
    }

    static func schlafen(_ t: Double) -> Pose {
        var p = liegen(t)
        let a = welle(t, 0.2)
        p.rearR = 16.5 + a * 0.8; p.rearY = 16.5 + a * 0.8
        p.chestX = 6; p.chestY = 14; p.chestR = 13.5 + a * 0.3
        p.headX = 19; p.headY = 20.5 + a * 0.4; p.headTilt = -0.14; p.eyeOpen = 0
        p.nfHX = 8; p.nfHY = 7; p.nfX = 10; p.nfY = 6; p.ffHX = 12; p.ffHY = 8; p.ffX = 34; p.ffY = 5.5
        p.nbX = -8; p.fbX = -8
        p.t0X = -28; p.t0Y = 10; p.t1X = -36; p.t1Y = 1; p.t2X = -14; p.t2Y = 3; p.t3X = 0; p.t3Y = 7
        p.tailFront = 1
        return p
    }

    static func putzen(_ t: Double) -> Pose {
        var p = sitzen(t)
        let w = welle(t, 1.5)
        p.nfHX = 12; p.nfHY = 30; p.nfX = 23 + w * 1.5; p.nfY = 43 + w * 3.5
        p.headX = 9; p.headY = 52 - w * 1.2; p.headTilt = -0.2 - w * 0.05
        p.eyeOpen = 0; p.tongue = max(0, -w); p.pawFront = 1
        return p
    }

    /// Pfote nach etwas ausstrecken (Richtung ziel, in Katzen-Einheiten)
    static func pfoteln(_ t: Double, _ zx: CGFloat, _ zy: CGFloat) -> Pose {
        var p = sitzen(t)
        let hx: CGFloat = 13, hy: CGFloat = 31
        var dx = zx - hx, dy = zy - hy
        let l = max(1, hypot(dx, dy)); dx /= l; dy /= l
        let schlag = 0.72 + 0.28 * welle(t, 2.4)
        let r = min(l, 33) * schlag
        p.nfHX = hx; p.nfHY = hy; p.nfX = hx + dx * r; p.nfY = max(6, hy + dy * r)
        p.pawFront = 1; p.pupil = 1; p.eyeOpen = 1.08; p.headX += dx * 2; p.headY += dy * 1.5
        p.t3X += welle(t, 1.2) * 5
        return p
    }

    static func strecken(_ t: Double, _ f: CGFloat) -> Pose {
        var p = Pose()
        p.rearX = -18; p.rearY = 33; p.rearR = 14; p.chestX = 10; p.chestY = 17; p.chestR = 12.5
        p.headX = 25; p.headY = 29; p.headTilt = 0.1
        p.nfHX = 14; p.nfHY = 13; p.nfX = 36; p.nfY = 5; p.ffHX = 18; p.ffHY = 13; p.ffX = 43; p.ffY = 5.5
        p.nbX = -21; p.fbX = -13; p.nbHY = 26; p.fbHY = 26
        p.t0X = -29; p.t0Y = 40; p.t1X = -38; p.t1Y = 48; p.t2X = -34; p.t2Y = 62; p.t3X = -42 + welle(t, 1.5) * 2; p.t3Y = 72
        p.eyeOpen = 0; p.mouth = sin(klemm(f, 0, 1) * .pi); p.earBack = p.mouth * 0.6
        return p
    }

    static func getragen(_ t: Double) -> Pose {
        var p = Pose()
        let w = welle(t, 0.9)
        p.rearX = -2; p.rearY = 22; p.rearR = 14.5; p.chestX = 0; p.chestY = 43; p.chestR = 11.5
        p.headX = 1; p.headY = 64
        p.nfHX = 6; p.nfHY = 42; p.nfX = 13; p.nfY = 30 + w; p.ffHX = -5; p.ffHY = 42; p.ffX = -13; p.ffY = 31 - w
        p.nbHX = 5; p.nbHY = 16; p.nbX = 9 + w; p.nbY = 1; p.fbHX = -8; p.fbHY = 16; p.fbX = -12 + w; p.fbY = 2
        p.t0X = -8; p.t0Y = 12; p.t1X = -20; p.t1Y = 0; p.t2X = -30; p.t2Y = 6; p.t3X = -29 + w * 3; p.t3Y = 18
        p.pupil = 0.9; p.eyeOpen = 1.05
        return p
    }

    static func fallen(_ t: Double) -> Pose {
        var p = Pose()
        let w = welle(t, 5)
        p.rearY = 29; p.chestY = 31; p.headX = 21; p.headY = 49
        p.nfX = 27; p.nfY = 14 + w; p.ffX = 33; p.ffY = 20 - w; p.nbX = -38; p.nbY = 14 - w; p.fbX = -31; p.fbY = 9 + w
        p.t0Y = 36; p.t1X = -38; p.t1Y = 46; p.t2X = -36; p.t2Y = 60; p.t3X = -30 + w; p.t3Y = 74
        p.pupil = 1; p.eyeOpen = 1.12; p.earBack = 0.5; p.mouth = 0.25
        return p
    }

    static func landen(_ f: CGFloat, _ wucht: CGFloat) -> Pose {
        var p = Pose()
        p.squash = 1 - 0.34 * wucht * cos(klemm(f, 0, 1) * 1.5 * .pi) * (1 - f)
        p.nfX = 14; p.ffX = 21; p.nbX = -28; p.fbX = -20
        p.headY -= 3 * (1 - f); p.earBack = 0.5 * (1 - f); p.eyeOpen = 0.4 + 0.6 * f
        return p
    }
}
