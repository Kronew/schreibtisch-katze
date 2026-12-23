import AppKit

/// `Katze --fenstertest datei.png`: startet die echte App mit gespielter Maus (die richtige bleibt unberührt),
/// streichelt, hebt hoch, lässt fallen, klickt, und schreibt dabei Bilder des Fensters in einen Streifen.
func fenstertest(_ a: KatzenApp, _ datei: String) {
    var maus = NSPoint(x: 5, y: 900), taste = 0, bilder: [(String, NSBitmapImageRep)] = [], fehler = 0
    let name = "lab.schreibtisch-katze.test"
    a.imTest = true; a.mausOrt = { maus }; a.tasten = { taste }; a.merk = UserDefaults(suiteName: name)!
    func soll(_ ok: Bool, _ s: String) { print(ok ? "ok     " : "FEHLER ", s, "| \(a.katze.zustand) x=\(Int(a.katze.x)) y=\(Int(a.katze.y))"); if !ok { fehler += 1 } }
    func bild(_ s: String) { let v = a.ansicht!, b = v.bitmapImageRepForCachingDisplay(in: v.bounds)!; v.cacheDisplay(in: v.bounds, to: b); bilder.append((s, b)) }
    func kopf() -> NSPoint { NSPoint(x: a.katze.x + a.katze.pose.headX * a.katze.g * a.katze.blick, y: a.katze.y + a.katze.pose.headY * a.katze.g) }
    func ereignis(_ t: NSEvent.EventType, fremd: Bool = false) {
        let f = a.fenster!.frame
        a.fenster.sendEvent(NSEvent.mouseEvent(with: t, location: NSPoint(x: maus.x - f.minX, y: maus.y - f.minY), modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: a.fenster.windowNumber, context: nil, eventNumber: fremd ? 0 : KatzenApp.testKennung, clickCount: 1, pressure: 1)!)
    }
    func menue(_ t: String) { let i = a.baueMenue().items.first { $0.title == t }; soll(i != nil, "Menüpunkt „\(t)“ da"); if let i { _ = a.perform(i.action!, with: i) } }

    var plan: [(Double, () -> Void)] = []
    plan.append((0.25, { bild("fällt herein"); soll(a.katze.zustand == .fallen, "startet im Fall") }))
    plan.append((2.0, { bild("gelandet"); soll(!a.katze.inDerLuft && abs(a.katze.y - a.welt.boden) < 1, "sitzt auf dem Boden (\(Int(a.welt.boden)))"); soll(a.fenster.ignoresMouseEvents, "neben der Katze durchklickbar") }))
    for i in 0..<40 { plan.append((2.1 + Double(i) * 0.04, { let k = kopf(); maus = NSPoint(x: k.x + (i % 8 < 4 ? 10 : -10), y: k.y + 4) })) }
    plan.append((3.75, { bild("gestreichelt"); soll(a.katze.glueck > 0.3, "Streicheln macht glücklich"); soll(!a.katze.teilchen.isEmpty, "Herzchen fliegen"); soll(!a.fenster.ignoresMouseEvents, "auf der Katze anfassbar") }))
    plan.append((3.9, { taste = 1; ereignis(.leftMouseDown) }))
    for i in 0..<30 { plan.append((3.95 + Double(i) * 0.03, { maus.x -= 9; maus.y += 9; ereignis(.leftMouseDragged) })) }
    plan.append((4.5, { ereignis(.leftMouseUp, fremd: true) }))   // als klickte jemand während des Tests auf die Katze
    plan.append((4.7, { bild("hochgehoben"); soll(a.katze.zustand == .getragen && a.katze.y > a.welt.boden + 60, "hängt an der Maus") }))
    plan.append((4.95, { taste = 0; ereignis(.leftMouseUp); soll(a.katze.zustand == .fallen, "losgelassen: fällt") }))
    plan.append((5.15, { bild("fällt"); maus = NSPoint(x: 5, y: 900) }))
    plan.append((7.0, { bild("wieder unten"); soll(!a.katze.inDerLuft && abs(a.katze.y - a.welt.boden) < 1, "landet auf dem Boden"); soll(a.fenster.ignoresMouseEvents, "wieder durchklickbar") }))
    plan.append((7.1, { maus = kopf() }))
    plan.append((7.2, { let g = a.katze.glueck; ereignis(.leftMouseDown); ereignis(.leftMouseUp); soll(a.katze.glueck > g + 0.3, "Klick = kurzes Streicheln"); maus = NSPoint(x: 5, y: 900) }))
    plan.append((8.0, { menue("Schlafen legen") }))
    plan.append((12.4, { bild("schläft"); soll(a.katze.zustand == .schlafen, "schläft auf Wunsch"); menue("Aufwecken") }))
    plan.append((13.4, { bild("streckt sich"); soll(a.katze.zustand == .strecken, "streckt sich beim Aufwachen") }))
    plan.append((13.45, {
        let f = Fell.alle.last!, i = a.baueMenue().items.first { $0.title == "Fell" }?.submenu?.items.first { $0.title == f.name }
        if let i { _ = a.perform(i.action!, with: i) }
        soll(a.fell.kennung == f.kennung && a.merk.string(forKey: "fell") == f.kennung, "Fell „\(f.name)“ wählbar und gemerkt"); bild(f.name)
    }))
    plan.append((13.5, {
        let b = bilder[0].1.size, B = Int(b.width) * bilder.count, c = CGContext(data: nil, width: B, height: Int(b.height), bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        NSGraphicsContext.current = NSGraphicsContext(cgContext: c, flipped: false)
        for (i, e) in bilder.enumerated() {
            let r = NSRect(x: CGFloat(i) * b.width, y: 0, width: b.width, height: b.height)
            (i % 2 == 0 ? NSColor.systemTeal : NSColor.darkGray).setFill(); r.fill(); e.1.draw(in: r, from: .zero, operation: .sourceOver, fraction: 1, respectFlipped: false, hints: nil)
            (e.0 as NSString).draw(at: NSPoint(x: r.minX + 6, y: 4), withAttributes: [.font: NSFont.systemFont(ofSize: 15), .foregroundColor: NSColor.white])
        }
        try! NSBitmapImageRep(cgImage: c.makeImage()!).representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: datei))
        UserDefaults.standard.removePersistentDomain(forName: name)
        print(fehler == 0 ? "OK" : "\(fehler) FEHLER"); exit(fehler == 0 ? 0 : 1)
    }))
    for (s, f) in plan { let u = Timer(timeInterval: s, repeats: false) { _ in f() }; RunLoop.main.add(u, forMode: .common) }
}
