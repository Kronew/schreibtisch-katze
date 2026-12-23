import AppKit

/// Prüfbogen ohne Fenster: `Katze --bogen datei.png` zeichnet alle Posen und Fellfarben in ein Bild.
func schreibeBogen(_ datei: String) {
    let b: CGFloat = 170, h: CGFloat = 130, sp = 6, m: CGFloat = 1.6
    var bilder: [(String, Pose, Fell, CGFloat)] = []
    let r = Fell.alle[0]
    func dazu(_ n: String, _ p: Pose, _ f: Fell = Fell.alle[0], _ blick: CGFloat = 1) { bilder.append((n, p, f, blick)) }
    dazu("stehen", .stehen(0))
    for i in 0..<4 { dazu("gehen \(i)/4", .gehen(CGFloat(i) / 4, 0)) }
    dazu("rennen 0", .rennen(0, 0)); dazu("rennen .25", .rennen(0.25, 0)); dazu("rennen .6", .rennen(0.6, 0))
    dazu("sitzen", .sitzen(0)); var g = Pose.sitzen(0); g.happy = 1; g.blush = 1; dazu("gestreichelt", g)
    var l = Pose.sitzen(0); l.lookX = -1; l.lookY = 1; dazu("schaut", l, r, -1)
    dazu("liegen", .liegen(0)); dazu("schlafen", .schlafen(0)); dazu("putzen", .putzen(0.5)); dazu("pföteln", .pfoteln(0.1, 60, 60))
    dazu("strecken", .strecken(0, 0.5)); dazu("getragen", .getragen(0)); dazu("fallen", .fallen(0)); dazu("landen", .landen(0, 1))
    for f in Fell.alle.dropFirst() { dazu(f.name, .sitzen(0), f) }
    dazu("schwarz schläft", .schlafen(0), Fell.alle[2]); dazu("siam geht", .gehen(0.3, 0), Fell.alle[4]); dazu("bunt geht", .gehen(0.3, 0), Fell.alle[3], -1)
    // Eigene Felle in allen Lebenslagen
    for ma in eigeneFelle { var mg = Pose.sitzen(0); mg.happy = 1; mg.blush = 1
    for (n, p, b) in [("sitzt", .sitzen(0), 1), ("geht", .gehen(0.3, 0), 1), ("geht links", .gehen(0.05, 0), -1), ("schläft", .schlafen(0), 1), ("liegt", .liegen(0), -1), ("glücklich", mg, 1),
                      ("putzt", .putzen(0.5), 1), ("streckt", .strecken(0, 0.5), 1), ("getragen", .getragen(0), 1), ("rennt", .rennen(0.6, 0), 1), ("pfötelt", .pfoteln(0.1, 60, 60), 1)] as [(String, Pose, CGFloat)] { dazu(ma.name + " " + n, p, ma, b) } }
    let z = (bilder.count + sp - 1) / sp
    let B = Int(b * m) * sp, H = Int(h * m) * z
    let c = CGContext(data: nil, width: B, height: H, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    NSGraphicsContext.current = NSGraphicsContext(cgContext: c, flipped: false)
    for (i, e) in bilder.enumerated() {
        let x = CGFloat(i % sp) * floor(b * m), y = CGFloat(z - 1 - i / sp) * floor(h * m)
        c.setFillColor(Fell.f([0x9CC7D8, 0xE9EDF0, 0x2B3A55][(i + i / sp) % 3])); c.fill(CGRect(x: x, y: y, width: b * m, height: h * m))
        c.saveGState(); c.translateBy(x: x + b * m * 0.5, y: y + 22 * m); c.scaleBy(x: m, y: m)
        let zz = Zeichner(c: c, f: e.2); zz.katze(e.1, blick: e.3)
        if e.0 == "gestreichelt" { zz.teilchen(Teilchen(art: .herz, x: 34, y: 78, vx: 0, vy: 0, alter: 0.5, dauer: 1.5, groesse: 1.2, phase: 0)) }
        if e.0 == "schlafen" { zz.teilchen(Teilchen(art: .zett, x: 40, y: 52, vx: 0, vy: 0, alter: 0.5, dauer: 1.5, groesse: 1.2, phase: 0)) }
        c.restoreGState()
        (e.0 as NSString).draw(at: CGPoint(x: x + 6, y: y + 5), withAttributes: [.font: NSFont.systemFont(ofSize: 14), .foregroundColor: (i + i / sp) % 3 == 2 ? NSColor.white : NSColor.black])
    }
    try! NSBitmapImageRep(cgImage: c.makeImage()!).representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: datei))
}

/// `Katze --vorschau datei.png`: das Bild für die README, alle eingebauten Fellfarben in Aktion.
func schreibeVorschau(_ datei: String) {
    let B: CGFloat = 1600, H: CGFloat = 420, k: CGFloat = 2.9
    let c = CGContext(data: nil, width: Int(B), height: Int(H), bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    c.addPath(CGPath(roundedRect: CGRect(x: 0, y: 0, width: B, height: H), cornerWidth: 36, cornerHeight: 36, transform: nil)); c.clip()
    c.setFillColor(Fell.f(0xA9D3E3)); c.fill(CGRect(x: 0, y: 0, width: B, height: H))
    c.setFillColor(Fell.f(0x86BCD0)); c.fill(CGRect(x: 0, y: 0, width: B, height: 74))
    var froh = Pose.sitzen(0); froh.happy = 1; froh.blush = 1
    var schaut = Pose.pfoteln(0.1, 60, 60); schaut.lookX = 0.6; schaut.lookY = 0.6
    let szenen: [(String, Pose, CGFloat, [(Teilchen.Art, CGFloat, CGFloat)])] = [
        ("rot", .gehen(0.3, 0), 1, []), ("schwarz", froh, 1, [(.herz, 36, 82), (.herz, -14, 88)]), ("grau", .schlafen(0), -1, [(.zett, -42, 48), (.zett, -50, 66)]),
        ("bunt", schaut, 1, []), ("siam", .strecken(0, 0.5), -1, []),
    ]
    for (i, (fell, p, blick, extra)) in szenen.enumerated() {
        c.saveGState(); c.translateBy(x: B * (CGFloat(i) + 0.5) / CGFloat(szenen.count), y: 60); c.scaleBy(x: k, y: k)
        let z = Zeichner(c: c, f: Fell.alle.first { $0.kennung == fell }!); z.katze(p, blick: blick)
        for (art, x, y) in extra { z.teilchen(Teilchen(art: art, x: x, y: y, vx: 0, vy: 0, alter: 0.5, dauer: 1.5, groesse: 1.2, phase: 0)) }
        c.restoreGState()
    }
    try! NSBitmapImageRep(cgImage: c.makeImage()!).representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: datei))
}
