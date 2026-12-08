# Life Dashboard (Web-App und iOS-App)

Persönliches Dashboard, das Studium, Job, Erholung und Beziehung gamifiziert.
Ziel: leichter anfangen, dranbleiben, gute Routinen aufbauen, Zeit für sich haben.
Hauptproblem der Nutzerin/des Nutzers: Anfangen und Fokussieren beim Lernen.

## Gesamtprojekt
Es entstehen zwei Apps mit denselben Funktionen: eine **Web-App** (Vue, mobil und Desktop) und eine
**native iOS-App** (SwiftUI). Beide speichern lokal, es gibt kein Konto und kein Backend. Die Daten
werden später per P2P (WebRTC, QR-Kopplung) in beide Richtungen synchronisiert.

**Aktueller Stand: nur die Web-App bauen.** Den Ordner `ios/` nicht anlegen oder verändern, Sync
nicht umsetzen. Das Datenmodell und die Regeln müssen aber schon jetzt so gebaut werden, dass iOS
und Sync später ohne Umbau möglich sind (siehe Abschnitte "iOS-App", "Sync" und "Datenmodell").

## Tech-Stack
- Vue 3 (Composition API, `<script setup>`), Vite, TypeScript (strict)
- Pinia für den Zustand, Vue Router für die Navigation
- Dexie (IndexedDB) für lokale Speicherung, kein Backend, kein Konto
- Vitest für Tests der Regeln (XP, Level, Streaks)
- Kein UI-Framework, eigenes schlichtes CSS mit CSS-Variablen
- Code und Bezeichner auf Englisch, Oberfläche auf Deutsch

## Ordnerstruktur
```
life-dashboard/
├── web/                 Vue-App (jetzt)
├── ios/                 SwiftUI-App (später, noch nicht anlegen)
├── shared/              gemeinsame Vereinbarungen, kein gemeinsamer Code
│   ├── schema/          JSON-Schema für Export und Sync (versioniert)
│   ├── config/          rules.json mit XP-Werten, Level-Formel, Münzen
│   ├── content/         Texte für "Kleiner machen" und die Blockade-Hilfe (für beide Apps)
│   └── fixtures/        Testfälle für beide Apps (rules, merge, Beispiel-Export)
├── docs/                Regeln, späterer Sync-Ablauf
└── AGENTS.md
```
Regeln (XP, Level, Streaks) liegen als reine Funktionen in `web/src/rules/`, ohne Abhängigkeit
zu Vue oder Dexie. Die **Zahlenwerte** stehen nicht im Code, sondern in `shared/config/rules.json`.
Die Tests in `web/` lesen ihre Testfälle aus `shared/fixtures/`, damit die iOS-App später gegen
dieselben Fälle geprüft werden kann. Neue Regeln immer zuerst als Fixture beschreiben.

## Design
- Nur Dark Mode, keine Themes, kein Umschalter. `color-scheme: dark`.
- Sehr minimalistisch und übersichtlich. Übersicht geht vor Deko.
- Fast schwarzer Hintergrund (`#0e0f11`), dunkelgraue Karten (`#1a1c1f`), helle Schrift, **eine** Akzentfarbe (ruhiges Grün, `#4ade80`).
- Keine Avatare, keine Animationen außer sehr dezenten Übergängen.
- Alle Farben und Abstände als CSS-Variablen an einer Stelle.

## Mobile und Desktop (beides gleichwertig)
Die Web-App muss auf dem Handy genauso gut nutzbar sein wie am Desktop. Mobile first entwickeln.
- Ein responsives Layout, Breakpoint bei 768 px.
- Unter 768 px: Navigation als **untere Leiste**, einspaltiges Layout.
- Ab 768 px: Navigation als **linke Seitenleiste**, Inhalt mit maximaler Breite (ca. 720 px), Heute und Woche dürfen zweispaltig sein.
- Touch-Ziele mindestens 44 × 44 px, Hauptaktionen mit dem Daumen erreichbar.
- Kein horizontales Scrollen, getestet bei 360 px Breite.
- `<meta name="viewport" content="width=device-width, initial-scale=1, viewport-fit=cover">` und Safe-Area-Abstände (`env(safe-area-inset-*)`) für die untere Leiste.
- Schriftgrößen mindestens 16 px in Eingabefeldern (verhindert Zoom auf dem iPhone).
- Der Timer läuft über Zeitstempel (Startzeit speichern), nicht über einen Zähler, damit er korrekt bleibt, wenn der Tab im Hintergrund war oder das Handy gesperrt wurde.
- Später optional: als PWA installierbar. Erst nach den Kernfunktionen.

## Navigation
Heute · Quests · Woche · Profil

## Funktionen in dieser Version
1. **Heute:** Termine des Tages, bis zu drei offene Quests (der Titel "Quests" führt zur Quests-Seite), eine große Hauptaktion "Fokus starten", Habits des Tages. Dazu die Wochenziel-Prognose: aus dem Event-Log der Woche wird pro Ziel gerechnet, was heute übrig ist, um das Wochenziel bis Sonntag zu erreichen (Rechteckverteilung auf die Resttage, aufgerundet, reine Funktion `web/src/rules/goalForecast.ts`).
2. **Quests:** Todos mit XP und Münzen. Tippt man eine Quest an, erscheint der volle Titel und die Aktionen. Große Aufgaben lassen sich in kleine Schritte teilen (Button "Kleiner machen", siehe Abschnitt "Kleiner machen"). Konkrete Formulierungen fördern (Platzhaltertext: "Übungsblatt 3, Aufgabe 1").
3. **Fokus-Timer:** 15/5 (Standard) oder 25/5. Schon 5 Minuten zählen ("Mini-Start"). Ablenkungszettel zum schnellen Notieren. Abschweifen gibt keinen Punktabzug. Am Vorabend lässt sich eine erste Aufgabe für morgen festlegen.
4. **Habit-Tracker mit Streaks:** siehe Regeln.
5. **Woche:** Übersicht über Uni, Job, Lernen, Erholung, Zeit zu zweit, mit Wochenzielen und Fortschritt. Die Wochenziele sind editierbar: Titel und Zielwert lassen sich ändern, neue Ziele anlegen (Gezählt wird: Fokusrunden, Erholungsblöcke, Termine zu zweit oder erledigte Quests) und Ziele löschen.
6. **Profil:** Level, Münzen, selbst festgelegte Belohnungen (mit Münzen einlösbar), Wochenziele, Kompass (siehe unten), JSON-Export und -Import als Backup.
7. **Kleiner machen:** Fenster mit Leitfragen, das eine Aufgabe in einen winzigen ersten Schritt teilt (siehe Abschnitt "Kleiner machen").
8. **Hilfe bei Blockaden:** kurzer Ablauf, wenn man nicht in Gang kommt (siehe Abschnitt "Hilfe bei Blockaden").
9. **Kompass:** das eigene "Warum" festhalten und bei Motivationsverlust wiederfinden (siehe Abschnitt "Kompass").

Später: Prüfungs-Countdown, Wochenrückblick, Sync, PWA.

## Kleiner machen
Zweck: Wenn man keine Lust hat oder eine Aufgabe zu groß wirkt, hilft ein Fenster mit wenigen Leitfragen,
den ersten Schritt so klein zu machen, dass er kaum Widerstand weckt. Beispiel: "Dokument öffnen und den
Titel tippen" statt "Aufsatz schreiben". Wer keine Lust hat, soll dafür kaum tippen müssen.

**Einstieg:** Button "Kleiner machen" an jeder Quest und bei der nächsten Quest auf Heute.
Auch die Blockade-Hilfe öffnet das Fenster (Aktion `split_quest`).

**Fenster**
- Am Handy von unten (Bottom Sheet), am Desktop mittig. Oben der Titel der Quest.
- Eine Frage pro Schritt, große Schrift, ein Hauptbutton, wo möglich "Überspringen". Abbrechen ist jederzeit ohne Folgen möglich und speichert nichts.
- Nur vorhandene Komponenten und Design-Tokens, keine neuen Stilelemente.

**Leitfragen**
1. "Was wäre der allererste Handgriff?" Freitext. Darunter antippbare Vorschläge, die den Text einsetzen, z. B. Datei oder Buch öffnen, Titel schreiben, Material bereitlegen, Aufgabe einmal durchlesen.
2. "Dauert das weniger als 2 Minuten?" Buttons "Ja, passt" und "Noch kleiner". Bei "Noch kleiner" fragt das Fenster "Was kommt davor?" und stellt dieselbe Frage erneut. Höchstens 2 Wiederholungen, danach wird der Schritt übernommen.
3. "Was käme danach?" Optional, mit "Überspringen". Bis zu 2 weitere Schritte.

**Ergebnis**
- Die Schritte werden `QuestStep`-Einträge der Quest. Reihenfolge: der kleinste Schritt zuerst, danach die Schritte aus Frage 3. Hat die Quest schon Schritte, kommen die neuen davor.
- Der erste Schritt wird hervorgehoben, der Hauptbutton heißt "5 Minuten starten" und startet den Mini-Start mit dieser Quest.

**Regeln und Technik**
- Für das Aufteilen selbst gibt es **keine XP**, sonst ließe es sich endlos wiederholen. Der Mini-Start danach gibt die normalen XP.
- Ereignis im Event-Log: `quest_split` (`questId`, Anzahl neuer Schritte).
- Fragen und Vorschläge stehen in `shared/content/split-prompts.json`. Web und iOS lesen dieselbe Datei.
- Ton: Du-Form, kurz, freundlich und nüchtern.

## Hilfe bei Blockaden
Zweck: Wenn man prokrastiniert, keine Lust hat oder sich etwas nicht traut (z. B. telefonieren),
soll die App mit wenigen Taps eine passende Hilfe anbieten. Wer keine Lust hat, füllt keinen langen Fragebogen aus.

**Ablauf (höchstens 2 Taps bis zur Hilfe)**
1. Button "Komme nicht in Gang": dezent auf Heute (unter der Hauptaktion) und an jeder Quest.
2. Eine Frage: "Was hält dich gerade ab?" mit Antwortkarten:
   zu groß oder unklar · Angst oder Unsicherheit · müde · abgelenkt · keine Lust · perfektionistisch · zu viel auf einmal
3. Passende Hilfe: kurzer Text, ein konkreter nächster Schritt und der Hauptbutton "5 Minuten starten" (startet den Mini-Start, wenn gewählt mit der betroffenen Quest).
4. Immer zusätzlich: "Heute lieber nicht". Die Quest wird auf einen anderen Tag gelegt, ohne Strafe und ohne XP-Abzug.

**Hilfen (Beispiele, die Texte gehören in `shared/content/blockers.json`)**
| Grund | Hilfe | Aktion |
|---|---|---|
| zu groß oder unklar | "Teile es in einen Schritt unter 5 Minuten. Was wäre der allererste?" | `split_quest` (öffnet "Kleiner machen") |
| Angst oder Unsicherheit | "Du musst es nicht perfekt machen. Schreib dir nur die ersten zwei Sätze auf." | `show_text`, dann `mini_start` |
| müde | "Mach 10 Minuten Pause oder Bewegung. Danach reicht eine kurze Runde. Oder verschiebe es bewusst." | `pause_timer`, `reschedule` |
| abgelenkt | "Leg das Handy in einen anderen Raum und schreib auf, was dich beschäftigt. Dann 5 Minuten." | `show_text`, `mini_start` |
| keine Lust | "Du musst nicht lange. Nur 5 Minuten, danach darfst du aufhören." | `mini_start` |
| perfektionistisch | "Eine schlechte erste Version reicht. Verbessern kannst du später." | `show_text`, `mini_start` |
| zu viel auf einmal | "Such dir genau eine Sache aus. Alles andere wartet." | `pick_one_quest` |

Hat die Quest `kind = call` und der Grund ist "Angst oder Unsicherheit", kommen zusätzlich Vorschläge:
Satzanfänge notieren, erst nur die Nummer heraussuchen, prüfen ob eine Nachricht reicht.

**Technik**
- Fester Entscheidungsbaum aus `shared/content/blockers.json` (Gründe, Hilfen, Aktionen). Keine KI, keine Netzwerkzugriffe. Web und iOS lesen dieselbe Datei.
- Ereignisse im Event-Log: `blocker_reported` (Grund, optional `questId`) und `blocker_help_used` (Grund, Hilfe-ID).
- Ton: Du-Form, kurz, freundlich und nüchtern. Kein Moralisieren, keine Schuldgefühle, keine Punktabzüge.
- Später im Wochenrückblick: häufigster Grund anzeigen, damit man kleinere Schritte plant.
- Meldet man denselben Grund in 14 Tagen mindestens 5-mal, erscheint ein dezenter Hinweis: "Wenn dich das öfter ausbremst, kann die psychologische Studienberatung deiner Hochschule helfen. Sie ist meist kostenlos."

## Geführter Rundgang ("?"-Button)
Jede Seite hat oben rechts einen "?"-Button. Er startet eine Schritt-für-Schritt-Erklärung der Seite:
ein Popup erklärt immer eine Sache, das zugehörige Element wird per Spotlight hervorgehoben, mit
"Weiter" geht es zum nächsten Schritt, "Überspringen" bricht ab, der letzte Schritt heißt "Fertig".

**Technik**
- Komponente: `web/src/components/FeatureTour.vue` (fertig gebaut, auf allen Seiten unverändert so eingebunden).
- Schritte je Seite: `web/src/config/tour.ts` (`TODAY_TOUR_STEPS`, `QUESTS_TOUR_STEPS`, `WEEK_TOUR_STEPS`, `PROFILE_TOUR_STEPS`, `COMPASS_TOUR_STEPS`, `COMPASS_LOST_TOUR_STEPS`).
- **Regel für neue Seiten und neue Features:** Jede neue Seite bekommt sofort den "?"-Button und einen Eintrag in `tour.ts`; jedes neue Feature, das auf einer bestehenden Seite erscheint, bekommt einen Schritt in der Tour dieser Seite. Das muss nicht extra angefordert werden.
- Schritte adressieren Elemente über `aria-label`-Selektoren, deshalb brauchen Sektionen aussagekräftige `aria-label`s.
- Tour-Texte folgen dem Ton der App (Du-Form, kurz, nüchtern) und `HUMANIZER.md`: keine Gedankenstriche, keine "nicht X, sondern Y"-Kontraste, keine Schmuck-Dreierketten, jeder Satz trägt eine Information.

## Kompass
Zweck: Wenn die Motivation wegbricht oder das Ziel mit dem Informatikstudium aus dem Blick gerät, findet man
hier sein eigenes "Warum" wieder. Es soll festgehalten werden, solange man motiviert ist.
Einstieg: im Profil, ganz oben ein Button "Ich habe den Faden verloren" und ein Eintrag "Kompass".
Einen Brief an das spätere Ich gibt es **nicht**.

**Bestandteile**
1. **Mein Warum:** drei freie Textfelder mit editierbaren Fragen (Stift neben der Frage). Standardfragen: "Warum mache ich xyz?", "Was will ich damit erreichen?", "Was hat mich früher daran begeistert?". Eine geleerte oder fehlende Frage zeigt wieder den Standardtext. Fragen und Antworten sind je eigene Felder von `CompassEntry`, damit der Sync sie einzeln mischt. Jederzeit änderbar. Entität `CompassEntry`, pro Person genau eine.
2. **Das habe ich schon geschafft:** berechnete Zahlen aus dem Event-Log: Fokusstunden gesamt, erledigte Quests, längste Streak, Tage seit dem ersten Eintrag. Nie gespeichert. Leerzustand: freundlicher Text ("Es geht los, sobald du die erste Runde machst.").
3. **Zwischenziele (früher "Wegmarken"):** Etappen wie Semester, Prüfung, Job, Wunschziel. Entität `Milestone` mit `title`, `date`, `kind` (`semester`, `exam`, `job`, `goal`) und `doneAt`. Anzeige als schlichte, chronologische Liste, das nächste Zwischenziel hervorgehoben, mit Tagen bis zum Termin. Nach dem Anlegen editierbar (Titel, Datum, Art) über den Stift in der Liste.
4. **Kleiner Neustart:** Man pflegt eine Liste von Spaßaufgaben (`FunTask`, z. B. "Mit einer kleinen Idee spielen"). Der Button wählt zufällig eine und startet eine 15-Minuten-Fokusrunde, ohne Pflicht. Die Runde gibt die normalen XP. Ist die Liste leer, wird zum Anlegen aufgefordert.
5. **Willkommen zurück:** Gab es seit mindestens 3 Tagen kein Ereignis, zeigt Heute beim Öffnen einen freundlichen Hinweis mit dem Button "Kleiner Neustart". Keine Rückstandsliste, überfällige Quests werden nicht rot markiert, optional "Alle auf später verschieben". Die Streak-Regeln bleiben unverändert, aber Pausen werden nicht als Verlust formuliert, "Längste Serie" bleibt sichtbar.

**Die Ansicht "Ich habe den Faden verloren"** zeigt nur lesend: Mein Warum, Das habe ich schon geschafft, das nächste Zwischenziel und den Button "Kleiner Neustart". Eingaben sind dort nicht nötig.

**Weitere Hinweise**
- Beim ersten Öffnen des Profils ein einmaliger, überspringbarer Hinweis: "Schreib dein Warum auf, solange du motiviert bist."
- Unten im Kompass dezent: "Hält die fehlende Motivation über Wochen an, oder fühlt sich vieles leer an, kann die psychologische Studienberatung deiner Hochschule helfen. Sie ist meist kostenlos."
- Beim Sync werden die drei Felder von `CompassEntry` einzeln gemischt (neuere Änderung pro Feld gewinnt).
- Gestaltung nur mit vorhandenen Komponenten und Design-Tokens, keine neuen Stilelemente.

## Regeln
- Erholung und Zeit zu zweit werden eingeplant und abgehakt, aber nie "verdient". Sie geben keine XP, haben aber Streaks.
- Habits: feste Wochentage oder Wochenziel ("4 von 7"). Freie Tage brechen keine Streak.
- Pro Habit 1 Joker pro Woche, der eine Streak rettet.
- Streaks gibt es auch für Lernen, Erholung und Zeit zu zweit.
- Streaks, XP und Münzen werden aus **Ereignissen** berechnet (Event-Log), nicht als Gesamtstand gespeichert. Neue Ereignisse werden nur angehängt.
- Kein Punktabzug, keine Strafen.

### Startwerte (stehen in `shared/config/rules.json`, leicht änderbar)
| Ereignis | XP |
|---|---|
| Mini-Start (5 Min) | 5 |
| Fokusrunde 15 Min | 10 |
| Fokusrunde 25 Min | 20 |
| Quest klein / mittel / groß | 10 / 20 / 40 |
| Habit abgehakt | 5 |

- Level n braucht insgesamt `100 * n * (n + 1) / 2` XP (Level 1 ab 100, Level 2 ab 300, ...).
- 1 Münze pro 10 XP.
- Wochenziele zum Start: 6 Fokusrunden, 3 Erholungsblöcke. Sie werden beim ersten Start als Entität `WeeklyGoal` angelegt und sind in der Woche-Ansicht editierbar (Zielwert, Titel, Zählertyp, neue Ziele, Löschen). Der Fortschritt wird immer aus dem Event-Log der Woche berechnet, nichts davon gespeichert.

## Datenmodell
Jede Entität hat `id` (UUID), `createdAt`, `updatedAt`, `deletedAt` (null, solange nicht gelöscht).
Gelöscht wird nur durch Setzen von `deletedAt`. Das ist für den späteren Sync wichtig.
Entitäten: Quest (mit optionalem Feld `kind`, z. B. `call` für Anrufe), QuestStep, Habit, FocusSession, DistractionNote, ScheduleBlock, Reward, Event, CompassEntry, Milestone, FunTask, WeeklyGoal.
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

## iOS-App (später, jetzt nicht bauen)
- SwiftUI, lokale Speicherung in SQLite (GRDB), gleiche Funktionen, gleiches Design (nur Dark Mode, minimalistisch).
- Eigenes Xcode-Projekt in `ios/`. Es nutzt `shared/` als Ordnerverweis (Schema, `rules.json`, Fixtures).
- Die Regeln werden in Swift nachgebaut und gegen dieselben Fixtures getestet.
- Dasselbe Export-Format wie die Web-App, damit Daten zwischen beiden übertragbar sind.

## Sync (später, beim Datenmodell mitdenken)
- Übertragung: WebRTC, Kopplung per QR-Code (Desktop zeigt Angebot, iPhone antwortet). Ohne Webcam optional ein kleiner Signaling-Server, der keine Daten speichert.
- Beide Richtungen. Beim Zusammenführen gilt:
  1. **Ereignisse** (XP, Fokusrunden, Habit-Abhakungen) werden nur angehängt. Beide Listen werden vereinigt, Duplikate fallen über die UUID weg.
  2. **Bearbeitete Einträge** werden pro Feld nach `updatedAt` gemischt, die neuere Änderung gewinnt. Dafür muss jedes Feld einzeln änderbar sein.
  3. **Gelöscht gegen bearbeitet:** der spätere Zeitpunkt entscheidet. Wurde nach dem Löschen bearbeitet, wird der Eintrag wiederhergestellt.
  4. **Listen** (z. B. Schritte einer Quest) sind eigene Einträge mit eigener UUID und Verweis auf die Quest, keine Arrays in der Quest.
  5. **Abgeleitete Werte** (Level, Münzen, Streaks) werden nie synchronisiert, sondern nach dem Zusammenführen neu berechnet.
- Zeitstempel so speichern, dass später auf Hybrid Logical Clocks umgestellt werden kann (Zeitstempel nur über eine zentrale Funktion erzeugen).
- Merge-Logik als reine Funktion mit Testfällen in `shared/fixtures/merge/` (zwei Datenstände rein, erwarteter Stand raus).
- Nach einem Sync ein kleines Protokoll anzeigen, was übernommen wurde.

## Arbeitsweise
- In kleinen Schritten arbeiten, nach jedem funktionierenden Schritt committen.
- Reihenfolge: 1. Projekt aufsetzen, Design-Grundlagen, Navigation (mobil und Desktop). 2. Regeln mit Tests. 3. Datenbank und Event-Log. 4. Heute, Quests, Timer. 5. Habits. 6. Woche. 7. Profil, Export/Import. 8. Kleiner machen. 9. Hilfe bei Blockaden. 10. Kompass.
- Regeln (XP, Level, Streaks) immer mit Tests.
- Vor größeren Entscheidungen, die hier nicht stehen, kurz nachfragen.