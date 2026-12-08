# Plan: iOS-App (SwiftUI) für das Life Dashboard

Dieser Plan ergänzt `AGENTS.md`. Bei Widersprüchen gilt: `AGENTS.md` für Funktionen, Regeln und
Datenmodell, dieser Plan für alles, was die iOS-App betrifft.

## 1. Ziel und Rahmen
- Native iPhone-App mit **denselben Funktionen, Regeln, Daten und demselben Aussehen** wie die Web-App in `web/`.
- SwiftUI, mindestens iOS 17, nur iPhone im Hochformat (iPad und Querformat später).
- Lokale Speicherung in SQLite über GRDB, kein Konto, kein Backend.
- Nicht Teil dieses Plans: der P2P-Sync (WebRTC). Er bekommt später einen eigenen Plan. Datenmodell und Export-Format müssen dafür aber schon passen.
- Die Web-App ist die **Referenz**. Wenn sich Web und iOS unterscheiden, ist iOS falsch, außer die Nutzerin/der Nutzer entscheidet anders.

## 2. Wichtigste Vorgabe: Design EXAKT wie die Web-App
Das Aussehen muss pixelgenau der mobilen Ansicht der Web-App entsprechen (Breite unter 768 px).
Nicht "ähnlich", nicht "iOS-typisch". Eigene Verbesserungen am Design sind verboten.

### 2.1 Quelle der Wahrheit
Die Werte stehen im **Code der Web-App**, nicht in `AGENTS.md` (dort sind nur Startwerte). Lies sie aus
`web/src/` aus: CSS-Variablen, globale Styles und die Styles der Komponenten und Views.

### 2.2 Gemeinsame Design-Tokens
Lege `shared/design/tokens.json` an. Darin stehen alle Werte, die die Web-App tatsächlich verwendet:
- Farben (Hintergrund, Karte, Rand, Text, gedämpfter Text, Akzent, Fehler usw.)
- Abstände, Eckenradien, Schriftgrößen, Schriftgewichte, Zeilenhöhen, Linienstärken
- Höhe und Aufbau der unteren Navigationsleiste, Mindestgröße der Touch-Ziele
- Animationsdauern (falls vorhanden)

Die Web-App soll sich nicht ändern müssen. Wenn sie die Werte schon als CSS-Variablen hat, ist
`tokens.json` nur die Abschrift davon. Prüfe, dass jeder Wert in `tokens.json` zu einem Wert im Web-Code passt.

### 2.3 Umsetzung in SwiftUI
- `Design/Theme.swift` spiegelt `tokens.json` 1:1 (`Theme.Color.background`, `Theme.Spacing.m`, ...). Keine Farbwerte oder Maße außerhalb von `Theme`.
- Nur Dark Mode: `.preferredColorScheme(.dark)` und `UIUserInterfaceStyle = Dark` in der Info.plist. Launch-Screen mit demselben Hintergrund, damit nichts weiß aufblitzt.
- **Keine Standard-Optik von Apple**, wenn sie von der Web-App abweicht:
  - kein `List`, `Form`, `NavigationStack`-Leiste, `TabView`-Leiste oder `.buttonStyle(.bordered)` in Standardoptik
  - stattdessen `ScrollView` + `LazyVStack`, eigene Komponenten und eine **eigene untere Leiste** (Heute, Quests, Woche, Profil) mit demselben Aufbau wie in der Web-App
  - eigene Buttons, Karten, Eingabefelder, Schalter, Fortschrittsbalken, Dialoge
- Schrift: dieselbe wie im Web. Nutzt die Web-App den System-Font (`system-ui`), nimm die System-Schrift (SF). Lädt sie eine eigene Schrift, binde dieselbe Datei in die App ein.
- Icons: dieselben wie im Web. Emojis bleiben Emojis, SVGs werden als Asset übernommen. Keine SF Symbols als Ersatz.
- 1 CSS-Pixel entspricht 1 Punkt. Referenzbreite ist 390 pt (iPhone 15/16).
- Safe Areas beachten, der Hintergrund reicht aber unter Statusleiste und Home-Indikator.
- Texte (alle deutschen Beschriftungen) wörtlich aus der Web-App übernehmen.
- Zustände wie leer, aktiv, erledigt, gedrückt, deaktiviert genauso darstellen wie im Web.
- Animationen nur, wenn die Web-App sie auch hat, mit derselben Dauer.

### 2.4 Referenz-Screenshots und Prüfung
1. Erzeuge Referenz-Screenshots der Web-App bei 390 × 844 px, Skalierung 3, für jede Ansicht und jeden wichtigen Zustand (leer, mit Beispieldaten, Timer läuft, Dialoge). Z. B. mit Playwright. Ablage: `shared/design/reference/<ansicht>-<zustand>.png`.
2. Die Beispieldaten kommen aus `shared/fixtures/export-sample.json`, damit beide Apps dieselben Inhalte zeigen.
3. Mache in der iOS-App Simulator-Screenshots mit demselben Zustand (`xcrun simctl io booted screenshot`), Gerät iPhone 15 oder 16, Ablage `ios/design-check/`.
4. Vergleiche beide Bilder genau: Farben, Abstände, Schriftgrößen, Gewichte, Radien, Linien, Ausrichtung. Erlaubte Abweichung: höchstens 1 pt, außer Systemelemente (Statusleiste, Home-Indikator).
5. Eine Ansicht gilt erst als fertig, wenn der Vergleich passt. Liste Abweichungen, die du nicht beheben kannst, ausdrücklich auf.

## 3. Architektur
```
ios/
├── project.yml                 XcodeGen-Konfiguration (Projekt wird daraus erzeugt)
├── LifeDashboard/              App-Target
│   ├── App/                    Einstieg, Navigation, Abhängigkeiten
│   ├── Design/                 Theme.swift, wiederverwendbare Komponenten
│   ├── Features/               Today, Quests, Focus, Habits, Week, Profile
│   └── Resources/              Assets, shared/ als Ordnerverweis
├── Packages/
│   └── LifeCore/               lokales Swift-Package ohne UI
│       ├── Sources/LifeCore/   Modelle, Regeln, Event-Log, Merge, Export/Import
│       └── Tests/LifeCoreTests/
└── LifeDashboardTests/         UI-nahe Tests
```
- **LifeCore** enthält alles ohne Oberfläche: Modelle, Regeln, GRDB-Zugriff, Export/Import. Es lässt sich mit `swift test` schnell testen, ohne Simulator.
- Zustand mit `@Observable`. Kein weiteres Framework außer GRDB (Swift Package Manager).
- Xcode-Projekt über **XcodeGen** (`project.yml`), damit Agents es als Text ändern können. Alternative: das Projekt einmal von Hand in Xcode anlegen.
- Zeit und UUIDs über eine zentrale Funktion erzeugen, damit später Hybrid Logical Clocks möglich sind und Tests Zeit festlegen können.

## 4. Datenmodell und Regeln (identisch zur Web-App)
- Entitäten, Felder und Regeln wie in `AGENTS.md` und `shared/schema/`. Jede Entität hat `id` (UUID), `createdAt`, `updatedAt`, `deletedAt`. Löschen nur über `deletedAt`.
- Event-Log nur anhängen. XP, Level, Münzen und Streaks werden **berechnet**, nie gespeichert.
- Zahlenwerte aus `shared/config/rules.json` lesen, nicht im Code festschreiben.
- Datumsformat, Feldnamen und Schreibweise müssen exakt dem Export-Format der Web-App entsprechen (ISO-8601-Zeitstempel, `schemaVersion`). Lies dazu `shared/schema/` und den Export-Code in `web/`.
- Findest du Lücken oder Widersprüche im Schema, **melde sie, statt sie still zu lösen**. Änderungen am Schema immer erst in `shared/` und in der Web-App, dann in iOS.

## 5. Schritte
Jeder Schritt endet mit grünen Tests, einem Commit und (bei Oberfläche) bestandenem Design-Vergleich.

**Schritt 0: Vorbereitung in `shared/`**
- `shared/design/tokens.json` und Referenz-Screenshots erzeugen (siehe 2.2 und 2.4).
- Prüfen, dass `shared/schema/`, `shared/config/rules.json` und `shared/fixtures/` vollständig sind: Regeln (XP, Level, Streaks, Joker) und ein Beispiel-Export. Fehlendes ergänzen, mit der Web-App abgleichen.
- Fertig, wenn die Web-Tests dieselben Fixtures lesen und bestehen.

**Schritt 1: Projekt aufsetzen**
- `ios/` mit XcodeGen, App-Target, LifeCore-Package, GRDB als Abhängigkeit. App-Name "Life Dashboard".
- `shared/` als Ordnerverweis einbinden.
- Fertig, wenn App und leere Tests im Simulator bauen und laufen.

**Schritt 2: Regeln in LifeCore**
- XP, Level, Münzen, Streaks (tage- und wochenbasiert, Joker) als reine Funktionen.
- Tests lesen die Fixtures aus `shared/fixtures/rules/`. Jeder Fall der Web-Tests muss auch hier bestehen.
- Fertig, wenn `swift test` alle Fixtures besteht.

**Schritt 3: Design-System und App-Rahmen**
- `Theme.swift` aus `tokens.json`, Komponenten (Karte, Button, Eingabefeld, Fortschrittsbalken, Dialog, Leerzustand), eigene untere Leiste, leere Ansichten Heute, Quests, Woche, Profil.
- Fertig, wenn Rahmen und Leiste im Design-Vergleich zur Web-App passen.

**Schritt 4: Datenhaltung**
- GRDB-Tabellen mit Migrationen, Event-Store, Berechnung der abgeleiteten Werte, Beispieldaten laden.
- Fertig, wenn Tests Speichern, Laden, Löschen über `deletedAt` und die Berechnung aus Ereignissen abdecken.

**Schritt 5: Funktionen, jeweils mit Design-Vergleich**
1. Fokus-Timer: 15/5 oder 25/5, Mini-Start (5 Min), Ablenkungszettel. Läuft über Startzeitstempel. Lokale Benachrichtigung am Ende, Erlaubnis erst beim ersten Start abfragen.
2. Quests mit Schritten (Schritte sind eigene Einträge), XP und Münzen.
3. Habits mit Streaks, Wochenzielen und Joker.
4. Heute: Termine, nächste Quest, "Fokus starten", Habits des Tages.
5. Woche: Termine, Wochenziele, Fortschritt. Termine anlegen, ändern, löschen.
6. Profil: Level, Münzen, Belohnungen einlösen, Wochenziele.
7. Kleiner machen: Fenster mit Leitfragen aus `shared/content/split-prompts.json`, als eigenes Bottom Sheet im Design der Web-App (kein Standard-`.sheet`), Texte und Ablauf wörtlich wie im Web, Ereignis `quest_split`. Beschreibung im Abschnitt "Kleiner machen" der `AGENTS.md`.
8. Hilfe bei Blockaden: Entscheidungsbaum aus `shared/content/blockers.json`, Texte und Ablauf wörtlich wie im Web, Ereignisse `blocker_reported` und `blocker_help_used`. Die Aktion `split_quest` öffnet "Kleiner machen".
9. Kompass: Mein Warum, berechnete Erfolgszahlen, Wegmarken, Kleiner Neustart, "Willkommen zurück" und die Ansicht "Ich habe den Faden verloren". Beschreibung im Abschnitt "Kompass" der `AGENTS.md`. Einen Brief an das spätere Ich gibt es nicht.

**Schritt 6: Export und Import**
- JSON-Export und -Import nach `shared/schema/`, Teilen über das iOS-Teilen-Menü und Dateiauswahl.
- Rundlauf-Test: Export aus der Web-App, Import in iOS und umgekehrt ergeben gleiche berechnete Werte (Level, Münzen, Streaks).
- Fertig, wenn `shared/fixtures/export-sample.json` in iOS geladen die gleichen Zahlen ergibt wie im Web.

**Schritt 7: Feinschliff**
- App-Icon (schlicht, dunkel, Akzentfarbe), Fehler- und Leerzustände, Tastatur und Safe Areas, Verhalten im Hintergrund.
- Haptik und weitere iOS-Extras nur nach Rückfrage, weil sie vom Web abweichen.

Danach folgt der Sync mit eigenem Plan.

## 6. Arbeitsregeln für Agents
- Kleine Schritte, nach jedem funktionierenden Teil committen. Eine Ansicht oder Funktion pro Aufgabe.
- Vor dem Commit ausführen: `swift test` im Ordner `ios/Packages/LifeCore`, und `xcodebuild test` für das App-Projekt (Simulator iPhone 16).
- Nichts im Ordner `web/` ändern, außer die Abstimmung mit `shared/` verlangt es. Dann klar angeben, was und warum.
- Regeln oder Zahlen ändern: zuerst die Fixture in `shared/` anpassen, dann beide Apps.
- Keine zusätzlichen Pakete außer GRDB ohne Rückfrage.
- Bei Unklarheiten zu Design, Verhalten oder Daten **nachfragen**, statt zu raten. Beim Design gilt immer die Web-App.
- Am Ende jeder Aufgabe kurz berichten: was fertig ist, was der Vergleich ergeben hat, was offen bleibt.

## 7. Annahmen (bei Bedarf ändern)
- iPhone, Hochformat, iOS 17 oder neuer, Xcode 16 oder neuer
- Mac mit Xcode ist vorhanden. Auf dem eigenen iPhone läuft die App mit einer kostenlosen Apple-ID (Signatur gilt dann nur 7 Tage). Für TestFlight und App Store braucht es das bezahlte Entwicklerprogramm.
- Bundle-ID: noch festzulegen, z. B. `de.example.lifedashboard`