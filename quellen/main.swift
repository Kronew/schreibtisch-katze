import AppKit

let arg = CommandLine.arguments
if arg.count == 3, arg[1] == "--bogen" { schreibeBogen(arg[2]); exit(0) }
if arg.count == 3, arg[1] == "--vorschau" { schreibeVorschau(arg[2]); exit(0) }
if arg.count == 2, arg[1] == "--pruefen" { exit(pruefe() ? 0 : 1) }

let app = NSApplication.shared
app.setActivationPolicy(.accessory)
let katzenApp = KatzenApp()
app.delegate = katzenApp
if arg.count == 3, arg[1] == "--fenstertest" { fenstertest(katzenApp, arg[2]) } else if arg.count > 1, arg[1].hasPrefix("--") { print("Unbekannt: \(arg[1])"); exit(2) }
app.run()
