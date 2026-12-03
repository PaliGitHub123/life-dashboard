# Life Dashboard (Web-App und iOS-App)

Persönliches Dashboard, das Studium, Job, Erholung und Beziehung gamifiziert.
Ziel: leichter anfangen, dranbleiben, gute Routinen aufbauen, Zeit für sich haben.
Hauptproblem der Nutzerin/des Nutzers: Anfangen und Fokussieren beim Lernen.

## Gesamtprojekt
Es entstehen zwei Apps mit denselben Funktionen: eine **Web-App** (Vue, mobil und Desktop) und eine
**native iOS-App** (SwiftUI). Beide speichern lokal, es gibt kein Konto und kein Backend. Die Daten
werden später per P2P (WebRTC, QR-Kopplung) in beide Richtungen synchronisiert.

**Aktueller Stand: die Web-App ist die Referenz und läuft. Jetzt wird die iOS-App gebaut** — nach
`IOS_PLAN.md`. Sync noch nicht umsetzen. Das Datenmodell und die Regeln sind schon so gebaut, dass
Sync später ohne Umbau möglich ist (siehe Abschnitt "Sync" und "Datenmodell").

## Tech-Stack
- Vue 3 (Composition API, `<script setup>`), Vite, TypeScript (strict)
- Pinia für den Zustand, Vue Router für die Navigation
- Dexie (IndexedDB) für lokale Speicherung, kein Backend, kein Konto
- Vitest für Tests der Regeln (XP, Level, Streaks)
- Kein UI-Framework, eigenes schlichtes CSS mit CSS-Variablen
- Space Grotesk Variable für Überschriften und Zahlen (Paket `@fontsource-variable/space-grotesk`)
- Code und Bezeichner auf Englisch, Oberfläche auf Deutsch

## Ordnerstruktur
```
life-dashboard/
├── web/                 Vue-App (jetzt)
├── ios/                 SwiftUI-App (später, noch nicht anlegen)
├── shared/              gemeinsame Vereinbarungen, kein gemeinsamer Code
│   ├── schema/          JSON-Schema für Export und Sync (versioniert)
│   ├── config/          defaults.json mit XP-Werten, Level-Formel, Münzen
│   ├── testcases/       Testfälle für beide Apps (xp, level, streaks)
│   └── design/          tokens.json und Referenz-Screenshots für die iOS-App (siehe IOS_PLAN.md)
├── docs/                Regeln, späterer Sync-Ablauf
└── AGENTS.md
```
Regeln (XP, Level, Streaks) liegen als reine Funktionen in `web/src/rules/`, ohne Abhängigkeit
zu Vue oder Dexie. Die **Zahlenwerte** stehen nicht im Code, sondern in `shared/config/defaults.json`.
Die Tests in `web/` lesen ihre Testfälle aus `shared/testcases/`, damit die iOS-App später gegen
dieselben Fälle geprüft werden kann. Neue Regeln immer zuerst als Testfall in `shared/testcases/`
beschreiben.

## Design
- Nur Light Mode, keine Themes, kein Umschalter. `color-scheme: light`, Theme-Color `#f3f1ea`.
- Stil: **Nothing-inspiriert**. Bone-farbene Fläche, schwarze Tinte, fast eckig (Radius 3 px).
  Struktur kommt aus **gepunkteten 1-px-Linien, nicht aus Karten**. Keine Schatten, keine
  Gradients, keine Box-Hintergründe (Ausnahmen: Eingabefelder, Modals, Kategorien-Lanes).
- Farben: Hintergrund `#f3f1ea`, Fläche angehoben `#fbfaf7`, Text `#131311`, gedämpft `#55534e`
  und `#8a877f`, Linien `#d9d5ca`. Rot `#d71921` **ausschließlich für Aktionen** (Haupt-Buttons,
  Fokus-Zeit, aktiver Nav-Punkt, aktive Chips, Checkbox-Häkchen). Gelb `#f0b429` **ausschließlich
  für Energie/Erfolg** („Mini gesichert", Pause-Zeit, „Erledigt", Erholungs-Chip).
- Typografie: Überschriften und **alle Zahlen** in Space Grotesk Variable (tabular), Fließtext
  system-ui. Zahlen nie in der Fließtext-Schrift.
- Übersicht geht vor Deko. Keine Avatare, keine Animationen außer sehr dezenten Übergängen (0,15 s ease).
- Alle Farben und Abstände als CSS-Variablen an einer Stelle (`web/src/assets/main.css`).
- Die maßgebliche, detaillierte Design-Spezifikation für beide Apps steht in `IOS_PLAN.md` Abschnitt 2.

## Mobile und Desktop (beides gleichwertig)
Die Web-App muss auf dem Handy genauso gut nutzbar sein wie am Desktop. Mobile first entwickeln.
- Ein responsives Layout, Breakpoint bei 768 px.
- Unter 768 px: Navigation als **untere Leiste**, einspaltiges Layout, Wochenkalender als Tages-Pager.
- Ab 768 px: Navigation als **linke Seitenleiste**, Inhalt mit maximaler Breite (ca. 880 px), Quest-Board und Wochenkalender dürfen zweispaltig sein.
- Touch-Ziele mindestens 44 × 44 px, Hauptaktionen mit dem Daumen erreichbar.
- Kein horizontales Scrollen, getestet bei 360 px Breite.
- `<meta name="viewport" content="width=device-width, initial-scale=1, viewport-fit=cover">` und Safe-Area-Abstände (`env(safe-area-inset-*)`) für die untere Leiste.
- Schriftgrößen mindestens 16 px in Eingabefeldern (verhindert Zoom auf dem iPhone).
- Der Timer läuft über Zeitstempel (Startzeit speichern), nicht über einen Zähler, damit er korrekt bleibt, wenn der Tab im Hintergrund war oder das Handy gesperrt wurde.
- Später optional: als PWA installierbar. Erst nach den Kernfunktionen.

## Navigation
Heute · Quests · Woche · Profil

## Funktionen in dieser Version
1. **Heute:** Termine des Tages (Erholung und Zeit zu zweit mit Checkbox), nächste Quest, die Fokus-Karte, Habits des Tages (max. 5 sichtbar, unchecked zuerst, Joker-Button).
2. **Quests:** Todos mit XP und Münzen, gruppiert in **frei anlegbare Kategorien** (Name, Farbe, Löschbar — Quests bleiben erhalten). Große Aufgaben lassen sich in kleine Schritte teilen. Kategorie-Zuordnung am Desktop per Drag & Drop, sonst über den Stift. Konkrete Formulierungen fördern (Platzhaltertext: "Übungsblatt 3, Aufgabe 1").
3. **Fokus-Timer:** 15/5 (Standard) oder 25/5. Schon 5 Minuten zählen ("Mini-Start"). Während der Session sitzt eine **Fokus-Leiste oben** (dunkel, invertiert) mit Zeit, Ablenkungszettel zum schnellen Notieren und Abhaken der Notizen. Vor jeder Runde erscheint **"Kurz bereit machen"**: eine individuell pflegbare Fokus-Routine als abhakbare Erinnerungen (im Profil editierbar, max. 5). Abschweifen gibt keinen Punktabzug.
4. **Habit-Tracker mit Streaks:** feste Wochentage oder Wochenziel ("4 von 7"), 1 Joker pro Habit und Woche. Siehe Regeln.
5. **Woche:** Wochenziele mit Fortschrittsbalken, Termin-Formular (Kategorie, Titel, Zeit, eigene Punktfarbe, "Vorschlag"-Status), Wochenkalender am Desktop / Tages-Pager mobil, "Jetzt"-Linie.
6. **Profil:** Level, Münzen, selbst festgelegte Belohnungen (mit Münzen einlösbar), Habit-Verwaltung, Fokus-Routine, JSON-Export und -Import als Backup.

Später: Prüfungs-Countdown, Wochenrückblick, Sync, PWA.

## Regeln
- Erholung und Zeit zu zweit werden eingeplant und abgehakt, aber nie "verdient". Sie geben keine XP, haben aber Streaks.
- Habits: feste Wochentage oder Wochenziel ("4 von 7"). Freie Tage brechen keine Streak.
- Pro Habit 1 Joker pro Woche, der eine Streak rettet.
- Streaks gibt es auch für Lernen, Erholung und Zeit zu zweit.
- Streaks, XP und Münzen werden aus **Ereignissen** berechnet (Event-Log), nicht als Gesamtstand gespeichert. Neue Ereignisse werden nur angehängt.
- Kein Punktabzug, keine Strafen.

### Startwerte (stehen in `shared/config/defaults.json`, leicht änderbar)
| Ereignis | XP |
|---|---|
| Mini-Start (5 Min) | 5 |
| Fokusrunde 15 Min | 10 |
| Fokusrunde 25 Min | 20 |
| Quest klein / mittel / groß | 10 / 20 / 40 |
| Habit abgehakt | 5 |

- Level n braucht insgesamt `100 * n * (n + 1) / 2` XP (Level 1 ab 100, Level 2 ab 300, ...).
- 1 Münze pro 10 XP.
- Wochenziele zum Start: 6 Fokusrunden, 3 Erholungsblöcke, 2 Termine zu zweit.

## Datenmodell
Jede Entität hat `id` (UUID), `createdAt`, `updatedAt`, `deletedAt` (null, solange nicht gelöscht).
Gelöscht wird nur durch Setzen von `deletedAt`. Das ist für den späteren Sync wichtig.
Entitäten: Quest, QuestStep, Habit, FocusSession, DistractionNote, ScheduleBlock, Reward, Event.
Export-Format: JSON mit `schemaVersion`. Schema in `shared/` ablegen.

## Wochenplan (Beispieldaten, editierbar)
| Tag | Uni | Job (Vorschlag, nicht bestätigt) |
|---|---|---|
| Mo | 08:15-11:45 | 12:30-18:30 |
| Di | 08:15-13:15 | 14:00-17:00 |
| Mi | 11:45-17:15 | frei |
| Do | 08:15-14:00 oder 12:30-15:00 (wechselt) | 15:30-18:30 |
| Fr | 08:15-15:30 | frei |

Termine müssen in der App anlegbar, änderbar und löschbar sein. Der Plan oben dient nur als Startdaten.

## iOS-App (jetzt, Details in `IOS_PLAN.md`)
- SwiftUI, lokale Speicherung in SQLite (GRDB), gleiche Funktionen, **exakt dasselbe Design** wie die
  Web-App: nur Light Mode, Nothing-Stil, gepunktete Linien statt Karten, keine Apple-Standard-Optik.
- Eigenes Xcode-Projekt in `ios/`. Es nutzt `shared/` als Ordnerverweis (Schema, `defaults.json`, Testfälle).
- Die Regeln werden in Swift nachgebaut und gegen dieselben Testfälle in `shared/testcases/` geprüft.
- Dasselbe Export-Format wie die Web-App, damit Daten zwischen beiden übertragbar sind.
- Wie die App aufgebaut wird und wie der Design-Vergleich abläuft: siehe `IOS_PLAN.md`.

## Sync (später, beim Datenmodell mitdenken)
- Übertragung: WebRTC, Kopplung per QR-Code (Desktop zeigt Angebot, iPhone antwortet). Ohne Webcam optional ein kleiner Signaling-Server, der keine Daten speichert.
- Beide Richtungen. Beim Zusammenführen gilt:
  1. **Ereignisse** (XP, Fokusrunden, Habit-Abhakungen) werden nur angehängt. Beide Listen werden vereinigt, Duplikate fallen über die UUID weg.
  2. **Bearbeitete Einträge** werden pro Feld nach `updatedAt` gemischt, die neuere Änderung gewinnt. Dafür muss jedes Feld einzeln änderbar sein.
  3. **Gelöscht gegen bearbeitet:** der spätere Zeitpunkt entscheidet. Wurde nach dem Löschen bearbeitet, wird der Eintrag wiederhergestellt.
  4. **Listen** (z. B. Schritte einer Quest) sind eigene Einträge mit eigener UUID und Verweis auf die Quest, keine Arrays in der Quest.
  5. **Abgeleitete Werte** (Level, Münzen, Streaks) werden nie synchronisiert, sondern nach dem Zusammenführen neu berechnet.
- Zeitstempel so speichern, dass später auf Hybrid Logical Clocks umgestellt werden kann (Zeitstempel nur über eine zentrale Funktion erzeugen).
- Merge-Logik als reine Funktion mit Testfällen in `shared/testcases/merge/` (zwei Datenstände rein, erwarteter Stand raus).
- Nach einem Sync ein kleines Protokoll anzeigen, was übernommen wurde.

## Arbeitsweise
- In kleinen Schritten arbeiten, nach jedem funktionierenden Schritt committen.
- Reihenfolge: 1. Projekt aufsetzen, Design-Grundlagen, Navigation (mobil und Desktop). 2. Regeln mit Tests. 3. Datenbank und Event-Log. 4. Heute, Quests, Timer. 5. Habits. 6. Woche. 7. Profil, Export/Import.
- Regeln (XP, Level, Streaks) immer mit Tests.
- Vor größeren Entscheidungen, die hier nicht stehen, kurz nachfragen.
