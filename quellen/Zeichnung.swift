import AppKit

enum Bein { case vornNah, vornFern, hintenNah, hintenFern }

/// Eigenes Fellmuster für Katzen, die sich nicht mit den eingebauten Farben beschreiben lassen.
/// Alle Funktionen malen nur; beschnitten ist vorher schon.
protocol Muster {
    var linie: CGColor { get }       // Mund und geschlossene Augen
    var ohr: CGColor { get }
    var ohrInnen: CGColor { get }
    /// Ursprung im Hinterteil, x entlang der Wirbelsäule
    func rumpf(_ c: CGContext)
    /// Mittelpunkt und Radius der Brust
    func brust(_ c: CGContext, _ x: CGFloat, _ y: CGFloat, _ r: CGFloat)
    /// Ursprung in der Kopfmitte; g und v verschieben das Gesicht mit dem Blick
    func kopf(_ c: CGContext, _ g: CGFloat, _ v: CGFloat)
    /// hx/hy = Hüfte, x/y = Pfote
    func bein(_ c: CGContext, _ b: Bein, _ hx: CGFloat, _ hy: CGFloat, _ x: CGFloat, _ y: CGFloat)
    func pfote(_ b: Bein) -> CGColor
    func zehen(_ c: CGContext, _ b: Bein, _ r: CGRect)
    /// linie(von, bis) legt ein Stück Schwanz in den Pfad, 0 = Ansatz, 1 = Spitze
    func schwanz(_ c: CGContext, _ linie: (CGFloat, CGFloat) -> Void)
}

struct Fell {
    let name: String, kennung: String
    let fell, schatten, streifen, hell, kontur, iris, nase, spitze: CGColor
    var getigert = false, dreifarbig = false, siam = false
    var muster: Muster? = nil

    static func f(_ hex: UInt32, _ a: CGFloat = 1) -> CGColor {
        CGColor(srgbRed: CGFloat(hex >> 16 & 255) / 255, green: CGFloat(hex >> 8 & 255) / 255, blue: CGFloat(hex & 255) / 255, alpha: a)
    }
    static let alle: [Fell] = [
        Fell(name: "Rot getigert", kennung: "rot", fell: f(0xF4A64F), schatten: f(0xDB8733), streifen: f(0xCF7426), hell: f(0xFFF3E1),
             kontur: f(0x4B2B18), iris: f(0xA4D45F), nase: f(0xEB8A8C), spitze: f(0xFFF3E1), getigert: true),
        Fell(name: "Grau getigert", kennung: "grau", fell: f(0xAEB5C0), schatten: f(0x8A93A1), streifen: f(0x6F7887), hell: f(0xF6F7FA),
             kontur: f(0x2E323B), iris: f(0xF3C64B), nase: f(0xE59AA0), spitze: f(0x6F7887), getigert: true),
        Fell(name: "Schwarz-weiß", kennung: "schwarz", fell: f(0x44444F), schatten: f(0x32323B), streifen: f(0x32323B), hell: f(0xFFFFFF),
             kontur: f(0x17171C), iris: f(0xFFD755), nase: f(0xE9949B), spitze: f(0xFFFFFF)),
        Fell(name: "Dreifarbig", kennung: "bunt", fell: f(0xFCF7EF), schatten: f(0xE3D8C9), streifen: f(0xEE9C45), hell: f(0xFFFFFF),
             kontur: f(0x43302A), iris: f(0x9FD06A), nase: f(0xEB8A8C), spitze: f(0x4A423F), dreifarbig: true),
        Fell(name: "Siam", kennung: "siam", fell: f(0xF6E8D3), schatten: f(0xE0CBAD), streifen: f(0x735141), hell: f(0xFBF2E4),
             kontur: f(0x3D2A22), iris: f(0x72BDF0), nase: f(0xB57A74), spitze: f(0x735141), siam: true),
    ] + eigeneFelle
}

struct Teilchen {
    enum Art { case herz, zett, stern }
    var art: Art, x: CGFloat, y: CGFloat, vx: CGFloat, vy: CGFloat, alter: CGFloat = 0, dauer: CGFloat, groesse: CGFloat, phase: CGFloat
}

/// Zeichnet die Katze in den aktuellen Kontext. Ursprung = Boden zwischen den Pfoten.
struct Zeichner {
    let c: CGContext
    let f: Fell
    static let kontur: CGFloat = 2.1
    static let nacken = CGPoint(x: 0, y: 58)

    func katze(_ p: Pose, blick: CGFloat, hoehe: CGFloat = 0) {
        // Bodenschatten, wird mit der Höhe kleiner und blasser
        let s = klemm(1 - hoehe / 160, 0, 1)
        if s > 0.02 {
            c.setFillColor(CGColor(gray: 0, alpha: 0.2 * s))
            let mitte = (p.rearX + p.chestX) / 2 * (blick < 0 ? -1 : 1), b = (abs(p.chestX - p.rearX) + 48) * (0.6 + 0.4 * s)
            c.fillEllipse(in: CGRect(x: mitte - b / 2, y: -3 - hoehe, width: b, height: 6.5))
        }
        c.saveGState()
        c.scaleBy(x: abs(blick) < 0.25 ? (blick < 0 ? -0.25 : 0.25) : blick, y: 1)
        if p.rot != 0 {
            c.translateBy(x: Self.nacken.x, y: Self.nacken.y); c.rotate(by: p.rot * (blick < 0 ? -1 : 1)); c.translateBy(x: -Self.nacken.x, y: -Self.nacken.y)
        }
        if p.squash != 1 { c.scaleBy(x: 1 + (1 - p.squash) * 0.6, y: p.squash) }
        c.setLineCap(.round); c.setLineJoin(.round)

        if p.tailFront < 0.5 { schwanz(p) }
        bein(p.fbHX, p.fbHY, p.fbX, p.fbY, .hintenFern)
        bein(p.ffHX, p.ffHY, p.ffX, p.ffY, .vornFern)
        rumpf(p)
        if p.tailFront >= 0.5 { schwanz(p) }
        kopf(p)
        if p.pawFront >= 0.5 { bein(p.nfHX, p.nfHY, p.nfX, p.nfY, .vornNah) }
        c.restoreGState()
    }

    // MARK: Beine
    private func beinPfad(_ hx: CGFloat, _ hy: CGFloat, _ x: CGFloat, _ y: CGFloat) -> CGPath {
        let m = CGMutablePath()
        m.move(to: CGPoint(x: hx, y: hy)); m.addLine(to: CGPoint(x: x, y: y + 1)); return m
    }
    private func pfotenRechteck(_ x: CGFloat, _ y: CGFloat) -> CGRect { CGRect(x: x - 5.4, y: y - 4.6, width: 13, height: 9.4) }

    private func bein(_ hx: CGFloat, _ hy: CGFloat, _ x: CGFloat, _ y: CGFloat, _ b: Bein) {
        beinKontur(hx, hy, x, y); beinFuellung(hx, hy, x, y, b)
    }
    private func beinKontur(_ hx: CGFloat, _ hy: CGFloat, _ x: CGFloat, _ y: CGFloat) {
        let k = Self.kontur
        c.setStrokeColor(f.kontur); c.setFillColor(f.kontur)
        c.setLineWidth(10 + 2 * k); c.addPath(beinPfad(hx, hy, x, y)); c.strokePath()
        c.fillEllipse(in: pfotenRechteck(x, y).insetBy(dx: -k, dy: -k))
    }
    private func beinFuellung(_ hx: CGFloat, _ hy: CGFloat, _ x: CGFloat, _ y: CGFloat, _ b: Bein) {
        let fern = b == .vornFern || b == .hintenFern
        c.setStrokeColor(fern ? f.schatten : f.fell)
        c.setLineWidth(10); c.addPath(beinPfad(hx, hy, x, y)); c.strokePath()
        f.muster?.bein(c, b, hx, hy, x, y)
        c.setFillColor(f.muster?.pfote(b) ?? (f.siam ? f.streifen : f.hell))
        c.fillEllipse(in: pfotenRechteck(x, y))
        f.muster?.zehen(c, b, pfotenRechteck(x, y))
        if fern { c.setFillColor(CGColor(gray: 0, alpha: 0.1)); c.fillEllipse(in: pfotenRechteck(x, y)) }
    }

    // MARK: Rumpf
    /// Hülle um zwei Kreise
    private func huelle(_ p: Pose) -> CGPath {
        let a = CGPoint(x: p.rearX, y: p.rearY), b = CGPoint(x: p.chestX, y: p.chestY)
        let d = max(0.001, hypot(b.x - a.x, b.y - a.y)), w = atan2(b.y - a.y, b.x - a.x)
        let m = CGMutablePath()
        if d <= abs(p.rearR - p.chestR) {
            let g = p.rearR > p.chestR ? (a, p.rearR) : (b, p.chestR)
            m.addEllipse(in: CGRect(x: g.0.x - g.1, y: g.0.y - g.1, width: 2 * g.1, height: 2 * g.1)); return m
        }
        let o = acos((p.rearR - p.chestR) / d)
        m.addArc(center: a, radius: p.rearR, startAngle: w + o, endAngle: w - o + 2 * .pi, clockwise: false)
        m.addArc(center: b, radius: p.chestR, startAngle: w - o, endAngle: w + o, clockwise: false)
        m.closeSubpath(); return m
    }

    private func rumpf(_ p: Pose) {
        let h = huelle(p), vorn = p.pawFront < 0.5
        c.setStrokeColor(f.kontur); c.setLineWidth(2 * Self.kontur); c.addPath(h); c.strokePath()
        beinKontur(p.nbHX, p.nbHY, p.nbX, p.nbY)
        if vorn { beinKontur(p.nfHX, p.nfHY, p.nfX, p.nfY) }
        c.setFillColor(f.fell); c.addPath(h); c.fillPath()

        // Zeichnung auf dem Fell, auf die Hülle beschnitten
        c.saveGState(); c.addPath(h); c.clip()
        let w = atan2(p.chestY - p.rearY, p.chestX - p.rearX), d = hypot(p.chestX - p.rearX, p.chestY - p.rearY)
        if f.muster == nil {
            c.setFillColor(f.hell)   // Brustlatz
            c.fillEllipse(in: CGRect(x: p.chestX + p.chestR * 0.15, y: p.chestY - p.chestR * 1.0, width: p.chestR * 1.5, height: p.chestR * 1.7))
        }
        c.saveGState(); c.translateBy(x: p.rearX, y: p.rearY); c.rotate(by: w)
        f.muster?.rumpf(c)
        if f.getigert {
            c.setStrokeColor(f.streifen); c.setLineWidth(3.6)
            for (i, u) in [-0.42, 0.02, 0.42, 0.82].enumerated() {
                let x = CGFloat(u) * max(d, 16), r = p.rearR + (p.chestR - p.rearR) * klemm(CGFloat(u), 0, 1)
                c.move(to: CGPoint(x: x - 1, y: r + 2)); c.addQuadCurve(to: CGPoint(x: x + 1, y: r * (i % 2 == 0 ? 0.35 : 0.2)), control: CGPoint(x: x - 4, y: r * 0.6))
            }
            c.strokePath()
        }
        if f.dreifarbig {
            c.setFillColor(f.streifen); c.fillEllipse(in: CGRect(x: -20, y: -1, width: 25, height: 22))
            c.setFillColor(f.spitze); c.fillEllipse(in: CGRect(x: d * 0.45, y: 3, width: 17, height: 16))
        }
        c.restoreGState()
        f.muster?.brust(c, p.chestX, p.chestY, p.chestR)
        c.restoreGState()

        beinFuellung(p.nbHX, p.nbHY, p.nbX, p.nbY, .hintenNah)
        if p.hauR > 1 {   // Oberschenkel mit feiner Kante
            let r = CGRect(x: p.hauX - p.hauR, y: p.hauY - p.hauR, width: 2 * p.hauR, height: 2 * p.hauR)
            c.saveGState(); c.addPath(h); c.clip()
            c.setFillColor(f.dreifarbig ? f.streifen : f.fell); c.fillEllipse(in: r)
            if let m = f.muster { c.addEllipse(in: r); c.clip(); c.translateBy(x: p.hauX - 14, y: p.hauY); m.rumpf(c) }
            c.restoreGState()
            c.setStrokeColor(f.muster != nil ? f.kontur : f.schatten); c.setLineWidth(1.8)
            c.addArc(center: CGPoint(x: p.hauX, y: p.hauY), radius: p.hauR - 0.6, startAngle: -0.5, endAngle: 2.0, clockwise: false); c.strokePath()
        }
        if vorn { beinFuellung(p.nfHX, p.nfHY, p.nfX, p.nfY, .vornNah) }
    }

    // MARK: Schwanz
    private func schwanz(_ p: Pose) {
        func pt(_ t: CGFloat) -> CGPoint {
            let u = 1 - t, a = u * u * u, b = 3 * u * u * t, d = 3 * u * t * t, e = t * t * t
            return CGPoint(x: a * p.t0X + b * p.t1X + d * p.t2X + e * p.t3X, y: a * p.t0Y + b * p.t1Y + d * p.t2Y + e * p.t3Y)
        }
        func linie(_ von: CGFloat, _ bis: CGFloat) {
            c.move(to: pt(von)); for i in 1...16 { c.addLine(to: pt(von + (bis - von) * CGFloat(i) / 16)) }
        }
        c.setStrokeColor(f.kontur); c.setLineWidth(8.6 + 2 * Self.kontur); linie(0, 1); c.strokePath()
        c.setStrokeColor(f.siam ? f.streifen : f.fell); c.setLineWidth(8.6); linie(0, 1); c.strokePath()
        if f.getigert {
            c.setLineCap(.butt); c.setStrokeColor(f.streifen)
            for t in [0.3, 0.5, 0.7] as [CGFloat] { linie(t, t + 0.07) }
            c.strokePath(); c.setLineCap(.round)
        }
        if let m = f.muster { c.setLineCap(.butt); m.schwanz(c, linie); c.setLineCap(.round); c.setLineWidth(8.6) }
        c.setStrokeColor(f.spitze); linie(0.88, 1); c.strokePath()
    }

    // MARK: Kopf
    private func kopfPfad() -> CGPath {
        let m = CGMutablePath()
        m.move(to: CGPoint(x: 0, y: 19))
        m.addCurve(to: CGPoint(x: 24, y: -3), control1: CGPoint(x: 14, y: 19), control2: CGPoint(x: 24, y: 9))
        m.addCurve(to: CGPoint(x: 0, y: -18), control1: CGPoint(x: 24, y: -13), control2: CGPoint(x: 12, y: -18))
        m.addCurve(to: CGPoint(x: -24, y: -3), control1: CGPoint(x: -12, y: -18), control2: CGPoint(x: -24, y: -13))
        m.addCurve(to: CGPoint(x: 0, y: 19), control1: CGPoint(x: -24, y: 9), control2: CGPoint(x: -14, y: 19))
        m.closeSubpath(); return m
    }
    private func ohr(_ s: CGFloat, _ zurueck: CGFloat, innen: Bool) -> CGPath {
        let tx = s * (17.5 + 7 * zurueck), ty = 30 - 11 * zurueck
        let ax = s * 21.5, ay: CGFloat = 6, bx = s * 4.5, by: CGFloat = 17
        let mx = (ax + bx) / 2 * 0.98, my = (ay + by) / 2
        let k: CGFloat = innen ? 0.56 : 1
        func q(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: mx + (x - mx) * k, y: my + (y - my) * k + (innen ? 1.5 : 0)) }
        let m = CGMutablePath()
        m.move(to: q(ax, ay)); m.addQuadCurve(to: q(tx + s * 1, ty - 1.5), control: q(s * (22.5 + 3 * zurueck), 18 - 3 * zurueck))
        m.addQuadCurve(to: q(tx - s * 2, ty - 0.8), control: q(tx, ty + 1.2))
        m.addQuadCurve(to: q(bx, by), control: q(s * 11, 25 - 5 * zurueck))
        m.closeSubpath(); return m
    }

    private func kopf(_ p: Pose) {
        c.saveGState(); defer { c.restoreGState() }
        c.translateBy(x: p.headX, y: p.headY); c.rotate(by: p.headTilt)
        let k = kopfPfad(), ol = ohr(-1, p.earBack, innen: false), or = ohr(1, p.earBack, innen: false)
        c.setStrokeColor(f.kontur); c.setLineWidth(2 * Self.kontur)
        for x in [k, ol, or] { c.addPath(x) }; c.strokePath()
        c.setFillColor(f.muster?.ohr ?? (f.siam || f.dreifarbig ? f.streifen : f.fell)); c.addPath(ol); c.fillPath()
        c.setFillColor(f.muster?.ohr ?? (f.siam ? f.streifen : f.dreifarbig ? f.spitze : f.fell)); c.addPath(or); c.fillPath()
        c.setFillColor(f.muster?.ohrInnen ?? f.nase.copy(alpha: 0.75)!); c.addPath(ohr(-1, p.earBack, innen: true)); c.addPath(ohr(1, p.earBack, innen: true)); c.fillPath()
        c.setFillColor(f.fell); c.addPath(k); c.fillPath()

        let g = 2.5 + klemm(p.lookX, -1, 1) * 1.6, v = klemm(p.lookY, -1, 1) * 1.3   // Gesicht folgt dem Blick ein wenig
        c.saveGState(); c.addPath(k); c.clip()
        if f.getigert {
            c.setStrokeColor(f.streifen); c.setLineWidth(3.2)
            for (x, l) in [(-6.5, 8.0), (0, 10.5), (6.5, 8.0)] as [(CGFloat, CGFloat)] { c.move(to: CGPoint(x: g * 0.6 + x, y: 21)); c.addLine(to: CGPoint(x: g * 0.6 + x * 0.8, y: 20 - l)) }
            for s in [-1, 1] as [CGFloat] { for y in [-2, -7.5] as [CGFloat] { c.move(to: CGPoint(x: s * 26, y: y)); c.addLine(to: CGPoint(x: s * 20, y: y - 0.8)) } }
            c.strokePath()
        }
        if f.dreifarbig {
            c.setFillColor(f.streifen); c.fillEllipse(in: CGRect(x: -31, y: -3, width: 27, height: 30))
            c.setFillColor(f.spitze); c.fillEllipse(in: CGRect(x: 8, y: 3, width: 25, height: 24))
        }
        if let m = f.muster { m.kopf(c, g, v) }
        else if f.siam { c.setFillColor(f.streifen.copy(alpha: 0.85)!); c.fillEllipse(in: CGRect(x: g - 11, y: v - 17, width: 22, height: 19)) }
        else { c.setFillColor(f.hell); c.fillEllipse(in: CGRect(x: g - 11, y: v - 21, width: 22, height: 18)); c.fillEllipse(in: CGRect(x: g - 3.4, y: v - 9, width: 6.8, height: 13)) }
        if p.blush > 0.02 {
            c.setFillColor(Fell.f(0xFF7A8A, 0.45 * klemm(p.blush, 0, 1)))
            for s in [-1, 1] as [CGFloat] { c.fillEllipse(in: CGRect(x: g + s * 16 - 4.5, y: v - 10.5, width: 9, height: 5.5)) }
        }
        c.restoreGState()

        for s in [-1, 1] as [CGFloat] { auge(p, CGPoint(x: g + s * 10.2, y: v + 0.5)) }

        // Schnauze
        c.setStrokeColor(f.muster?.linie ?? (f.siam ? Fell.f(0x2A1B15) : f.kontur)); c.setLineWidth(1.5)
        let my = v - 9.6
        if p.mouth > 0.06 {
            let mh = 9 * p.mouth, mb = 4 + 4.5 * p.mouth, r = CGRect(x: g - mb / 2, y: my - mh + 0.5, width: mb, height: mh)
            c.setFillColor(Fell.f(0x7A2B33)); c.addEllipse(in: r); c.drawPath(using: .fillStroke)
            if p.mouth > 0.4 { c.setFillColor(Fell.f(0xF2949B)); c.fillEllipse(in: CGRect(x: g - mb * 0.3, y: my - mh + 1.2, width: mb * 0.6, height: mh * 0.42)) }
        } else {
            if p.tongue > 0.1 { c.setFillColor(Fell.f(0xF2838D)); c.fillEllipse(in: CGRect(x: g - 2, y: my - 1.5 - 4.2 * p.tongue, width: 4, height: 5)) }
            c.move(to: CGPoint(x: g - 5, y: my - 0.6)); c.addQuadCurve(to: CGPoint(x: g, y: my + 0.6), control: CGPoint(x: g - 2.2, y: my - 3.4))
            c.addQuadCurve(to: CGPoint(x: g + 5, y: my - 0.6), control: CGPoint(x: g + 2.2, y: my - 3.4)); c.strokePath()
        }
        c.setFillColor(f.nase); c.move(to: CGPoint(x: g - 2.7, y: v - 5.4)); c.addQuadCurve(to: CGPoint(x: g + 2.7, y: v - 5.4), control: CGPoint(x: g, y: v - 4.2))
        c.addQuadCurve(to: CGPoint(x: g - 2.7, y: v - 5.4), control: CGPoint(x: g, y: v - 11.5)); c.fillPath()

        // Schnurrhaare: dunkel mit hellem Saum, damit sie auf jedem Hintergrund stehen
        for (farbe, b) in [(f.muster != nil ? f.kontur.copy(alpha: 0.5)! : CGColor(gray: 1, alpha: 0.55), 1.9), (f.muster != nil ? CGColor(gray: 1, alpha: 1) : f.kontur.copy(alpha: 0.8)!, 0.9)] as [(CGColor, CGFloat)] {
            c.setStrokeColor(farbe); c.setLineWidth(b)
            for s in [-1, 1] as [CGFloat] {
                c.move(to: CGPoint(x: g + s * 15, y: v - 7)); c.addQuadCurve(to: CGPoint(x: g * 0.4 + s * 31, y: v - 5), control: CGPoint(x: s * 22, y: v - 5))
                c.move(to: CGPoint(x: g + s * 14.5, y: v - 9.6)); c.addQuadCurve(to: CGPoint(x: g * 0.4 + s * 30, y: v - 11.5), control: CGPoint(x: s * 22, y: v - 9.5))
            }
            c.strokePath()
        }
    }

    private func auge(_ p: Pose, _ m: CGPoint) {
        let linie = f.muster?.linie ?? (f.siam ? Fell.f(0x2A1B15) : f.kennung == "schwarz" ? Fell.f(0xE8E8F0) : f.dreifarbig && m.x > 5 ? Fell.f(0x2A2220) : f.kontur)
        if p.happy > 0.5 || p.eyeOpen < 0.16 {
            // glücklich = Bogen nach oben, schlafend = Bogen nach unten
            let h: CGFloat = p.happy > 0.5 ? 4.2 : -3.6
            c.setStrokeColor(linie); c.setLineWidth(2.1)
            c.move(to: CGPoint(x: m.x - 4.8, y: m.y - h * 0.4)); c.addQuadCurve(to: CGPoint(x: m.x + 4.8, y: m.y - h * 0.4), control: CGPoint(x: m.x, y: m.y + h * 1.3)); c.strokePath()
            return
        }
        let rx: CGFloat = 5.6, ry = 6.6 * p.eyeOpen, r = CGRect(x: m.x - rx, y: m.y - ry, width: 2 * rx, height: 2 * ry)
        c.setFillColor(f.kontur); c.fillEllipse(in: r.insetBy(dx: -1.4, dy: -1.4))
        c.saveGState(); c.addEllipse(in: r); c.clip()
        c.setFillColor(f.iris); c.fill(r)
        c.setFillColor(CGColor(gray: 1, alpha: 0.25)); c.fillEllipse(in: CGRect(x: m.x - 4.5, y: m.y - 7.5, width: 9, height: 7))
        let pb = 2.3 + 2.3 * klemm(p.pupil, 0, 1), px = m.x + klemm(p.lookX, -1, 1) * (rx - pb * 0.75) * 0.8, py = m.y + klemm(p.lookY, -1, 1) * 1.9
        c.setFillColor(Fell.f(0x17120F)); c.fillEllipse(in: CGRect(x: px - pb, y: py - 5.3, width: 2 * pb, height: 10.6))
        c.setFillColor(CGColor(gray: 1, alpha: 0.95))
        c.fillEllipse(in: CGRect(x: px - 0.2, y: py + 0.8, width: 3.2, height: 3.2)); c.fillEllipse(in: CGRect(x: px - 2.4, y: py - 3, width: 1.6, height: 1.6))
        c.restoreGState()
    }

    // MARK: Herzchen, Zzz, Sternchen
    func teilchen(_ t: Teilchen) {
        let u = t.alter / t.dauer, a = u < 0.15 ? u / 0.15 : 1 - weich((u - 0.55) / 0.45), g = t.groesse * (0.6 + 0.4 * weich(u * 4))
        c.saveGState(); defer { c.restoreGState() }
        c.translateBy(x: t.x + sin(t.alter * 2.6 + t.phase) * 3, y: t.y); c.scaleBy(x: g, y: g); c.setAlpha(klemm(a, 0, 1))
        c.setLineJoin(.round); c.setLineCap(.round)
        switch t.art {
        case .herz:
            c.move(to: CGPoint(x: 0, y: -5))
            c.addCurve(to: CGPoint(x: 0, y: 3), control1: CGPoint(x: -10, y: 1), control2: CGPoint(x: -5, y: 8.5))
            c.addCurve(to: CGPoint(x: 0, y: -5), control1: CGPoint(x: 5, y: 8.5), control2: CGPoint(x: 10, y: 1)); c.closePath()
            c.setFillColor(Fell.f(0xFF5C77)); c.setStrokeColor(CGColor(gray: 1, alpha: 0.95)); c.setLineWidth(1.6); c.drawPath(using: .fillStroke)
        case .zett, .stern:
            let m = CGMutablePath()
            if t.art == .zett { m.addLines(between: [CGPoint(x: -3, y: 3.5), CGPoint(x: 3, y: 3.5), CGPoint(x: -3, y: -3.5), CGPoint(x: 3, y: -3.5)]) }
            else { for i in 0..<4 { let w = CGFloat(i) * .pi / 4; m.move(to: CGPoint(x: -cos(w) * 4, y: -sin(w) * 4)); m.addLine(to: CGPoint(x: cos(w) * 4, y: sin(w) * 4)) } }
            c.setStrokeColor(Fell.f(0x33405C)); c.setLineWidth(4.2); c.addPath(m); c.strokePath()
            c.setStrokeColor(t.art == .zett ? CGColor(gray: 1, alpha: 1) : Fell.f(0xFFD755)); c.setLineWidth(1.9); c.addPath(m); c.strokePath()
        }
    }
}
