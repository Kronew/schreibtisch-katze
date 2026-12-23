# Schreibtisch-Katze 🐱

Eine kleine Katze, die auf deinem Mac-Bildschirm lebt.

![Fünf Katzen: laufend, gestreichelt, schlafend, spielend, sich streckend](vorschau.png)

*A tiny desktop cat for macOS, written in Swift with no dependencies. It walks on your Dock, naps, grooms itself, watches your cursor and can be petted, picked up and dropped. The menu and the code comments are in German.*

## Was sie macht

- sitzt auf dem Dock, läuft und rennt herum, putzt sich, legt sich hin
- schaut der Maus nach und pfötelt, wenn du nah herankommst
- schläft nachts oder wenn du länger weg bist, und streckt sich beim Aufwachen

## Was du machen kannst

| | |
|---|---|
| **Streicheln** | mit der Maus über die Katze fahren |
| **Herzchen** | anklicken |
| **Hochheben und werfen** | mit der Maus ziehen und loslassen |
| **Menü** | Rechtsklick auf die Katze oder das Katzen-Symbol in der Menüleiste |

Im Menü gibt es fünf Fellfarben, drei Größen, „Komm her“, „Schlafen legen“, „Hinter den Fenstern bleiben“ und „Beim Anmelden starten“.

## Bauen und starten

Du brauchst macOS 13 oder neuer und die Command Line Tools von Xcode (`xcode-select --install`).

```bash
git clone https://github.com/Kronew/schreibtisch-katze.git
cd schreibtisch-katze
./bauen.sh --start
```

Danach liegt `Katze.app` im Ordner. Getestet ist sie bisher nur unter macOS 26 auf einem Intel-Mac.

## Gut zu wissen

- Sie braucht keine Freigaben, geht nicht ins Internet und sammelt nichts.
- Klicks neben der Katze gehen ganz normal an das Fenster darunter.
- In Vollbild-Apps ist sie nicht zu sehen und macht Pause, dann braucht sie keine Rechenzeit.

## Deine eigene Katze nachbauen

Für eine neue Farbe reicht ein weiterer Eintrag in `Fell.alle` (`quellen/Zeichnung.swift`). Für ein eigenes Muster schreibst du einen Typ nach dem Protokoll `Muster` und trägst ihn in `quellen/EigeneFelle.swift` ein. Dann steht er im Menü unter „Fell“.

## Aufbau

| Datei | Inhalt |
|---|---|
| `Pose.swift` | jede Pose ist eine Sammlung von Zahlen, deshalb gehen alle weich ineinander über |
| `Zeichnung.swift` | zeichnet eine Pose mit Core Graphics |
| `Verhalten.swift` | Zustände, Zufall, Physik und Blick, ganz ohne Fenster |
| `App.swift` | das durchsichtige Fenster, Maus und Menü |

Prüfen, ohne hinzuschauen:

```bash
Katze.app/Contents/MacOS/Katze --pruefen               # vier Stunden Katzenleben im Zeitraffer
Katze.app/Contents/MacOS/Katze --fenstertest test.png  # die echte App mit gespielter Maus
Katze.app/Contents/MacOS/Katze --bogen bogen.png       # alle Posen und Farben auf einem Bild
```

## Lizenz

[MIT](LICENSE)
