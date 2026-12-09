# Life Dashboard (Web-App und iOS-App)

Persönliches Dashboard, das Studium, Job, Erholung und Beziehung leichter macht.
Ziel: leichter anfangen, dranbleiben, gute Routinen aufbauen, Zeit für sich haben.
Hauptproblem der Nutzerin/des Nutzers: Anfangen und Fokussieren beim Lernen.

## Gesamtprojekt
Es gibt zwei Apps mit denselben Funktionen: eine **Web-App** (Vue, mobil und Desktop) und eine
**native iOS-App** (SwiftUI). Beide speichern lokal, es gibt kein Konto und kein Backend. Die Daten
werden später per P2P (WebRTC, QR-Kopplung) synchronisiert.

**Beide Apps werden parallel gebaut und im selben Stand gehalten.** Jede Änderung an einer App wird
als Gegenstück in der anderen nachgezogen (Commits als Paare `web: …` und `ios: …`). Der Code der
Web-App ist die Quelle der Wahrheit für Design, Texte und Verhalten. Details zur iOS-App stehen in
`ios/IOS_PLAN.md`.

## Tech-Stack
- Web: Vue 3 (Composition API, `<script setup>`), Vite, TypeScript (strict), Pinia, Vue Router,
  Dexie (IndexedDB), Vitest. Kein UI-Framework, eigenes schlichtes CSS mit CSS-Variablen.
- iOS: SwiftUI, lokale Speicherung in SQLite (GRDB) im lokalen Package `LifeCore`.
- Code und Bezeichner auf Englisch, Oberfläche auf Deutsch.

## Ordnerstruktur
```
life-dashboard/
├── web/                 Vue-App
├── ios/                 SwiftUI-App (Xcode-Projekt, erzeugt aus ios/project.yml)
├── shared/              gemeinsame Vereinbarungen, kein gemeinsamer Code
│   ├── schema/          JSON-Schema für Export und Sync (versioniert)
│   ├── config/          defaults.json mit XP-Werten, Fokus-Modi, Wochenzielen
│   ├── content/         Texte für "Kleiner machen" (für beide Apps)
│   └── testcases/       Testfälle für beide Apps (XP, Level, Streaks, Kompass, …)
├── docs/                Regeln (docs/rules.md), Notizen
├── HUMANIZER.md         Stilregeln für UI-Texte
├── IOS_PLAN.md          Arbeitsanweisung für die iOS-App
└── AGENTS.md
```
Regeln (XP, Level, Streaks) liegen als reine Funktionen in `web/src/rules/` und in
`ios/Packages/LifeCore/Sources/LifeCore/`, ohne Abhängigkeit zu Vue, Dexie oder SwiftUI.
Die **Zahlenwerte** stehen nicht im Code, sondern in `shared/config/defaults.json`.
Die Tests in `web/` und in `LifeCoreTests` lesen ihre Testfälle aus `shared/testcases/`,
damit beide Apps gegen dieselben Fälle geprüft werden. Neue Regeln immer zuerst als
Testfall beschreiben.

## Design
- Heller, "Nothing"-inspirierter Look: knochenfarbiger Hintergrund (`#f3f1ea`), hellere Karten
  (`#fbfaf7`), fast schwarze Tinte (`#131311`) mit grauen Abstufungen (`--ink-2`, `--ink-3`).
- Struktur kommt aus gestrichelten Trennlinien (dotted rules), nicht aus Boxen.
- Rot (`#d71921`) nur für Aktionen, Gelb (`#f0b429`) nur für Energie und Fortschritt.
- Nahezu eckige Radien (3px). Sehr minimalistisch und übersichtlich, Übersicht geht vor Deko.
- Keine Avatare, keine Animationen außer sehr dezenten Übergängen.
- Alle Farben und Abstände als Variablen an einer Stelle (`web/src/assets/main.css`,
  `ios/LifeDashboard/Design/Theme.swift`).

## Mobile und Desktop (beides gleichwertig)
Die Web-App muss auf dem Handy genauso gut nutzbar sein wie am Desktop. Mobile first entwickeln.
- Ein responsives Layout, Breakpoint bei 768 px.
- Unter 768 px: Navigation als **untere Leiste**, einspaltiges Layout.
- Ab 768 px: Navigation als **linke Seitenleiste**, Inhalt mit maximaler Breite.
- Touch-Ziele mindestens 44 × 44 px, Hauptaktionen mit dem Daumen erreichbar.
- Kein horizontales Scrollen, getestet bei 360 px Breite.
- `<meta name="viewport" content="width=device-width, initial-scale=1, viewport-fit=cover">` und
  Safe-Area-Abstände (`env(safe-area-inset-*)`) für die untere Leiste.
- Schriftgrößen mindestens 16 px in Eingabefeldern (verhindert Zoom auf dem iPhone).
- Der Timer läuft über Zeitstempel (Startzeit speichern), nicht über einen Zähler, damit er korrekt
  bleibt, wenn der Tab im Hintergrund war oder das Handy gesperrt wurde.

## Navigation
Heute · To-dos · Woche · Profil. Dazu der Kompass als eigene Seite, erreichbar über das Profil.

## Funktionen in dieser Version
1. **Heute:** Datum als Titel. Termine des Tages (Erholung und Zeit zu zweit sind abhakbar), die
   Wochenziel-Prognose (aus dem Event-Log der Woche wird pro Ziel gerechnet, was heute übrig ist;
   Rechteckverteilung auf die Resttage, aufgerundet, reine Funktion `web/src/rules/goalForecast.ts`),
   Habits des Tages und die Fokus-Karte. Nach mindestens 3 Tagen ohne Ereignis erscheint beim
   Öffnen ein freundlicher "Willkommen zurück"-Hinweis, überfällige Dinge werden nicht als
   Rückstand dargestellt.
2. **To-dos:** To-dos mit Kategorien. Tippt man ein To-do an, klappt es auf und zeigt die Aktionen
   (Abschließen, Kleiner machen, Löschen). Bearbeiten über den Stift (Titel Pflicht, Kategorie).
   Große Aufgaben lassen sich in kleine Schritte teilen (Button "Kleiner machen"). Konkrete
   Formulierungen fördern (Platzhaltertext: "Übungsblatt 3, Aufgabe 1"). Es gibt kein Datum und
   keine Größe mehr in der Oberfläche. Erledigte To-dos verschwinden am nächsten Morgen um 4 Uhr
   (weiches Löschen, siehe `web/src/rules/questCleanup.ts`).
3. **Fokus-Timer:** 15/5 (Standard) oder 25/5, über den Startdialog abgehakt bereit machen.
   Schon 5 Minuten zählen ("Mini gesichert"). Die Uhr in der Leiste bleibt bei der Rundenlänge
   stehen, das "Runde voll"-Fenster poppt trotzdem auf. Ist die Runde um, erscheint
   "Zeit für eine Pause" mit Pause-Countdown und "Pause vorbei"-Fenster. Ablenkungszettel zum
   schnellen Notieren sitzen direkt in der Leiste. Abschweifen gibt keinen Punktabzug.
   Fokus-Erinnerungen ("Fokus-Routine") sind im Profil editierbar; iOS schickt lokale
   Mitteilungen zu Runden- und Pausenende.
4. **Habit-Tracker mit Streaks:** siehe Regeln. Habits sind umsortierbar, iOS erinnert optional
   per Mitteilung.
5. **Woche:** Kopf mit Wochen-Navigation und "Heute"-Button (springt auf den heutigen Tag, nicht
   auf Montag), darunter Wochenziele, dann ein Tages-Pager mit Ein-Tages-Kalender und Legende.
   Termine sind anlegbar, änderbar und löschbar (Titel Pflicht, Wiederholung wöchentlich oder
   alle 2 Wochen, optionale Farbe, optionaler "Vorschlag"-Status mit ✓-Bestätigung). Überlappende
   Termine stapeln sich, nur die unterste Karte zeigt die Uhrzeit. Die Wochenziele sind
   editierbar: Titel, Zählertyp und Zielwert lassen sich ändern, neue Ziele anlegen (auch abhakbare
   Ziele und Ziele, die mit einem Kalendertermin verknüpft sind) und löschen.
6. **Profil:** auf- und zuklappbare Sektionen. Mein Kompass (Einstieg mit Einmal-Hinweis
   "Schreib dein Warum auf, solange du motiviert bist"), Kleiner machen (Leitfragen und Vorschläge
   editierbar), Habits verwalten, Fokus-Routine, Backup (JSON-Export und -Import als Backup).
   Level, Münzen, Wochenziel-Anzeige und Belohnungen sind aus der Oberfläche entfernt; die
   Berechnung existiert weiter und bleibt getestet.
7. **Kleiner machen:** Fenster mit Leitfragen, das eine Aufgabe in einen winzigen ersten Schritt
   teilt (siehe Abschnitt "Kleiner machen").
8. **Kompass:** das eigene "Warum" festhalten und bei Motivationsverlust wiederfinden
   (siehe Abschnitt "Kompass").

**Später geplant, noch nicht gebaut:** Hilfe bei Blockaden ("Komme nicht in Gang", kurzer
Entscheidungsbaum aus `shared/content/blockers.json`), Wochenrückblick,
Prüfungs-Countdown, Sync, PWA.

## Kleiner machen
Zweck: Wenn man keine Lust hat oder eine Aufgabe zu groß wirkt, hilft ein Fenster mit wenigen Leitfragen,
den ersten Schritt so klein zu machen, dass er kaum Widerstand weckt. Beispiel: "Dokument öffnen und den
Titel tippen" statt "Aufsatz schreiben". Wer keine Lust hat, soll dafür kaum tippen müssen.

**Einstieg:** Button "Kleiner machen" an jedem To-do.

**Fenster**
- Am Handy von unten (Bottom Sheet), am Desktop mittig. Oben der Titel des To-dos.
- Eine Frage pro Schritt, große Schrift, ein Hauptbutton, wo möglich "Überspringen". Abbrechen ist
  jederzeit ohne Folgen möglich und speichert nichts.
- Nur vorhandene Komponenten und Design-Tokens, keine neuen Stilelemente.

**Leitfragen** (Standardtexte in `shared/content/split-prompts.json`, Overrides im Profil editierbar)
1. "Was wäre der allererste Handgriff?" Freitext. Darunter antippbare Vorschläge, die den Text
   einsetzen, z. B. Datei oder Buch öffnen, Titel schreiben, Material bereitlegen, Aufgabe einmal
   durchlesen.
2. "Dauert das weniger als 2 Minuten?" Buttons "Ja, passt" und "Noch kleiner". Bei "Noch kleiner"
   fragt das Fenster "Was kommt davor?" und stellt dieselbe Frage erneut. Höchstens 2 Wiederholungen,
   danach wird der Schritt übernommen.
3. "Was käme danach?" Optional, mit "Überspringen". Bis zu 2 weitere Schritte.

**Ergebnis**
- Die Schritte werden `QuestStep`-Einträge des To-dos. Reihenfolge: der kleinste Schritt zuerst,
  danach die Schritte aus Frage 3. Hat das To-do schon Schritte, kommen die neuen davor.
- Der erste Schritt wird hervorgehoben, der Hauptbutton heißt "5 Minuten starten" und startet den
  Mini-Start mit diesem To-do.

**Regeln und Technik**
- Für das Aufteilen selbst gibt es **keine XP**, sonst ließe es sich endlos wiederholen. Der
  Mini-Start danach gibt die normalen XP.
- Ereignis im Event-Log: `quest_split`.
- Ton: Du-Form, kurz, freundlich und nüchtern.

## Geführter Rundgang ("?"-Button)
Jede Seite hat oben rechts einen "?"-Button. Er startet eine Schritt-für-Schritt-Erklärung der Seite:
ein Popup erklärt immer eine Sache, das zugehörige Element wird per Spotlight hervorgehoben, mit
"Weiter" geht es zum nächsten Schritt, "Überspringen" bricht ab, der letzte Schritt heißt "Fertig".

**Technik**
- Komponente: `web/src/components/FeatureTour.vue` (auf allen Seiten unverändert so eingebunden).
- Schritte je Seite: `web/src/config/tour.ts` (`TODAY_TOUR_STEPS`, `QUESTS_TOUR_STEPS`,
  `WEEK_TOUR_STEPS`, `PROFILE_TOUR_STEPS`, `COMPASS_TOUR_STEPS`, `COMPASS_LOST_TOUR_STEPS`).
- **Regel für neue Seiten und neue Features:** Jede neue Seite bekommt sofort den "?"-Button und
  einen Eintrag in `tour.ts`; jedes neue Feature, das auf einer bestehenden Seite erscheint, bekommt
  einen Schritt in der Tour dieser Seite. Das muss nicht extra angefordert werden.
- Schritte adressieren Elemente über `aria-label`-Selektoren, deshalb brauchen Sektionen
  aussagekräftige `aria-label`s. iOS führt die Tour ohne Spotlight als Sheet fort
  (`GuidedTourButton`, Schritte mit `id`, `title`, `section`, `text`).
- Tour-Texte folgen dem Ton der App (Du-Form, kurz, nüchtern) und `HUMANIZER.md`: keine
  Gedankenstriche, keine "nicht X, sondern Y"-Kontraste, keine Schmuck-Dreierketten, jeder Satz
  trägt eine Information.

## Kompass
Zweck: Wenn die Motivation wegbricht oder das Ziel mit dem Informatikstudium aus dem Blick gerät, findet man
hier sein eigenes "Warum" wieder. Es soll festgehalten werden, solange man motiviert ist.
Einstieg: im Profil, Sektion "Mein Kompass" mit den Einträgen "Kompass" und
"Ich habe den Faden verloren". Einen Brief an das spätere Ich gibt es **nicht**.

**Bestandteile**
1. **Mein Warum:** drei freie Textfelder mit editierbaren Fragen (Stift neben der Frage). Eine
   geleerte oder fehlende Frage zeigt wieder den Standardtext. Fragen und Antworten sind je eigene
   Felder von `CompassEntry`, damit der Sync sie einzeln mischt. Jederzeit änderbar.
2. **Das habe ich schon geschafft:** berechnete Zahlen aus dem Event-Log: Fokusstunden gesamt,
   erledigte To-dos, längste Streak, Tage seit dem ersten Eintrag. Nie gespeichert. Leerzustand:
   freundlicher Text ("Es geht los, sobald du die erste Runde machst.").
3. **Zwischenziele:** Etappen wie Semester, Prüfung, Job, Wunschziel. Entität `Milestone` mit
   `title`, `date`, `kind` (`semester`, `exam`, `job`, `goal`) und `doneAt`. Anzeige als schlichte,
   chronologische Liste, das nächste Zwischenziel hervorgehoben, mit Tagen bis zum Termin.
   Nach dem Anlegen editierbar (Titel, Datum, Art) über den Stift in der Liste.
4. **Kleiner Neustart:** Man pflegt eine Liste von Spaßaufgaben (`FunTask`, z. B. "Mit einer kleinen
   Idee spielen"). Der Button wählt zufällig eine und startet eine 15-Minuten-Fokusrunde, ohne
   Pflicht, mit den normalen XP. Ist die Liste leer, wird zum Anlegen aufgefordert.
5. **Willkommen zurück:** Gab es seit mindestens 3 Tagen kein Ereignis, zeigt Heute einen
   freundlichen Hinweis mit der Möglichkeit, alles auf später zu verschieben. Keine Rückstandsliste,
   überfällige To-dos werden nicht rot markiert. Die Streak-Regeln bleiben unverändert, aber Pausen
   werden nicht als Verlust formuliert, "Längste Serie" bleibt sichtbar.

**Die Ansicht "Ich habe den Faden verloren"** zeigt nur lesend: Mein Warum, Das habe ich schon
geschafft, das nächste Zwischenziel und den Button "Kleiner Neustart". Eingaben sind dort nicht nötig.

**Weitere Hinweise**
- Unten im Kompass dezent: "Hält die fehlende Motivation über Wochen an, oder fühlt sich vieles leer
  an, kann die psychologische Studienberatung deiner Hochschule helfen. Sie ist meist kostenlos."
- Beim Sync werden die drei Felder von `CompassEntry` einzeln gemischt (neuere Änderung pro Feld
  gewinnt).
- Gestaltung nur mit vorhandenen Komponenten und Design-Tokens, keine neuen Stilelemente.

## Regeln
- Erholung und Zeit zu zweit werden eingeplant und abgehakt, aber nie "verdient". Sie geben keine XP,
  haben aber Streaks.
- Habits: feste Wochentage oder Wochenziel ("4 von 7"). Freie Tage brechen keine Streak.
- Pro Habit 1 Joker pro Woche, der eine Streak rettet.
- Streaks gibt es auch für Lernen (Fokus), Erholung und Zeit zu zweit.
- Streaks und XP werden aus **Ereignissen** berechnet (Event-Log), nicht als Gesamtstand gespeichert.
  Neue Ereignisse werden nur angehängt. Ereignistypen: `focus_session_completed`, `quest_completed`,
  `habit_checked`, `schedule_block_completed`, `schedule_block_uncompleted`, `quest_split`,
  `joker_used`, `reward_redeemed`.
- Kein Punktabzug, keine Strafen.
- Level, Münzen und Belohnungen sind aus der Oberfläche entfernt, die Berechnung existiert weiter
  (`web/src/rules/level.ts`, `web/src/rules/xp.ts`) und bleibt gegen die Testfälle in
  `shared/testcases/` geprüft.

### Startwerte (stehen in `shared/config/defaults.json`, leicht änderbar)
| Ereignis | XP |
|---|---|
| Mini-Start (5 Min) | 5 |
| Fokusrunde 15 Min | 10 |
| Fokusrunde 25 Min | 20 |
| To-do (intern "medium") | 20 |
| Habit abgehakt | 5 |

- Level n braucht insgesamt `100 * n * (n + 1) / 2` XP (Level 1 ab 100, Level 2 ab 300, ...).
- 1 Münze pro 10 XP.
- Wochenziele zum Start: 6 Fokusrunden, 3 Erholungsblöcke. Sie werden beim ersten Start als Entität
  `WeeklyGoal` angelegt und sind in der Woche-Ansicht editierbar. Der Fortschritt wird immer aus dem
  Event-Log der Woche berechnet, nichts davon gespeichert.

## Datenmodell
Jede Entität hat `id` (UUID), `createdAt`, `updatedAt`, `deletedAt` (null, solange nicht gelöscht).
Gelöscht wird nur durch Setzen von `deletedAt`. Das ist für den späteren Sync wichtig.
Entitäten: Quest (mit den Modellfeldern `size` und `dueDate`, die die Oberfläche nicht mehr nutzt),
QuestCategory (mit `position` für die Reihenfolge), QuestStep, Habit, FocusSession, DistractionNote,
ScheduleBlock (mit `tentative`, `repeat`, `color`, `goalId`), Reward (Oberfläche entfernt, Modell
bleibt), Event, CompassEntry, Milestone, FunTask, WeeklyGoal.
Export-Format: JSON mit `schemaVersion` (aktuell 5). Schemata in `shared/schema/`.

## Wochenplan (Beispieldaten, editierbar)
| Tag | Uni | Job (Vorschlag, nicht bestätigt) |
|---|---|---|
| Mo | 08:15-11:45 | 12:30-18:30 |
| Di | 08:15-13:15 | 14:00-17:00 |
| Mi | 11:45-17:15 | frei |
| Do | 08:15-14:00 (Titel: "oder 12:30-15:00 (wechselt)") | 15:30-18:30 |
| Fr | 08:15-15:30 | frei |

Der Plan oben wird beim ersten Start als `ScheduleBlock`-Beispieldaten angelegt und dient nur als
Startdaten.

## iOS-App
- SwiftUI (Swift 6, iOS 17+), lokale Speicherung in SQLite über GRDB im lokalen Package
  `Packages/LifeCore`. Das Xcode-Projekt wird aus `ios/project.yml` erzeugt (XcodeGen).
- Gleiche Funktionen, gleiches Design wie die Web-App. `ios/IOS_PLAN.md` ergänzt die Details; bei
  Widersprüchen gilt der Web-Code als Quelle der Wahrheit.
- Die Regeln werden in Swift nachgebaut und in `LifeCoreTests` gegen dieselben Testfälle aus
  `shared/testcases/` geprüft.
- Dasselbe Export-Format wie die Web-App, damit Daten zwischen beiden übertragbar sind.

## Sync (später, beim Datenmodell mitdenken)
- Übertragung: WebRTC, Kopplung per QR-Code (Desktop zeigt Angebot, iPhone antwortet). Ohne Webcam
  optional ein kleiner Signaling-Server, der keine Daten speichert.
- Beide Richtungen. Beim Zusammenführen gilt:
  1. **Ereignisse** (XP, Fokusrunden, Habit-Abhakungen) werden nur angehängt. Beide Listen werden
     vereinigt, Duplikate fallen über die UUID weg.
  2. **Bearbeitete Einträge** werden pro Feld nach `updatedAt` gemischt, die neuere Änderung gewinnt.
     Dafür muss jedes Feld einzeln änderbar sein.
  3. **Gelöscht gegen bearbeitet:** der spätere Zeitpunkt entscheidet. Wurde nach dem Löschen
     bearbeitet, wird der Eintrag wiederhergestellt.
  4. **Listen** (z. B. Schritte eines To-dos) sind eigene Einträge mit eigener UUID und Verweis auf
     das To-do, keine Arrays.
  5. **Abgeleitete Werte** (Level, Münzen, Streaks) werden nie synchronisiert, sondern nach dem
     Zusammenführen neu berechnet.
- Zeitstempel so speichern, dass später auf Hybrid Logical Clocks umgestellt werden kann (Zeitstempel
  nur über eine zentrale Funktion erzeugen).
- Merge-Logik als reine Funktion mit Testfällen in `shared/testcases/merge/` (zwei Datenstände rein,
  erwarteter Stand raus).
- Nach einem Sync ein kleines Protokoll anzeigen, was übernommen wurde.

## Arbeitsweise
- In kleinen Schritten arbeiten, nach jedem funktionierenden Schritt committen. Web- und
  iOS-Änderungen als Commit-Paare (`web: …`, `ios: …`).
- Regeln (XP, Level, Streaks) immer mit Tests gegen `shared/testcases/`.
- UI-Texte folgen `HUMANIZER.md`: Du-Form, kurz, nüchtern, keine KI-Sprachmuster.
- Vor größeren Entscheidungen, die hier nicht stehen, kurz nachfragen.
