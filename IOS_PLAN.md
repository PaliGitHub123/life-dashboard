# Plan: iOS-App (SwiftUI) für das Life Dashboard

Dieser Plan ist die **Arbeitsanweisung für Agents, die an der iOS-App arbeiten**. Er ergänzt
`AGENTS.md`. Die App ist **gebaut und im täglichen Gebrauch**; dieser Plan beschreibt deshalb nicht
mehr den Aufbau, sondern den Ist-Stand und die Pflege: Parität mit der Web-App halten, Fehler fixen,
gemeinsame Regeln und Testfälle gemeinsam weiterentwickeln.

Bei Widersprüchen gilt:

1. **Der Code der Web-App (`web/src/`) ist die Quelle der Wahrheit** für Design, Texte und Verhalten.
2. Dieser Plan für alles, was die iOS-App betrifft. In Abschnitt 2 sind die Design-Werte aus dem
   Web-Code ausgelesen und festgehalten.
3. `AGENTS.md` für Grundidee, Datenmodell und Regeln.

Weicht iOS von Web ab, ist iOS falsch, außer die Nutzerin/der Nutzer entscheidet anders.

---

## 1. Ziel und Rahmen

- Native iPhone-App mit **denselben Funktionen, Regeln, Daten und demselben Aussehen** wie die Web-App in `web/`.
- SwiftUI, mindestens iOS 17, nur iPhone im Hochformat (iPad und Querformat später).
- Lokale Speicherung in SQLite über GRDB, kein Konto, kein Backend.
- Nicht Teil dieses Plans: der P2P-Sync (WebRTC). Er bekommt später einen eigenen Plan. Datenmodell und Export-Format müssen dafür aber schon passen.
- **Nur Light Mode** (`UIUserInterfaceStyle = Light` in der Info.plist, `preferredColorScheme(.light)`). Es gibt kein Dark-Theme, keinen Umschalter.

## 2. Design-Spezifikation (aus dem Web-Code ausgelesen)

Quelle: `web/src/assets/main.css` (Design-Tokens und globale Komponenten) und die scoped Styles in
`web/src/views/*.vue` und `web/src/components/*.vue`. Designprinzip des Web: **„Nothing"-Stil** —
bone-farbene Fläche, schwarze Tinte, Struktur durch **gepunktete Linien statt Karten**, keine
Schatten, keine Gradients, fast eckig (Radius 3 px). Rot ausschließlich für Aktionen, Gelb
ausschließlich für „Energie/Erfolg". Die Werte sind in `ios/LifeDashboard/Design/Theme.swift`
gespiegelt; dort und nur dort stehen sie auf der iOS-Seite.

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
| `yellow` | `#f0b429` | „Energie": „Mini gesichert", Pause-Zeit, „Erledigt"-Button bei Habits |

Spezialwerte in der Fokus-Bar (dunkler Balken, invertiert):
Text auf Ink = `#f3f1ea` bzw. `rgba(243, 241, 234, 0.7/0.85/0.9/0.45)`; Eingabefeld dort:
Hintergrund `rgba(243,241,234,0.08)`, Rand `rgba(243,241,234,0.25)`.

Weitere (aus Komponenten): Drag-over-Lane `rgba(215,25,33,0.035)`, Button-Hover `rgba(19,19,17,0.06)`.

### 2.2 Maße, Typografie, Layout

- **Abstände:** 4 / 8 / 12 / 16 / 24 / 32 px (`space-1` … `space-6`).
- **Radius:** 3 px überall (fast eckig). Checkbox: 4 px, 16 × 16. Chip-Punkt und Nav-Punkt: Kreis (5–6 px).
- **Bottom-Nav:** Höhe 58 px, Hintergrund `bg`, Oberkante 1 px durchgezogen `line`, unten
  Safe-Area-Inset. 4 Einträge: Heute · To-dos · Woche · Profil. Jeder Eintrag: 5 px Punkt (transparent,
  aktiv rot) über 12 px Label. Inaktiv `ink-3`, aktiv `ink` + roter Punkt.
- **Schrift:**
  - Display/Überschriften **und alle Zahlen**: **Space Grotesk Variable** — im Web über das Paket
    `@fontsource-variable/space-grotesk` geladen, in iOS als Font-Datei unter
    `ios/LifeDashboard/Resources/Fonts` eingebunden und registriert. Tabular-Nums für alle Zahlen
    (`monospacedDigit()`).
  - Fließtext: System-Font (Web nutzt `system-ui`; auf iOS entspricht das SF Pro).
  - Größen: sm 13 · base 15 · input 16 · lg 18 · xl 30 px; h1 30/700, h2 16/600, h3 16/600 (Display-Font,
    letter-spacing −0.015em); kleine Labels/Zeiten 11–14 px.
- **Hauptinhalt:** maximale Breite 1280 px (`--content-max-width`), zentriert, Padding 24 px oben/unten,
  16 px seitlich (mobil), unten Platz für die 58 px-Nav + Safe Area.
- **Touch-Ziele:** mindestens 44 × 44 px überall (Rows, Buttons, Checkbox-Zeilen).
- **Sektionen:** durch `border-top: 1px dotted var(--line)` getrennt, Padding 24 px vertikal. Viele
  Sektionen sind **auf- und zuklappbar** (Web: `details`/`summary`, iOS: `LDSection(isCollapsible:)`
  mit Chevron) — Profil durchgängig, auf To-dos die Kategorien-Verwaltung und die Kategorie-Spalten.
  **Keine Karten, keine Schatten, keine Box-Hintergründe** — Ausnahmen sind nur: Kategorien-Lanes
  (dotted 1 px Rand), Kategorie-Chips (durchgezogener 1 px Rand), Modal (eigenes Panel).

### 2.3 Komponenten (1:1 aus dem Web übernehmen)

- **Buttons** (min. Höhe 44 px, Radius 3, Rand 1.5 px, Padding 0 16):
  - Standard: transparent, Rand `ink`, Text `ink`.
  - `--primary`: Fläche `ink`, Text `bg`, Gewicht 600.
  - `--action` (rot, für echte Aktionen wie „Fokus starten", „Abschließen", „Pause starten"): Fläche
    `red`, Text weiß, Gewicht 600.
  - `--ghost`: ohne Rand, Text `ink-2`.
  - `weekday-chip` / `mode-chip`: Standard-Button, aktiv mit rotem Rand + rotem Text + 600.
  - `icon-button`: 44 × 44, ohne Rand, Pencil-Icon (SVG-Pfad aus `PencilIcon.vue`), Hover rot.
  - Deaktiviert: Opacity 0.35.
- **Eingabefelder:** Hintergrund `bg-raised`, Rand 1 px `line`, Radius 3, Padding 8/12, Mindesthöhe
  44, Schriftgröße 16. Fokus-Ring: 2 px `red`, Offset 2.
- **Checkbox/Radio:** Checkbox 16 × 16, Rand 1.5 px `ink`, Radius 4. Gecheckt: Fläche `red`, weißes
  Häkchen-SVG. Radio gecheckt: roter Innenpunkt (Ø 10) auf `bg-raised`.
- **Chips (Kategorien):** 12 px Text, `ink-2`, davor 6 px Punkt. Punkt-Farben: Uni `ink`, Lernen
  `ink-2`, Job `ink-3`, Erholung `yellow`, Zeit zu zweit `red`. Ein Block kann eine eigene
  Punktfarbe (`block.color`) setzen — übernehmen.
- **Zeilen (Termine, Habits, To-dos):** flexibel, `border-bottom: 1px dotted var(--line)`, letzte
  Zeile ohne Linie, Mindesthöhe 44, Padding 8 vertikal. Erledigt: Text `ink-3` + durchgestrichen.
  „Vorschlag"-Badge: 11 px, Rand 1 px dotted `ink-3`, Radius 3, Padding 2/8.
- **Fokus-Bar** (nur sichtbar während Session/Pause, fixiert **oben**): Fläche `ink`, Text `bg`,
  Padding 8/16 + Safe-Area oben. Zeit 28 px/700 in `red` (Pause: `yellow`), tabular, **bleibt in der
  Anzeige bei der Rundenlänge stehen** (15:00 bzw. 25:00), das Session-Ende wird trotzdem aus der
  echten Zeit erkannt. Mobile: Meta-Spalte ausgeblendet, Notiz-Input (Platzhalter „Ablenkung? Kurz
  notieren …"), „Beenden"-Button mit Rand `bg`. Offene Ablenkungs-Notizen als kleine
  dotted-Outline-Chips (12 px, Padding 4/10), Tap = erledigt (durchgestrichen).
- **Modals:** Backdrop, zentriertes Panel (`.modal`), Titel (h2), Text, Actions-Zeile mit
  `--action` + `--ghost`. Fünf Stück: FocusStartModal („Kurz bereit machen" mit abhakbaren
  Erinnerungen), FocusBreakModal („Zeit für eine Pause" / „Pause vorbei"), QuestEditModal
  (Titel Pflicht, Kategorie), QuestSplitModal („Kleiner machen"), HabitEditModal.
- **AppSpinner:** Ladespinner, erscheint erst nach 400 ms Ladezeit.
- **Fortschrittsbalken** (Wochenziele): schmale Leiste (6 px, Füllung `yellow`, Fläche `bg-raised`,
  1 px `line`-Rand, Kapsel-Form) — Werte in `WeekView.vue` / `Theme.swift` nachlesen.
- **Kalender:** Zeitraster (Stunden-Gutter 48 px, 12 px `num`-Labels, Stunde = 46 px), Ereignisse als
  Blöcke mit Kategorie-Punktfarbe, „Vorschlag" mit dotted Rand und transparenter Fläche, erledigt
  durchgestrichen, „Jetzt"-Linie (rot, 1.5 px + Punkt). Überlappende Ereignisse stapeln sich um
  16 px nach unten versetzt, nur die unterste Karte eines Stapels zeigt die Uhrzeit. Mobil und
  Desktop: **Tages-Pager** (‹ Tag ›) mit Ein-Tages-Kalender.

### 2.4 Ansichten und ihre Texte

Alle deutschen Texte **wörtlich** aus den Vue-Dateien übernehmen, inklusive Leerzustände
(„Keine Termine heute — der Tag gehört dir.", „Alle To-dos erledigt. Neue anlegen oder einen
gemütlichen Abend machen." usw.) und Platzhalter („Übungsblatt 3, Aufgabe 1",
„Neue Kategorie, z. B. Uni"). Ton nach `HUMANIZER.md`.

| Ansicht | Web-Datei | Inhalt |
|---|---|---|
| Heute | `TodayView.vue` | h1 = langes Datum, ggf. „Willkommen zurück" nach 3 Tagen ohne Ereignis, Sektionen: Termine (Erholung/Zeit zu zweit abhakbar), Wochenziele heute (Prognose aus `goalForecast.ts`), Habits (Joker-Button, Abhaken), Fokus (`FocusCard.vue`: Modus-Chips 15/5 bzw. 25/5, großer roter Start-Button, Hinweis „Schon 5 Minuten zählen. Abschweifen gibt keinen Punktabzug.") |
| To-dos | `QuestsView.vue` | Kategorien-Verwaltung als zugeklapptes Aufklappmenü (Input + Liste, Reihenfolge per Ziehen), Anlege-Form (Titel, Kategorie-Dropdown), Kategorie-Spalten als zugeklappte Aufklapper, Desktop einspaltig in voller Breite, To-dos mit Titeln, aufklappbar mit „Abschließen"/„Kleiner machen"/„Löschen", Bearbeiten über Stift/Modal (Titel Pflicht + Kategorie). „Kleiner machen" sammelt im selben Fenster einen ersten Schritt und optional weitere Schritte; der erste Schritt lässt sich bis zu zweimal verkleinern und direkt mit einem 5-Minuten-Start verbinden. Drag & Drop zwischen Spalten gibt es nur am Desktop — **iOS: Kategorie über den Stift ändern** (das sagt auch der Web-Hint). |
| Woche | `WeekView.vue` | Kopf mit Wochenbereichs-Label und ‹ Heute ›-Nav („Heute" springt auf den heutigen Tag, nicht auf Montag), Wochenziele (editierbar, abhakbar, mit Terminen verknüpfbar), Termin-Formular (Titel Pflicht, Start/Ende, Farbe, Wiederholung, „Vorschlag"-Checkbox), darunter der Tages-Pager-Kalender mit Legende |
| Profil | `ProfileView.vue` | Aufklapp-Sektionen: Mein Kompass (Einstieg + „Ich habe den Faden verloren"), Kleiner machen (erste Frage, Verkleinerungsfrage und Vorschläge editierbar), Habits-Verwaltung (Form mit Radio „Wochentage/Wochenziel", Wochentags-Chips „Alle"/Mo–So), Fokus-Routine (Erinnerungen, max. 5), Backup (Export/Import). Kein Level, keine Münzen, keine Belohnungen. |
| Kompass | `CompassView.vue`, `CompassLostView.vue` | Mein Warum (3 Felder mit editierbaren Fragen), Das habe ich schon geschafft (berechnete Zahlen), Zwischenziele, Kleiner Neustart (FunTask + 15-Minuten-Runde); die „Faden verloren"-Ansicht nur lesend |

### 2.5 Design-Abgleich

Einen automatischen Screenshot-Vergleich gibt es nicht (`shared/design` wurde nie angelegt). Der
Abgleich läuft manuell: die betroffene Stelle in der Web-App (Browser, mobil 390 px und Desktop) und
in der iOS-App (Simulator oder Gerät) nebeneinander legen und Farben, Abstände, Schriftgrößen,
Gewichte, Radien, Linien und Ausrichtung vergleichen. Design-Fragen immer mit dem Web-Code
beantworten, nicht mit iOS-Konventionen.

## 3. Architektur

```
ios/
├── project.yml                 XcodeGen-Konfiguration (Projekt wird daraus erzeugt)
├── LifeDashboard/              App-Target
│   ├── App/                    AppModel.swift (zentraler @Observable-Zustand), LifeDashboardApp.swift
│   ├── Design/                 Theme.swift, BottomNav, Komponenten (Abschnitt 2.3), Fokus-Bar und -Modals
│   ├── Features/               Today, Quests, Week, Profile (inkl. Kompass)
│   └── Resources/              Assets, Space Grotesk Variable
├── Packages/
│   └── LifeCore/               lokales Swift-Package ohne UI
│       ├── Sources/LifeCore/   Modelle, Regeln, Event-Log, GRDB-Zugriff, Export/Import
│       └── Tests/LifeCoreTests/
└── LifeDashboardTests/         UI-nahe Tests
```

- **LifeCore** enthält alles ohne Oberfläche: Modelle, Regeln, GRDB-Zugriff, Export/Import. Testbar
  mit `swift test`, ohne Simulator.
- Zustand mit `@Observable` (`AppModel.swift`), von allen Views über `@Environment` gelesen. Kein
  weiteres Framework außer GRDB (Swift Package Manager).
- Xcode-Projekt über **XcodeGen** (`project.yml`), damit Agents es als Text ändern können.
  Bundle-ID: `de.paldanyi.lifedashboard`.
- Zeit und UUIDs über zentrale Funktionen erzeugen (Hybrid Logical Clocks später möglich, Tests
  können Zeit festlegen).

## 4. SwiftUI-Umsetzung des Designs — was verboten ist

**Keine Standard-Optik von Apple**, wenn sie vom Web-Design abweicht:

- kein `List`, `Form`, `NavigationStack`-Toolbar, `TabView`-Leiste, `.buttonStyle(.bordered)`, keine SF-Symbols als Ersatz für Web-Icons
- stattdessen `ScrollView` + `VStack`/`LazyVStack`, die Komponenten aus 2.3 und eine **eigene Bottom-Nav** (58 px, Punkt-Indikator) wie im Web
- eigene Buttons, Eingabefelder, Checkboxen (16 px, rot gefüllt mit Häkchen-SVG), Chips, Fortschrittsbalken, Modals (eigener Backdrop, kein `.sheet`-Standard-Look), eigener Spinner
- Navigation: eigene Bottom-Nav mit vier Zuständen, kein Push-Navigation-Stil, keine großen Titel
- Hintergrund reicht unter Statusleiste und Home-Indikator (Safe Areas nur als Abstand, nicht als weiße Fläche)
- Tastatur: keine iOS-typischen Akzentfarben der Controls; Cursor-Akzent und Fokus-Ring rot
- Animationen nur, wo das Web sie hat (Übergänge 0.15 s ease, Aufklapper im Profil und auf To-dos 0.2 s ease-out), sonst keine. `prefers-reduced-motion` wird im Web respektiert — in iOS die äquivalente Einstellung beachten.

## 5. Datenmodell und Regeln (identisch zur Web-App)

- Entitäten und Felder wie in `shared/types.ts` und `shared/schema/life-dashboard.schema.v5.json`.
  Jede Entität hat `id` (UUID), `createdAt`, `updatedAt`, `deletedAt`. Löschen nur über `deletedAt`
  (erledigte To-dos werden z. B. am nächsten Morgen um 4 Uhr weich gelöscht, `QuestCleanup`).
- Event-Log nur anhängen. XP, Level, Münzen und Streaks werden **berechnet**, nie gespeichert.
  Regeln in `docs/rules.md`, `web/src/rules/` und `ios/Packages/LifeCore/Sources/LifeCore/`.
- Zahlenwerte aus `shared/config/defaults.json` lesen, nicht im Code festschreiben.
- Datumsformat, Feldnamen und Schreibweise exakt dem Export-Format der Web-App entsprechend
  (ISO-8601, `schemaVersion` 5). Dazu `shared/schema/` und `web/src/services/backup.ts` lesen.
- To-do-**Kategorien** sind eigene Einträge mit UUID, Name und `position` für die Reihenfolge;
  To-dos verweisen per ID.
- Findest du Lücken oder Widersprüche im Schema, **melde sie, statt sie still zu lösen**. Änderungen
  am Schema immer erst in `shared/` und in der Web-App, dann in iOS.

## 6. Ist-Stand und Parität

Gebaut und im Paritätsbetrieb: Heute (Termine, Wochenziel-Prognose, Habits, Fokus-Karte,
Willkommen-zurück), To-dos (Kategorien mit Aufklappmenü und Aufklapp-Spalten, Kleiner machen,
4-Uhr-Aufräumregel), Fokus-Timer (Modi, Mini-Start, Pause, Ablenkungszettel, lokale Mitteilungen,
stehende Uhr ab der Rundenlänge), Habits (Streaks, Joker, Umsortieren, iOS-Erinnerungen), Woche
(Wochenziele inkl. abhakbarer und verknüpfter Ziele, Termin-Formular, Tages-Pager-Kalender mit
Stapeln und Jetzt-Linie), Profil (Kompass-Einstieg, Kleiner-machen-Texte, Habits, Fokus-Routine,
Backup), Kompass (Mein Warum, Zahlen, Zwischenziele, Kleiner Neustart, Faden-verloren-Ansicht),
Geführter Rundgang als Sheet, Export/Import (schemaVersion 5).

**Arbeitsweise bei Änderungen:** Erst in der Web-App bauen und committen (`web: …`), dann als
Gegenstück in iOS (`ios: …`), mit denselben Texten und demselben Verhalten. Regeln oder Zahlen
ändern: zuerst die Testfälle/Werte in `shared/` anpassen, dann beide Apps. Neue Features bekommen
in beiden Apps einen Schritt im geführten Rundgang.

## 7. Arbeitsregeln für Agents

- Kleine Schritte, nach jedem funktionierenden Teil committen. Eine Ansicht oder Funktion pro Aufgabe.
- Vor dem Commit ausführen: `swift test` in `ios/Packages/LifeCore`, und `xcodebuild test` für das App-Projekt (Simulator iPhone 16 oder 17).
- Auf dem Windows-Arbeitsrechner (ohne Xcode): `swift test` braucht einmalig eine lokale SQLite-Entwicklungsumgebung. Header nach `C:/Users/danyi/sqlite-dev/include` (sqlite3.h aus der SQLite-Amalgamation) und eine statische `sqlite3.lib` nach `C:/Users/danyi/sqlite-dev/lib`, dann:
  `CPATH="C:/Users/danyi/sqlite-dev/include" SQLITE3_LIB_DIR="C:/Users/danyi/sqlite-dev/lib" swift test`.
  SwiftUI und UserNotifications gibt es dort nicht, das App-Target lässt sich nur auf dem Mac (Xcode) bauen; für Syntaxprüfung genügt `swiftc -parse` über alle Dateien in `ios/LifeDashboard/`.
- **Nichts im Ordner `web/` ändern**, außer die Abstimmung mit `shared/` verlangt es. Dann klar angeben, was und warum.
- Keine zusätzlichen Pakete außer GRDB ohne Rückfrage.
- Design-Fragen immer mit dem Web-Code beantworten, nicht mit iOS-Konventionen. Bei echten
  Unklarheiten **nachfragen**, statt zu raten.
- Am Ende jeder Aufgabe kurz berichten: was fertig ist, was der Design-Abgleich ergeben hat, was offen bleibt.

## 8. Annahmen (bei Bedarf ändern)

- iPhone, Hochformat, iOS 17 oder neuer, Xcode 16 oder neuer
- Mac mit Xcode ist vorhanden. Auf dem eigenen iPhone läuft die App mit einer kostenlosen Apple-ID (Signatur gilt dann nur 7 Tage). Für TestFlight und App Store braucht es das bezahlte Entwicklerprogramm.
- Bundle-ID: `de.paldanyi.lifedashboard`
