import AppKit
import ServiceManagement

final class KatzenFenster: NSPanel {
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
    // Sonst schiebt macOS das Fenster an Bildschirmrändern zurück
    override func constrainFrameRect(_ r: NSRect, to s: NSScreen?) -> NSRect { r }
}

final class KatzenAnsicht: NSView {
    unowned let app: KatzenApp
    init(_ app: KatzenApp, _ r: NSRect) { self.app = app; super.init(frame: r) }
    required init?(coder: NSCoder) { fatalError() }
    override var isOpaque: Bool { false }
    override func acceptsFirstMouse(for e: NSEvent?) -> Bool { true }
    override func draw(_ r: NSRect) {
        guard let c = NSGraphicsContext.current?.cgContext else { return }
        let k = app.katze
        c.translateBy(x: KatzenApp.fussX * k.g, y: KatzenApp.fussY * k.g); c.scaleBy(x: k.g, y: k.g)
        let z = Zeichner(c: c, f: app.fell)
        z.katze(k.pose, blick: k.blick, hoehe: max(0, k.y - app.welt.boden) / k.g)
        k.teilchen.forEach(z.teilchen)
    }
    private func gilt(_ e: NSEvent) -> Bool { !app.imTest || e.eventNumber == KatzenApp.testKennung }
    override func mouseDown(with e: NSEvent) { if gilt(e) { app.greifen() } }
    override func mouseDragged(with e: NSEvent) { if gilt(e) { app.ziehen() } }
    override func mouseUp(with e: NSEvent) { if gilt(e) { app.absetzen() } }
    override func rightMouseDown(with e: NSEvent) { NSMenu.popUpContextMenu(app.baueMenue(), with: e, for: self) }
}

final class KatzenApp: NSObject, NSApplicationDelegate, NSMenuDelegate {
    // Zeichenfläche in Katzen-Einheiten; der Fußpunkt liegt bei (fussX, fussY)
    static let breite: CGFloat = 230, hoehe: CGFloat = 190, fussX: CGFloat = 115, fussY: CGFloat = 40
    static let groessen: [(String, CGFloat)] = [("Klein", 0.75), ("Mittel", 1.1), ("Groß", 1.7)]

    let katze = Katze()
    var welt = Welt(), fell = Fell.alle[0]
    private(set) var fenster: KatzenFenster!, ansicht: KatzenAnsicht!
    private var leiste: NSStatusItem!
    private var uhr: Timer?, takt = 0.0, letzte = CACurrentMediaTime(), weltUhr = 0.0
    private var griff: NSPoint?, handAlt = NSPoint.zero, handV = CGVector.zero, mausAlt = NSPoint.zero
    // Austauschbar, damit der Fenstertest eine eigene Maus spielen kann
    var mausOrt: () -> NSPoint = { NSEvent.mouseLocation }, tasten: () -> Int = { NSEvent.pressedMouseButtons }
    var merk = UserDefaults.standard, imTest = false
    static let testKennung = 4711   // im Test zählen nur gespielte Klicks, echte stören sonst

    func applicationDidFinishLaunching(_ n: Notification) {
        fell = Fell.alle.first { $0.kennung == merk.string(forKey: "fell") } ?? Fell.alle[0]
        let g = merk.double(forKey: "groesse"); if g >= 0.5, g <= 3 { katze.g = g }

        fenster = KatzenFenster(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        fenster.isOpaque = false; fenster.backgroundColor = .clear; fenster.hasShadow = false
        fenster.hidesOnDeactivate = false; fenster.ignoresMouseEvents = true; fenster.isReleasedWhenClosed = false
        fenster.animationBehavior = .none; fenster.title = "Katze"
        fenster.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle, .fullScreenNone]
        ansicht = KatzenAnsicht(self, .zero); fenster.contentView = ansicht
        setzeEbene(); setzeGroesse(katze.g)

        if !imTest {
        leiste = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        leiste.button?.image = NSImage(systemSymbolName: "cat.fill", accessibilityDescription: "Katze") ?? NSImage(systemSymbolName: "pawprint.fill", accessibilityDescription: "Katze")
        let m = NSMenu(); m.delegate = self; leiste.menu = m
        }

        let s = NSScreen.main ?? NSScreen.screens[0]
        katze.setze(x: s.visibleFrame.minX + s.visibleFrame.width * CGFloat.random(in: 0.45...0.75), y: s.visibleFrame.maxY - 60)
        aktualisiereWelt(); mausAlt = mausOrt()
        fenster.orderFrontRegardless(); starte()

        let ws = NSWorkspace.shared.notificationCenter
        ws.addObserver(self, selector: #selector(pause), name: NSWorkspace.screensDidSleepNotification, object: nil)
        ws.addObserver(self, selector: #selector(starte), name: NSWorkspace.screensDidWakeNotification, object: nil)
        // Verdeckt oder in einer Vollbild-App: Uhr anhalten, dann kostet die Katze nichts
        NotificationCenter.default.addObserver(self, selector: #selector(sichtbarkeit), name: NSWindow.didChangeOcclusionStateNotification, object: fenster)
    }

    // MARK: Takt
    @objc private func pause() { uhr?.invalidate(); uhr = nil; takt = 0 }
    @objc private func starte() { letzte = CACurrentMediaTime(); stelleTakt() }
    @objc private func sichtbarkeit() { if zuSehen { if uhr == nil { starte() } } else { pause() } }
    private var zuSehen: Bool { imTest || fenster.isVisible && fenster.occlusionState.contains(.visible) }
    private func stelleTakt() {
        guard zuSehen else { pause(); return }
        let nah = hypot(mausAlt.x - katze.x, mausAlt.y - katze.y) < 160 * katze.g
        let hz = max(katze.bildrate, nah ? 30 : 0)
        if hz == takt, uhr != nil { return }
        takt = hz; uhr?.invalidate()
        let u = Timer(timeInterval: 1 / hz, repeats: true) { [weak self] _ in self?.tick() }
        u.tolerance = 0.1 / hz; RunLoop.main.add(u, forMode: .common); uhr = u
    }

    private func aktualisiereWelt() {
        let p = NSPoint(x: katze.x, y: katze.y + 20)
        let s = NSScreen.screens.first { NSMouseInRect(p, $0.frame, false) }
            ?? NSScreen.screens.min { abstand(p, $0.frame) < abstand(p, $1.frame) }
        guard let s else { return }
        welt.links = s.visibleFrame.minX; welt.rechts = s.visibleFrame.maxX; welt.boden = s.visibleFrame.minY
        welt.stunde = Calendar.current.component(.hour, from: Date())
        welt.ruhe = CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: CGEventType(rawValue: ~0)!)
    }
    private func abstand(_ p: NSPoint, _ r: NSRect) -> CGFloat { hypot(max(r.minX - p.x, 0, p.x - r.maxX), max(r.minY - p.y, 0, p.y - r.maxY)) }

    private func tick() {
        let jetzt = CACurrentMediaTime(), dt = jetzt - letzte; letzte = jetzt
        let maus = mausOrt(); welt.maus = maus
        weltUhr -= dt; if weltUhr < 0 || katze.zustand == .getragen { weltUhr = 0.5; aktualisiereWelt() }

        if katze.zustand == .getragen {
            if tasten() & 1 == 0 { absetzen() } else {
                let k = CGFloat(min(1, dt * 18)), d = CGFloat(max(dt, 0.004))
                handV.dx += ((maus.x - handAlt.x) / d - handV.dx) * k; handV.dy += ((maus.y - handAlt.y) / d - handV.dy) * k
                katze.trage(maus, handV.dx, dt)
            }
        }
        handAlt = maus

        // Durchklickbar, außer die Maus ist wirklich auf der Katze. Wird woanders gerade gezogen, nicht dazwischenfunken.
        let drauf = katze.trifft(maus)
        if griff == nil, tasten() == 0 {
            if fenster.ignoresMouseEvents == drauf { fenster.ignoresMouseEvents = !drauf }
            if drauf { katze.streicheln(weg: min(hypot(maus.x - mausAlt.x, maus.y - mausAlt.y), 40)) }
        }
        mausAlt = maus

        katze.tick(dt, welt)
        platziere(); ansicht.needsDisplay = true; stelleTakt()
    }
    private func platziere() {
        let o = NSPoint(x: katze.x - Self.fussX * katze.g, y: katze.y - Self.fussY * katze.g)
        if fenster.frame.origin != o { fenster.setFrameOrigin(o) }
    }

    // MARK: Anfassen
    func greifen() { griff = mausOrt() }
    func ziehen() {
        guard let a = griff, katze.zustand != .getragen else { return }
        let m = mausOrt()
        if hypot(m.x - a.x, m.y - a.y) > 4 { handV = .zero; handAlt = m; katze.hochheben(); stelleTakt() }
    }
    func absetzen() {
        if katze.zustand == .getragen { aktualisiereWelt(); katze.y = max(katze.y, welt.boden); katze.loslassen(vx: handV.dx, vy: handV.dy) }
        else if griff != nil { katze.anstupsen() }
        griff = nil
    }

    // MARK: Menü
    func menuNeedsUpdate(_ m: NSMenu) { m.removeAllItems(); let n = baueMenue(); for i in n.items { n.removeItem(i); m.addItem(i) } }
    func baueMenue() -> NSMenu {
        let m = NSMenu(), da = fenster.isVisible
        func punkt(_ titel: String, _ a: Selector, _ an: Bool = false, _ ziel: NSMenu? = nil, _ wert: Any? = nil) {
            let i = NSMenuItem(title: titel, action: a, keyEquivalent: ""); i.target = self; i.state = an ? .on : .off; i.representedObject = wert; (ziel ?? m).addItem(i)
        }
        if da {
            punkt("Komm her", #selector(komm))
            if katze.zustand == .schlafen || katze.zustand == .liegen { punkt("Aufwecken", #selector(wecken)) } else { punkt("Schlafen legen", #selector(schlafen)) }
        }
        punkt(da ? "Verstecken" : "Zeigen", #selector(zeigen)); m.addItem(.separator())
        let mf = NSMenu(), mg = NSMenu()
        for f in Fell.alle { punkt(f.name, #selector(waehleFell), f.kennung == fell.kennung, mf, f.kennung) }
        for (n, g) in Self.groessen { punkt(n, #selector(waehleGroesse), abs(g - katze.g) < 0.01, mg, g) }
        for (n, u) in [("Fell", mf), ("Größe", mg)] { let i = NSMenuItem(title: n, action: nil, keyEquivalent: ""); i.submenu = u; m.addItem(i) }
        punkt("Hinter den Fenstern bleiben", #selector(ebene), merk.bool(forKey: "hinten"))
        punkt("Beim Anmelden starten", #selector(anmelden), SMAppService.mainApp.status == .enabled)
        m.addItem(.separator()); punkt("Katze beenden", #selector(ende)); return m
    }
    @objc private func komm() { katze.komm(zu: klemm(mausOrt().x, welt.links + 60 * katze.g, welt.rechts - 60 * katze.g)) }
    @objc private func schlafen() { katze.schlafLegen() }
    @objc private func wecken() { katze.aufwachen() }
    @objc private func zeigen() { if fenster.isVisible { pause(); fenster.orderOut(nil) } else { fenster.orderFrontRegardless(); starte() } }
    @objc private func waehleFell(_ i: NSMenuItem) { guard let k = i.representedObject as? String, let f = Fell.alle.first(where: { $0.kennung == k }) else { return }; fell = f; merk.set(k, forKey: "fell"); ansicht.needsDisplay = true }
    @objc private func waehleGroesse(_ i: NSMenuItem) { guard let g = i.representedObject as? CGFloat else { return }; merk.set(Double(g), forKey: "groesse"); setzeGroesse(g) }
    @objc private func ebene() { merk.set(!merk.bool(forKey: "hinten"), forKey: "hinten"); setzeEbene() }
    @objc private func anmelden() {
        do { if SMAppService.mainApp.status == .enabled { try SMAppService.mainApp.unregister() } else { try SMAppService.mainApp.register() } }
        catch { let a = NSAlert(); a.messageText = "Das hat nicht geklappt"; a.informativeText = error.localizedDescription; a.runModal() }
    }
    @objc private func ende() { NSApp.terminate(nil) }
    private func setzeEbene() {
        fenster.level = merk.bool(forKey: "hinten") ? NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.desktopIconWindow)) + 1) : .floating
    }
    private func setzeGroesse(_ g: CGFloat) {
        katze.g = g
        fenster.setFrame(NSRect(x: katze.x - Self.fussX * g, y: katze.y - Self.fussY * g, width: Self.breite * g, height: Self.hoehe * g), display: true)
        ansicht.needsDisplay = true
    }
}
