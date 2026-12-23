import Foundation

/// `Katze --pruefen`: spielt mehrere Stunden Katzenleben ohne Fenster durch und meldet unmögliche Zustände.
func pruefe() -> Bool {
    var fehler: [String] = []
    func soll(_ ok: Bool, _ s: @autoclosure () -> String) { if !ok, fehler.count < 12 { fehler.append(s()) } }
    for (saat, stunde, ruhe) in [(1, 14, 0.0), (2, 23, 0.0), (3, 14, 600.0), (4, 9, 0.0)] as [(UInt64, Int, Double)] {
        var z = saat &* 0x9E3779B97F4A7C15
        let k = Katze()
        k.zufall = { z ^= z << 13; z ^= z >> 7; z ^= z << 17; return Double(z % 1_000_000) / 1_000_000 }
        var w = Welt(boden: 113, links: 0, rechts: 1792, maus: CGPoint(x: 900, y: 600), ruhe: ruhe, stunde: stunde)
        k.setze(x: 900, y: 1000)
        var zeit: [String: Double] = [:], xAlt = k.x, sprung: CGFloat = 0, poseAlt = k.pose, zAlt = k.zustand
        let dt = 1.0 / 30
        for i in 0..<Int(3600 / dt) {
            let s = Double(i) * dt
            if ruhe == 0 {   // Maus wandert, mal nah an der Katze, mal still
                if Int(s) % 40 < 12 { w.maus = CGPoint(x: 900 + 800 * sin(s * 0.31), y: 150 + 400 * abs(cos(s * 0.17))) }
                if Int(s) % 97 == 0 { w.maus = CGPoint(x: k.x + 50 + CGFloat(i % 5) * 3, y: k.y + 70) }
            }
            if saat == 4 {   // grob anfassen
                if i % 1500 == 700 { k.hochheben() }
                if k.zustand == .getragen { k.trage(CGPoint(x: 900 + 850 * sin(s * 3), y: 600), CGFloat(2500 * cos(s * 3)), dt); if i % 1500 == 760 { k.loslassen(vx: 3000 * sin(s), vy: 900) } }
                if i % 700 < 30 { k.streicheln(weg: 20) }; if i % 1100 == 0 { k.anstupsen() }
                if i % 5000 == 0 { w.boden = w.boden == 113 ? 0 : 113 }; if i % 7000 == 0 { k.schlafLegen() }; if i % 9000 == 0 { k.komm(zu: 300) }
            }
            k.tick(dt, w); zeit[k.zustand.rawValue, default: 0] += dt
            for f in Pose.felder { soll(k.pose[keyPath: f].isFinite, "\(saat)/\(s): Pose nicht endlich in \(k.zustand)") }
            if k.zustand != .getragen {
                soll(k.x >= 0 && k.x <= 1792, "\(saat)/\(s): x=\(k.x) außerhalb"); soll(k.y >= -1, "\(saat)/\(s): y=\(k.y) unter dem Boden")
                if zAlt != .getragen { soll(abs(k.x - xAlt) < 60, "\(saat)/\(s): Sprung in x \(k.x - xAlt)") }
            }
            // Hochheben, Fallen und Landen dürfen schnell sein, alles andere soll weich überblenden
            if ![.landen, .fallen, .getragen].contains(zAlt), ![.landen, .getragen].contains(k.zustand) { sprung = max(sprung, abs(k.pose.headY - poseAlt.headY)) }
            soll(k.teilchen.count < 30, "\(saat): zu viele Teilchen")
            xAlt = k.x; poseAlt = k.pose; zAlt = k.zustand
        }
        soll(sprung < 9, "\(saat): Kopf ruckt um \(sprung) Einheiten")
        if ruhe > 0 { soll((zeit["schlafen"] ?? 0) > 3000, "\(saat): schläft nicht, obwohl niemand da ist") }
        else { for n in ["gehen", "sitzen", "schlafen", "putzen", "strecken", "pfoteln"] + (stunde < 22 ? ["rennen"] : []) {   // nachts wird kaum gerannt
            soll((zeit[n] ?? 0) > 1, "\(saat): \(n) kommt nie vor") } }
        print("Lauf \(saat) (\(stunde) Uhr, Ruhe \(Int(ruhe)) s): " + zeit.sorted { $0.value > $1.value }.map { "\($0.key) \(Int($0.value))s" }.joined(separator: ", "))
    }
    print(fehler.isEmpty ? "OK" : "FEHLER:\n" + fehler.joined(separator: "\n")); return fehler.isEmpty
}
