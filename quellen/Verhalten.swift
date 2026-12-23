import Foundation

/// Was die Katze von ihrer Umgebung mitbekommt. Bildschirmpunkte, Ursprung unten links.
struct Welt {
    var boden: CGFloat = 0, links: CGFloat = 0, rechts: CGFloat = 1000
    var maus = CGPoint.zero
    var ruhe: Double = 0      // Sekunden seit der letzten Eingabe am Mac
    var stunde = 12
}

/// Verhalten und Physik, ohne jede Fenster-Technik (läuft deshalb auch im Test ohne Bildschirm).
final class Katze {
    enum Zustand: String, CaseIterable { case sitzen, gehen, rennen, liegen, schlafen, putzen, pfoteln, strecken, getragen, fallen, landen }

    var x: CGFloat = 0, y: CGFloat = 0, vx: CGFloat = 0, vy: CGFloat = 0
    var g: CGFloat = 1.1                       // Bildschirmpunkte pro Katzen-Einheit
    private(set) var zustand = Zustand.fallen
    private(set) var pose = Pose.fallen(0)
    private(set) var blick: CGFloat = 1        // geglättet, -1 … 1
    private(set) var teilchen: [Teilchen] = []
    private(set) var glueck: CGFloat = 0
    var zufall: () -> Double = { Double.random(in: 0..<1) }

    private var richtung: CGFloat = 1
    private var t = 0.0, tz = 0.0, dauer = 1.0      // Gesamtzeit, Zeit im Zustand, geplante Dauer
    private var alt = Pose.fallen(0), blende = 1.0, blendDauer = 0.3
    private var phase: CGFloat = 0, tempo: CGFloat = 0, ziel: CGFloat = 0
    private var blinz = 2.0, herzUhr = 0.0, zettUhr = 0.0
    private var bx: CGFloat = 0, by: CGFloat = 0, umX: CGFloat = 0, umY: CGFloat = 0, umUhr = 0.0
    private var mausAlt = CGPoint.zero, mausStill = 99.0, hinten = 0.0
    private var wucht: CGFloat = 0, pendel: CGFloat = 0, pendelV: CGFloat = 0
    private var muede = false                       // Nickerchen auf Wunsch: nicht gleich wieder aufwachen

    /// Wie oft pro Sekunde sich Neuzeichnen lohnt (spart Akku, wenn die Katze nur atmet)
    var bildrate: Double {
        switch zustand {
        case .rennen, .getragen, .fallen, .landen, .pfoteln: return 60
        case .gehen, .strecken, .putzen: return blende < 1 ? 60 : 30
        case .schlafen: return blende < 1 || glueck > 0 ? 30 : 15
        default: return blende < 1 ? 60 : mausStill < 1 ? 30 : 20
        }
    }
    var inDerLuft: Bool { zustand == .getragen || zustand == .fallen }

    // MARK: Von außen
    func setze(x: CGFloat, y: CGFloat) { self.x = x; self.y = y; vx = 0; vy = 0; wechsel(.fallen, 0.01) }
    func hochheben() { muede = false; glueck = 0; pendel = 0; pendelV = 0; wechsel(.getragen, 0.18) }
    func loslassen(vx: CGFloat, vy: CGFloat) {
        guard zustand == .getragen else { return }
        self.vx = klemm(vx, -1400, 1400); self.vy = klemm(vy, -1400, 1100)
        if abs(vx) > 60 { richtung = vx > 0 ? 1 : -1 }
        wechsel(.fallen, 0.16)
    }
    func streicheln(weg: CGFloat) {
        guard !inDerLuft else { return }
        glueck = min(1.3, glueck + weg / g / 260)
        if glueck > 0.35, zustand == .gehen || zustand == .rennen || zustand == .pfoteln || zustand == .putzen { wechsel(.sitzen, 0.3, 8) }
    }
    func anstupsen() {
        guard !inDerLuft else { return }
        if zustand == .schlafen { muede = false; aufwachen(); return }
        glueck = min(1.3, glueck + 0.7); herz()
        if zustand == .gehen || zustand == .rennen { wechsel(.sitzen, 0.3, 6) }
    }
    func komm(zu x: CGFloat) { guard !inDerLuft else { return }; muede = false; laufe(x, rennen: abs(x - self.x) > 160 * g) }
    func schlafLegen() { guard !inDerLuft else { return }; muede = true; wechsel(.liegen, 0.5, 2.5) }
    func aufwachen() { muede = false; if zustand == .schlafen || zustand == .liegen { wechsel(.strecken, 0.45, 2.0) } }

    /// Liegt der Punkt (Bildschirm) auf der Katze?
    func trifft(_ p: CGPoint) -> Bool {
        let px = (p.x - x) / g * (richtung), py = (p.y - y) / g
        func in_(_ cx: CGFloat, _ cy: CGFloat, _ r: CGFloat) -> Bool { hypot(px - cx, py - cy) < r }
        return in_(pose.headX, pose.headY + 2, 25) || in_(pose.rearX, pose.rearY, pose.rearR + 5) || in_(pose.chestX, pose.chestY, pose.chestR + 5)
            || (abs(px) < 28 && py > -2 && py < 22 && zustand != .getragen)
    }

    // MARK: Zustände
    private func wechsel(_ z: Zustand, _ blendDauer: Double, _ dauer: Double = 1) {
        alt = pose; blende = 0; self.blendDauer = blendDauer
        zustand = z; tz = 0; self.dauer = dauer; hinten = 0
        if z != .gehen && z != .rennen { tempo = 0 }
    }
    private func laufe(_ x: CGFloat, rennen: Bool) {
        ziel = x
        if abs(ziel - self.x) < 12 { wechsel(.sitzen, 0.3, 4); return }
        richtung = ziel > self.x ? 1 : -1
        let neu: Zustand = rennen ? .rennen : .gehen
        if zustand != neu { wechsel(neu, 0.28, 999) }
    }
    private func spanne(_ a: Double, _ b: Double) -> Double { a + (b - a) * zufall() }

    /// Was als Nächstes? Nachts und nach langer Pause eher schlafen.
    private func entscheide(_ w: Welt) {
        let nacht = w.stunde >= 22 || w.stunde < 7
        if w.ruhe > 120 { wechsel(.liegen, 0.6, spanne(6, 15)); return }
        let platz = w.rechts - w.links
        var los: [(Double, () -> Void)] = [
            (nacht ? 14 : 34, { let weg = CGFloat(self.spanne(120, 520)) * (self.zufall() < 0.5 ? -1 : 1); self.laufe(self.imFeld(self.x + weg, w), rennen: false) }),
            (18, { self.wechsel(.putzen, 0.4, self.spanne(3, 6)) }),
            (nacht ? 45 : 11, { self.wechsel(.liegen, 0.6, self.spanne(8, 25)) }),
            (12, { self.wechsel(.sitzen, 0.3, self.spanne(5, 12)) }),
            (nacht ? 2 : 8, { self.laufe(self.imFeld(w.links + platz * CGFloat(self.zufall()), w), rennen: true) }),
        ]
        if mausStill < 20 { los.append((nacht ? 4 : 12, { self.laufe(self.imFeld(w.maus.x - 40 * self.g * (w.maus.x > self.x ? 1 : -1), w), rennen: false) })) }
        var r = zufall() * los.reduce(0) { $0 + $1.0 }
        for (p, tun) in los { r -= p; if r <= 0 { tun(); return } }
        los[0].1()
    }
    private func imFeld(_ v: CGFloat, _ w: Welt) -> CGFloat {
        let r = 62 * g; guard w.rechts - w.links > 2 * r else { return (w.links + w.rechts) / 2 }
        // Zu nah an der Wand: lieber in die andere Richtung
        if v < w.links + r { return min(w.links + r + (w.links + r - v), w.rechts - r) }
        if v > w.rechts - r { return max(w.rechts - r - (v - (w.rechts - r)), w.links + r) }
        return v
    }

    // MARK: Takt
    func tick(_ dtRoh: Double, _ w: Welt) {
        let dt = min(max(dtRoh, 0.001), 0.1), d = CGFloat(dt)
        t += dt; tz += dt
        if hypot(w.maus.x - mausAlt.x, w.maus.y - mausAlt.y) > 1.5 { mausStill = 0; mausAlt = w.maus } else { mausStill += dt }
        glueck = max(0, glueck - d * 0.22)

        // Maus in Katzen-Koordinaten, relativ zum Kopf
        let mx = (w.maus.x - x) / g * richtung - pose.headX, my = (w.maus.y - y) / g - pose.headY
        let abstand = hypot(mx, my)

        if !inDerLuft {
            if y - w.boden > 3 { vx = 0; vy = 0; wechsel(.fallen, 0.15) }
            else { y += (w.boden - y) * min(1, d * 12) }
        }

        var soll: Pose
        switch zustand {
        case .sitzen:
            soll = .sitzen(t)
            if glueck > 0.3 { tz = min(tz, max(0, dauer - 2)) }   // wird gestreichelt: sitzen bleiben
            hinten = mx < -45 && mausStill < 4 ? hinten + dt : 0
            if hinten > 0.9 { hinten = 0; richtung = -richtung }
            if glueck < 0.1, blende >= 1, mausStill < 0.6, abstand > 32, abstand < 72, mx > 0, my > -45 { wechsel(.pfoteln, 0.18, spanne(1.2, 2.4)) }
            else if tz > dauer { entscheide(w) }
        case .gehen, .rennen:
            let renn = zustand == .rennen, rest = abs(ziel - x)
            let v = (renn ? 210 : 46) * g
            let brems = klemm(rest / (renn ? 90 : 14), 0.35, 1)
            tempo += (v * brems - tempo) * min(1, d * 7)
            let s = min(tempo * d, rest); x += s * (ziel > x ? 1 : -1)
            phase += s / g / (renn ? Pose.wegProZyklusRennen : Pose.wegProZyklusGehen)
            soll = renn ? .rennen(phase, t) : .gehen(phase, t)
            if rest - s < 1 { wechsel(.sitzen, 0.32, spanne(5, 14)) }
        case .liegen:
            soll = .liegen(t)
            if glueck > 0.3 { tz = min(tz, max(0, dauer - 3)) }
            if tz > dauer {
                let nacht = w.stunde >= 22 || w.stunde < 7
                if muede || w.ruhe > 60 || zufall() < (nacht ? 0.85 : 0.4) { wechsel(.schlafen, 0.9, muede ? 900 : spanne(40, nacht ? 420 : 120)) }
                else { wechsel(.sitzen, 0.5, spanne(3, 8)) }
            }
        case .schlafen:
            soll = .schlafen(t)
            zettUhr -= dt
            if zettUhr < 0, tz > 1.2 { zettUhr = 1.7; dazu(.zett, (pose.headX + 20) * richtung, pose.headY + 18, 7 * richtung, 15, 2.6, 0.8 + zufall() * 0.5) }
            if tz > dauer, w.ruhe < 120 { aufwachen() }
        case .putzen:
            soll = .putzen(t); if tz > dauer { wechsel(.sitzen, 0.4, spanne(3, 9)) }
        case .pfoteln:
            soll = .pfoteln(t, mx + pose.headX, my + pose.headY)
            if mx < -8 || abstand > 95 || abstand < 20 || mausStill > 1.6 || tz > dauer { wechsel(.sitzen, 0.25, spanne(3, 7)) }
        case .strecken:
            soll = .strecken(t, CGFloat(tz / dauer)); if tz > dauer { wechsel(.sitzen, 0.45, spanne(3, 8)) }
        case .getragen:
            soll = .getragen(t)
        case .fallen:
            soll = .fallen(t)
            vy -= 2600 * d; y += vy * d; x += vx * d; vx *= exp(-d * 0.6)
            if y <= w.boden {
                y = w.boden; wucht = klemm(-vy / 1300, 0.25, 1); vy = 0; vx = 0
                if wucht > 0.9 { for i in 0..<3 { dazu(.stern, CGFloat(i - 1) * 16, 84, CGFloat(i - 1) * 14, 16, 0.9, 1) } }
                wechsel(.landen, 0.05, 0.45)
            }
        case .landen:
            soll = .landen(CGFloat(tz / dauer), wucht); if tz > dauer { wechsel(.sitzen, 0.35, spanne(2.5, 6)) }
        }

        // Wände
        if zustand != .getragen {
            let r = 45 * g
            if w.rechts - w.links > 2 * r {
                if x < w.links + r { x = w.links + r; if vx < 0 { vx = -vx * 0.45; richtung = 1 } }
                if x > w.rechts - r { x = w.rechts - r; if vx > 0 { vx = -vx * 0.45; richtung = -1 } }
            }
        }

        // Pendeln am Nacken
        if zustand == .getragen { pendelV += (-pendel * 70 - pendelV * 5) * d } else { pendel *= exp(-d * 14); pendelV = 0 }
        pendel = klemm(pendel + pendelV * d, -0.85, 0.85); soll.rot = pendel

        // Blick: der Maus nach, sonst irgendwohin
        umUhr -= dt
        if umUhr < 0 { umUhr = spanne(1.2, 4); umX = CGFloat(spanne(-0.7, 0.9)); umY = CGFloat(spanne(-0.3, 0.6)) }
        let folgt = mausStill < 6
        let zx = folgt ? mx / (abstand + 45) : umX, zy = folgt ? my / (abstand + 45) : umY
        bx += (zx - bx) * min(1, d * 9); by += (zy - by) * min(1, d * 9)
        soll.lookX = bx; soll.lookY = by

        // Blinzeln
        blinz -= dt
        if blinz < 0 { blinz = zufall() < 0.18 ? 0.28 : spanne(1.8, 5.5) }
        if blinz < 0.14 { soll.eyeOpen *= abs(CGFloat(blinz) / 0.07 - 1) }

        // Streicheln
        if glueck > 0.3, !inDerLuft {
            soll.happy = 1; soll.blush = 1; soll.headTilt += welle(t, 0.7) * 0.05; if zustand == .sitzen { soll.t3X += welle(t, 0.7) * 5 }
            herzUhr -= dt; if herzUhr < 0 { herzUhr = 0.55; herz() }
        }

        blende = min(1, blende + dt / blendDauer)
        pose = .mix(alt, soll, weich(CGFloat(blende)))
        blick += (richtung - blick) * min(1, d * 16); if abs(richtung - blick) < 0.01 { blick = richtung }

        for i in teilchen.indices { teilchen[i].alter += d; teilchen[i].x += teilchen[i].vx * d; teilchen[i].y += teilchen[i].vy * d }
        teilchen.removeAll { $0.alter >= $0.dauer }
    }

    /// Während des Tragens: Position folgt der Hand, der Körper schwingt nach.
    func trage(_ hand: CGPoint, _ tempoX: CGFloat, _ dt: Double) {
        guard zustand == .getragen else { return }
        x = hand.x; y = hand.y - Zeichner.nacken.y * g
        pendelV -= tempoX * 0.006 * CGFloat(min(dt, 0.1)) * 9
    }

    private func herz() { dazu(.herz, pose.headX * richtung + CGFloat(spanne(-18, 18)), pose.headY + 24, CGFloat(spanne(-6, 6)), 24, 1.5, 0.8 + zufall() * 0.5) }
    private func dazu(_ a: Teilchen.Art, _ x: CGFloat, _ y: CGFloat, _ vx: CGFloat, _ vy: CGFloat, _ dauer: CGFloat, _ gr: Double) {
        teilchen.append(Teilchen(art: a, x: x, y: y, vx: vx, vy: vy, dauer: dauer, groesse: CGFloat(gr), phase: CGFloat(zufall() * 6)))
    }
}
