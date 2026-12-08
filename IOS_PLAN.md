# Plan: iOS-App (SwiftUI) für das Life Dashboard

Dieser Plan ist die **Arbeitsanweisung für Agents, die die iOS-App bauen**. Er ergänzt `AGENTS.md`.
Bei Widersprüchen gilt:

1. **Der Code der Web-App (`web/src/`) ist die Quelle der Wahrheit** für Design, Texte und Verhalten.
2. Dieser Plan für alles, was die iOS-App betrifft. In Abschnitt 2 sind die Design-Werte schon aus
   dem Web-Code ausgelesen und festgehalten.
3. `AGENTS.md` für Grundidee, Datenmodell und Regeln.

Die Web-App ist die **Referenz**. Wenn sich Web und iOS unterscheiden, ist iOS falsch, außer die
Nutzerin/der Nutzer entscheidet anders.

---

## 1. Ziel und Rahmen

- Native iPhone-App mit **denselben Funktionen, Regeln, Daten und demselben Aussehen** wie die Web-App in `web/`.
- SwiftUI, mindestens iOS 17, nur iPhone im Hochformat (iPad und Querformat später).
- Lokale Speicherung in SQLite über GRDB, kein Konto, kein Backend.
- Nicht Teil dieses Plans: der P2P-Sync (WebRTC). Er bekommt später einen eigenen Plan. Datenmodell und Export-Format müssen dafür aber schon passen.
- **Nur Light Mode** (`UIUserInterfaceStyle = Light` in der Info.plist, `preferredColorScheme(.light)`). Es gibt kein Dark-Theme, keinen Umschalter.

## 2. Design-Spezifikation (aus dem Web-Code ausgelesen, Stand jetzt)

Quelle: `web/src/assets/main.css` (Design-Tokens und globale Komponenten) und die scoped Styles in
`web/src/views/*.vue` und `web/src/components/*.vue`. Designprinzip des Web: **„Nothing"-Stil** —
bone-farbene Fläche, schwarze Tinte, Struktur durch **gepunktete Linien statt Karten**, keine
Schatten, keine Gradients, fast eckig (Radius 3 px). Rot ausschließlich für Aktionen, Gelb
ausschließlich für „Energie/Erfolg".

### 2.1 Farben

| Token | Wert | Verwendung |
|---|---|---|
| `bg` | `#f3f1ea` | Hintergrund (App, Bottom-Nav) |
| `bg-raised` | `#fbfaf7` | Eingabefelder, Checkboxen |
| `ink` | `#131311` | Primärer Text, Buttons-Primary, Fokus-Bar-Hintergrund, h2/h3 |
| `ink-2` | `#55534e` | Gedämpfter Text (`.muted`), Ghost-Buttons |
| `ink-3` | `#8a877f` | Sehr gedämpft (`.faint`), inaktive Nav-Punkte, gestrichene Inhalte |
| `line` | `#d9d5ca` | Gepunktete Linien (1 px), Inputs-Rand (1 px durchgezogen), Bottom-Nav-Oberkante |
| `red` | `#d71921` | Aktion (Haupt-Buttons, Fokus-Zeit, aktiver Nav-Punkt, aktive Chips, Checkbox-Häkchen) |
| `red-ink` | `#b3141b` | Hover auf Rot |
| `yellow` | `#f0b429` | „Energie": „Mini gesichert", Pause-Zeit, „Erledigt"-Button bei Habits, Erholungs-Chip |

Spezialwerte in der Fokus-Bar (dunkler Balken, invertiert):
Text auf Ink = `#f3f1ea` bzw. `rgba(243, 241, 234, 0.7/0.85/0.9/0.45)`; Eingabefeld dort:
Hintergrund `rgba(243,241,234,0.08)`, Rand `rgba(243,241,234,0.25)`.

Weitere (aus Komponenten): Drag-over-Lane `rgba(215,25,33,0.035)`, Button-Hover `rgba(19,19,17,0.06)`,
Primary-Hover `#2c2b27`.

### 2.2 Maße, Typografie, Layout

- **Abstände:** 4 / 8 / 12 / 16 / 24 / 32 px (`space-1` … `space-6`).
- **Radius:** 3 px überall (fast eckig). Checkbox: 7 px. Chip-Punkt und Nav-Punkt: Kreis (5–6 px).
- **Bottom-Nav:** Höhe 58 px, Hintergrund `bg`, Oberkante 1 px durchgezogen `line`, unten
  Safe-Area-Inset. 4 Einträge: Heute · Quests · Woche · Profil. Jeder Eintrag: 5 px Punkt (transparent,
  aktiv rot) über 12 px Label. Inaktiv `ink-3`, aktiv `ink` + roter Punkt.
- **Schrift:**
  - Display/Überschriften **und alle Zahlen**: **Space Grotesk Variable** — im Web über das Paket
    `@fontsource-variable/space-grotesk` geladen. Für iOS: dieselbe Font-Datei aus dem Paket
    (`node_modules/@fontsource-variable/space-grotesk`) als Resource in die App einbinden und
    registrieren. Tabular-Nums für alle Zahlen (`fontVariantNumeric: .tabularNumbers`).
  - Fließtext: System-Font (Web nutzt `system-ui`; auf iOS entspricht das SF Pro).
  - Größen: sm 13 · base 15 · input 16 · lg 18 · xl 30 px; h1 30/700, h2 16/600, h3 16/600 (Display-Font,
    letter-spacing −0.015em); kleine Labels/Zeiten 11–14 px.
- **Hauptinhalt:** maximale Breite 880 px, zentriert, Padding 24 px oben/unten, 16 px seitlich
  (mobil), unten Platz für die 58 px-Nav + Safe Area.
- **Touch-Ziele:** mindestens 44 × 44 px überall (Rows, Buttons, Checkbox-Zeilen).
- **Sektionen:** durch `border-top: 1px dotted var(--line)` getrennt, Padding 24 px vertikal, h2
  mit 12 px Abstand darunter. **Keine Karten, keine Schatten, keine Box-Hintergründe** — Ausnahmen
  sind nur: Kategorien-Lanes (dotted 1 px Rand), Kategorie-Chips-Liste (durchgezogener 1 px Rand),
  Modal (eigenes Panel).

### 2.3 Komponenten (1:1 aus dem Web übernehmen)

- **Buttons** (min. Höhe 44 px, Radius 3, Rand 1.5 px, Padding 0 16):
  - Standard: transparent, Rand `ink`, Text `ink`.
  - `--primary`: Fläche `ink`, Text `bg`, Gewicht 600.
  - `--action` (rot, für echte Aktionen wie „Fokus starten", „Abschließen", „Pause starten"): Fläche
    `red`, Text weiß, Gewicht 600.
  - `--ghost`: ohne Rand, Text `ink-2`.
  - `size-chip` / `weekday-chip` / `mode-chip`: Standard-Button, aktiv mit rotem Rand + rotem Text + 600.
  - `icon-button`: 44 × 44, ohne Rand, Pencil-Icon (`PencilIcon.vue` als SVG-Pfad übernehmen), Hover rot.
  - Deaktiviert: Opacity 0.35.
- **Eingabefelder:** Hintergrund `bg-raised`, Rand 1 px `line`, Radius 3, Padding 8/12, Mindesthöhe
  44, Schriftgröße 16. Fokus-Ring: 2 px `red`, Offset 2.
- **Checkbox/Radio:** 22 × 22 (in Listen: 20 × 20), Rand 1.5 px `ink`, Radius 7. Gecheckt: Fläche
  `red`, weißer Häkchen-SVG (14 px, stroke 2.2, rund). Radio gecheckt: roter Innenpunkt (Ø 10) auf `bg-raised`.
- **Chips (Kategorien):** 12 px Text, `ink-2`, davor 6 px Punkt. Punkt-Farben: Uni `ink`, Lernen
  `ink-2`, Job `ink-3`, Erholung `yellow`, Zeit zu zweit `red`. Ein Block kann eine eigene
  Punktfarbe (`block.color`) setzen — übernehmen.
- **Zeilen (Termine, Habits, Quests):** flexibel, `border-bottom: 1px dotted var(--line)`, letzte
  Zeile ohne Linie, Mindesthöhe 44, Padding 8 vertikal. Erledigt: Text `ink-3` + durchgestrichen.
  „Vorschlag"-Badge: 11 px, Rand 1 px dotted `ink-3`, Radius 3, Padding 2/8.
- **Fokus-Bar** (nur sichtbar während Session/Pause, fixiert **oben**): Fläche `ink`, Text `bg`,
  Padding 8/16 + Safe-Area oben. Zeit 28 px/700 in `red` (Pause: `yellow`), tabular. Mobile: Meta-Spalte
  ausgeblendet, Notiz-Input (Platzhalter „Ablenkung? Kurz notieren …"), „Beenden"-Button mit Rand
  `bg`. Offene Ablenkungs-Notizen als kleine dotted-Outline-Chips (12 px, Padding 4/10), Tap =
  erledigt (durchgestrichen). Während der Session bekommt der Inhalt oben ~140 px Extra-Abstand.
- **Modals:** Backdrop, zentriertes Panel (`.modal`), Titel (h2), Text, Actions-Zeile mit
  `--action` + `--ghost`. Drei Stück: FocusStartModal („Kurz bereit machen" mit abhakbaren
  Erinnerungen), FocusBreakModal („Zeit für eine Pause" / „Pause vorbei"), QuestEditModal
  (Titel, Größe, Fälligkeit, Kategorie, Speichern/Abbrechen).
- **AppSpinner:** Ladespinner, erscheint erst nach 400 ms Ladezeit.
- **Fortschrittsbalken** (Wochenziele, Level): schmale Leiste, Füllung `ink` (genaue Höhe/Farbe in
  `WeekView.vue` / `ProfileView.vue` nachlesen).
- **Wochenkalender:** Zeitraster (Stunden-Gutter 12 px `num`-Labels, Stunde ≈ 44 px — Wert in
  `WeekView.vue` prüfen), Ereignisse als Blöcke mit Kategorie-Punktfarbe, „Vorschlag" gedimmt,
  erledigt durchgestrichen, „Jetzt"-Linie. Mobil: **Tages-Pager** (‹ Tag ›), nicht die Wochenansicht.

### 2.4 Ansichten und ihre Texte

Alle deutschen Texte **wörtlich** aus den Vue-Dateien übernehmen, inklusive Leerzustände
(„Keine Termine heute — der Tag gehört dir.", „Alle Quests erledigt. Neue anlegen oder einen
gemütlichen Abend machen." usw.) und Platzhalter („Übungsblatt 3, Aufgabe 1", „Kleiner Schritt …",
„Neue Kategorie, z. B. Uni").

| Ansicht | Web-Datei | Inhalt |
|---|---|---|
| Heute | `TodayView.vue` | h1 = langes Datum („Montag, 16. Juni"), Sektionen: Termine, Quests (nächste Quest + XP + Stift + „N offene Quests"), Habits (max. 5 sichtbar, unchecked zuerst, Overflow-Hinweis, Joker-Button, „Abhaken"/„Erledigt"-Button), Fokus (`FocusCard.vue`: Modus-Chips 15/5 bzw. 25/5, großer roter Start-Button, Hinweis „Schon 5 Minuten zählen. Abschweifen gibt keinen Punktabzug.") |
| Quests | `QuestsView.vue` | Kategorien-Verwaltung (Input + Liste), Anlege-Form (Titel, Größen-Chips mit XP, Datum, Kategorie, „Anlegen"), Board aus Kategorien-Lanes (Titel + Anzahl, Quests mit XP, ausklappbare Schritte mit Checkboxen, Schritt-Eingabe, „Abschließen" (rot) / „Löschen"). Drag & Drop zwischen Lanes gibt es nur am Desktop — **iOS: Kategorie über den Stift ändern** (das sagt auch der Web-Hint). |
| Woche | `WeekView.vue` | Kopf mit Wochenbereichs-Label und ‹ Heute ›-Nav, Wochenziele (Label + Balken + n/zahl), Termin-Formular (Kategorie, Titel, Start/Ende, Farbe, „Vorschlag"-Checkbox), darunter mobil der Tages-Pager-Kalender |
| Profil | `ProfileView.vue` | Level-Zeile (Badge, XP, Münzen) + Level-Balken, Belohnungen (Name, Kosten, Einlösen), Habits-Verwaltung (Form mit Radio „Wochentage/Wochenziel", Wochentags-Chips „Alle"/Mo–So), Fokus-Routine (abhakbare Erinnerungen, max. 5), Backup (Export/Import) |

### 2.5 Referenz-Screenshots und Prüfung

1. Erzeuge Referenz-Screenshots der Web-App bei **390 × 844 px, Skalierung 3** für jede Ansicht und
   jeden wichtigen Zustand (leer, mit Beispieldaten, Fokus läuft, Fokus-Bar, jedes Modal, overflow
   bei Habits). Z. B. mit Playwright. Ablage: `shared/design/reference/<ansicht>-<zustand>.png`.
2. Beispieldaten aus `shared/` übernehmen, damit beide Apps dieselben Inhalte zeigen.
3. Simulator-Screenshots mit demselben Zustand (`xcrun simctl io booted screenshot`), Gerät iPhone 16 oder 17,
   Ablage `ios/design-check/`.
4. Vergleiche beide Bilder genau: Farben, Abstände, Schriftgrößen, Gewichte, Radien, Linien,
   Ausrichtung. Erlaubte Abweichung: höchstens 1 pt, außer Systemelemente (Statusleiste,
   Home-Indikator).
5. Eine Ansicht gilt erst als fertig, wenn der Vergleich passt. Abweichungen, die sich nicht beheben
   lassen, ausdrücklich auflisten.

### 2.6 Design-Tokens als Datei

Lege `shared/design/tokens.json` an — eine **Abschrift der Werte aus Abschnitt 2** (Farben,
Abstände, Radien, Schriftgrößen, Nav-Höhe, Linien, Animationen: Übergänge 0.15 s ease). Die SwiftUI-
Seite liest sie nicht zur Laufzeit; `Theme.swift` (siehe 3) spiegelt sie 1:1. Jeder Wert in
`tokens.json` muss im Web-Code nachweisbar sein.

## 3. Architektur

```
ios/
├── project.yml                 XcodeGen-Konfiguration (Projekt wird daraus erzeugt)
├── LifeDashboard/              App-Target
│   ├── App/                    Einstieg, Navigation, Abhängigkeiten
│   ├── Design/                 Theme.swift, wiederverwendbare Komponenten (Abschnitt 2.3)
│   ├── Features/               Today, Quests, Focus, Habits, Week, Profile
│   └── Resources/              Assets, Space Grotesk Variable, shared/ als Ordnerverweis
├── Packages/
│   └── LifeCore/               lokales Swift-Package ohne UI
│       ├── Sources/LifeCore/   Modelle, Regeln, Event-Log, Merge, Export/Import
│       └── Tests/LifeCoreTests/
└── LifeDashboardTests/         UI-nahe Tests
```

- **LifeCore** enthält alles ohne Oberfläche: Modelle, Regeln, GRDB-Zugriff, Export/Import. Testbar mit `swift test`, ohne Simulator.
- Zustand mit `@Observable`. Kein weiteres Framework außer GRDB (Swift Package Manager).
- Xcode-Projekt über **XcodeGen** (`project.yml`), damit Agents es als Text ändern können.
- App-Name „Life Dashboard", App-Icon: schlicht, `bg`-Farbe, Tinte als Form.
- Zeit und UUIDs über eine zentrale Funktion erzeugen (Hybrid Logical Clocks später möglich, Tests Zeit festlegen).

## 4. SwiftUI-Umsetzung des Designs — was verboten ist

**Keine Standard-Optik von Apple**, wenn sie vom Web-Design abweicht:

- kein `List`, `Form`, `NavigationStack`-Toolbar, `TabView`-Leiste, `.buttonStyle(.bordered)`, keine SF-Symbols als Ersatz für Web-Icons
- stattdessen `ScrollView` + `LazyVStack`, die Komponenten aus 2.3 und eine **eigene Bottom-Nav** (58 px, Punkt-Indikator) wie im Web
- eigene Buttons, Eingabefelder, Checkboxen (22 px, rot gefüllt mit Häkchen-SVG), Chips, Fortschrittsbalken, Modals (eigener Backdrop, kein `.sheet`-Standard-Look), eigener Spinner
- Navigation: eigene Bottom-Nav mit vier Zuständen, kein Push-Navigation-Stil, keine großen Titel
- Hintergrund reicht unter Statusleiste und Home-Indikator (Safe Areas nur als Abstand, nicht als weiße Fläche)
- Tastatur: keine iOS-typischen Akzentfarben der Controls; Cursor-Akzent und Fokus-Ring rot
- Animationen nur, wo das Web sie hat (Übergänge 0.15 s ease), sonst keine. `prefers-reduced-motion` wird im Web respektiert — in iOS die äquivalente Einstellung beachten.

## 5. Datenmodell und Regeln (identisch zur Web-App)

- Entitäten und Felder wie in `shared/types.ts` und `shared/schema/life-dashboard.schema.v1.json`. Jede Entität hat `id` (UUID), `createdAt`, `updatedAt`, `deletedAt`. Löschen nur über `deletedAt`.
- Event-Log nur anhängen. XP, Level, Münzen und Streaks werden **berechnet**, nie gespeichert. Regeln in `docs/rules.md` und `web/src/rules/`.
- Zahlenwerte aus `shared/config/defaults.json` lesen, nicht im Code festschreiben.
- Datumsformat, Feldnamen und Schreibweise exakt dem Export-Format der Web-App entsprechend (ISO-8601, `schemaVersion`). Dazu `shared/schema/` und `web/src/services/backup.ts` lesen.
- Quest-**Kategorien** sind eigene Einträge mit UUID, Name und Farbe; Quests verweisen per ID (siehe `QuestsView.vue` und `shared/types.ts`).
- Findest du Lücken oder Widersprüche im Schema, **melde sie, statt sie still zu lösen**. Änderungen am Schema immer erst in `shared/` und in der Web-App, dann in iOS.

## 6. Schritte

Jeder Schritt endet mit grünen Tests, einem Commit und (bei Oberfläche) bestandenem Design-Vergleich.

**Schritt 0: Vorbereitung in `shared/`**
- `shared/design/tokens.json` (2.6) und Referenz-Screenshots (2.5) erzeugen.
- Prüfen, dass `shared/schema/`, `shared/config/defaults.json` und `shared/testcases/` vollständig sind und die Web-Tests sie lesen. Fehlendes ergänzen, mit der Web-App abgleichen.

**Schritt 1: Projekt aufsetzen**
- `ios/` mit XcodeGen, App-Target, LifeCore-Package, GRDB als Abhängigkeit. Font-Datei einbinden, Light-Mode-Pflicht, Launch-Screen in `bg`-Farbe (nichts weiß/blitzt).
- `shared/` als Ordnerverweis einbinden.
- Fertig, wenn App und leere Tests im Simulator bauen und laufen.

**Schritt 2: Regeln in LifeCore**
- XP, Level, Münzen, Streaks (tage- und wochenbasiert, Joker, Kategorien-Streaks) als reine Funktionen.
- Tests lesen die Fälle aus `shared/testcases/` (`xp`, `level`, `streaks`). Jeder Fall der Web-Tests (`web/src/rules/*.test.ts`, `web/src/stores/habits.test.ts`) muss auch hier bestehen.
- Fertig, wenn `swift test` alle Fälle besteht.

**Schritt 3: Design-System und App-Rahmen**
- `Theme.swift` aus `tokens.json` (nur dort stehen Farben/Maße), Komponenten aus 2.3, eigene Bottom-Nav, leere Ansichten Heute, Quests, Woche, Profil mit korrekten h1-Titeln.
- Fertig, wenn Rahmen und Leiste im Design-Vergleich (2.5) zur Web-App passen.

**Schritt 4: Datenhaltung**
- GRDB-Tabellen mit Migrationen, Event-Store, Berechnung der abgeleiteten Werte, Seed-Daten wie in `web/src/db/seed.ts`.
- Fertig, wenn Tests Speichern, Laden, Löschen über `deletedAt` und die Berechnung aus Ereignissen abdecken.

**Schritt 5: Funktionen, jeweils mit Design-Vergleich**
1. Fokus-Timer: 15/5 oder 25/5 (Modus-Chips), Mini-Start (5 Min), Ablenkungsnotizen, Fokus-Bar oben, beide Modals. Läuft über Startzeitstempel (sperrfest). Lokale Benachrichtigung am Ende, Erlaubnis erst beim ersten Start abfragen.
2. Quests: Kategorien-Verwaltung, Anlege-Form, Kategorien-Lanes, ausklappbare Schritte, Abschließen/Öffnen/Löschen, Bearbeiten über Stift/Modal. Kein Drag & Drop (Kategorie über Modal).
3. Kleiner machen: Fenster mit Leitfragen aus `shared/content/split-prompts.json`, als eigenes Modal im Design der Web-App (kein Standard-`.sheet`), Texte und Ablauf wörtlich wie im Web, Ereignis `quest_split`, keine XP fürs Aufteilen, Einstieg über den Button an jeder Quest. Beschreibung im Abschnitt "Kleiner machen" der `AGENTS.md`.
4. Habits: Liste im Profil anlegen/ändern/löschen (Wochentage oder Wochenziel, Joker), Abhaken in „Heute" mit Max-5-Logik und Overflow.
5. Heute: Termine des Tages (Erholung/Zeit zu zweit mit Checkbox), nächste Quest, Fokus-Karte, Habits.
6. Woche: Wochenziele, Termin-Formular, Tages-Pager-Kalender (mobil), Termine anlegen/ändern/löschen, „Jetzt"-Linie, „Vorschlag".
7. Profil: Level/Münzen/Balken, Belohnungen einlösen/anlegen/löschen, Fokus-Routine, Backup.

**Schritt 6: Export und Import**
- JSON-Export und -Import nach `shared/schema/`, Teilen über das iOS-Teilen-Menü und Dateiauswahl.
- Rundlauf-Test: Export aus der Web-App, Import in iOS und umgekehrt ergeben gleiche berechnete Werte (Level, Münzen, Streaks).

**Schritt 7: Feinschliff**
- Fehler- und Leerzustände wörtlich aus dem Web, Tastaturverhalten, Safe Areas, Hintergrundverhalten (Timer sperrfest), Ladespinner ab 400 ms.
- Haptik und weitere iOS-Extras nur nach Rückfrage, weil sie vom Web abweichen.

Danach folgt der Sync mit eigenem Plan.

## 7. Arbeitsregeln für Agents

- Kleine Schritte, nach jedem funktionierenden Teil committen. Eine Ansicht oder Funktion pro Aufgabe.
- Vor dem Commit ausführen: `swift test` in `ios/Packages/LifeCore`, und `xcodebuild test` für das App-Projekt (Simulator iPhone 16 oder 17).
- Auf dem Windows-Arbeitsrechner (ohne Xcode): `swift test` braucht einmalig eine lokale SQLite-Entwicklungsumgebung. Header nach `C:/Users/danyi/sqlite-dev/include` (sqlite3.h aus der SQLite-Amalgamation) und eine statische `sqlite3.lib` nach `C:/Users/danyi/sqlite-dev/lib`, dann:
  `CPATH="C:/Users/danyi/sqlite-dev/include" SQLITE3_LIB_DIR="C:/Users/danyi/sqlite-dev/lib" swift test`.
  SwiftUI und UserNotifications gibt es dort nicht, die App-Target lässt sich nur auf dem Mac (Xcode) bauen; für Syntaxprüfung genügt `swiftc -parse` über alle Dateien in `ios/LifeDashboard/`.
- **Nichts im Ordner `web/` ändern**, außer die Abstimmung mit `shared/` verlangt es. Dann klar angeben, was und warum.
- Regeln oder Zahlen ändern: zuerst die Testfälle/Werte in `shared/` anpassen, dann beide Apps.
- Keine zusätzlichen Pakete außer GRDB ohne Rückfrage.
- Design-Fragen immer mit dem Web-Code und den Referenz-Screenshots beantworten, nicht mit iOS-Konventionen. Bei echten Unklarheiten **nachfragen**, statt zu raten.
- Am Ende jeder Aufgabe kurz berichten: was fertig ist, was der Design-Vergleich ergeben hat, was offen bleibt.

## 8. Annahmen (bei Bedarf ändern)

- iPhone, Hochformat, iOS 17 oder neuer, Xcode 16 oder neuer
- Mac mit Xcode ist vorhanden. Auf dem eigenen iPhone läuft die App mit einer kostenlosen Apple-ID (Signatur gilt dann nur 7 Tage). Für TestFlight und App Store braucht es das bezahlte Entwicklerprogramm.
- Bundle-ID: noch festzulegen, z. B. `de.example.lifedashboard`
