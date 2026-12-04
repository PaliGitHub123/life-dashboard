# Kompass – Arbeitsplan für parallele Agents

Das Feature "Kompass" (AGENTS.md, Abschnitt "Kompass") wird in Tracks umgesetzt.
Diese Datei ist die gemeinsame Absprache für alle Agents, egal welches Tool
(Vibe, JetBrains Air, sonstige). Jeder Agent, der einen Track übernimmt:

1. Trägt seinen Track in die Tabelle unten als "in Arbeit" mit Name/Datum ein.
2. Arbeitet **auf einem eigenen Branch** (`kompass-track-b` usw.), Basis `main`.
3. Fasst **nur die eigenen Dateien** an (Datei-Sperren unten), sonst Merge-Konflikte.
4. Committet nach jedem funktionierenden Schritt (AGENTS.md, "Arbeitsweise").
5. Trägt den Track nach dem Merge auf `main` als "fertig (Commit-Hash)" ein.
6. fasst den Ordner `ios/` nicht an (AGENTS.md).

## Status

| Track | Beschreibung | Status | Files (ausschließlich) |
|---|---|---|---|
| A | Datenmodell: `CompassEntry`, `Milestone`, `FunTask` in `shared/types.ts`, Dexie v3, Backup/Schema v3 | **fertig (97e47d7)** | `shared/types.ts`, `shared/schema/`, `web/src/db/database.ts`, `web/src/services/backup*` |
| B | Reine Regeln "Das habe ich schon geschafft" – zuerst Fixtures in `shared/testcases/compassStats.testcases.json`, dann `web/src/rules/compassStats.ts` + `compassStats.test.ts`. Nutzt bestehende Streak-Regeln (`web/src/rules/streaks.ts`). | **fertig (53ab4a8, gemerged)** | `web/src/rules/compassStats*`, `shared/testcases/compassStats.testcases.json` |
| C | Pinia-Store `web/src/stores/compass.ts` (CompassEntry pro Feld speicherbar, Milestones/FunTasks CRUD, "Kleiner Neustart"-Aktion). Muster: `stores/quests.ts`, `stores/habits.ts`, `db/repo.ts`. | **fertig (0320430, über Merge 44becc5 auf main)** | `web/src/stores/compass.ts`, `web/src/stores/compass.test.ts` |
| D | Kompass-Ansicht `/compass` (`CompassView.vue`) mit Mein Warum, Statistik, Wegmarken, FunTasks + Neustart-Button, Beratungshinweis; ProfileView-Einstieg + einmaliger Hinweis (Setting `compassHintSeen`). | **in Arbeit (Mistral Vibe, 2026-12-04, Branch `kompass-track-d`)** | `web/src/views/CompassView.vue`, `web/src/router/index.ts`, `web/src/views/ProfileView.vue` |
| E | Nur-Lesen-Ansicht `/compass/lost` ("Ich habe den Faden verloren"). | offen | `web/src/views/CompassLostView.vue`, `web/src/router/index.ts` |
| F | "Willkommen zurück" auf Heute (kein Event seit 3 Tagen) mit "Kleiner Neustart" und "Alle auf später verschieben" (ohne XP-Abzug, keine roten Rückstände). | **in Arbeit (Mistral Vibe, 2026-12-04, Branch `kompass-track-f`)** | `web/src/views/TodayView.vue`, `web/src/rules/compassWelcome*` |
| G | Abschlussverifikation: alle Tests, Build, Export-Import-Rundtrip, mobile Layout (44 px Touch-Ziele, 360 px ohne horizontales Scrollen). | offen | keine eigenen, nur Prüfungen |

## Reihenfolge

- **A ist fertig.** B, C und D können parallel starten (B und C hängen nur von A ab; D braucht B+C zur Laufzeit, kann parallel bauen und am Ende anbinden).
- E braucht C (Store). F braucht C und sollte nach D beginnen (Texte/Verhalten abstimmen).
- G zuletzt, wenn alle Tracks auf `main` sind.

## Bekannte Konfliktstellen

- `web/src/router/index.ts` – wird von **D** und **E** geändert. Abmachung: D legt `/compass` an, E fügt nur `/compass/lost` an anderer Stelle in das Routes-Array ein; im Konfliktfall E auf D rebasen.
- `web/src/views/ProfileView.vue` – wird von **D** geändert (Einstieg + Hinweis). A hat dort nur den Backup-Hinweistext angepasst (ist gemerged). Kein anderer Track fasst die Datei an.
- `web/src/views/TodayView.vue` – nur **F**.

## Verbindliche Vorgaben (aus AGENTS.md)

- Oberflächentexte auf Deutsch, Du-Form, nüchtern, ohne Moralisierung. Code/Bezeichner Englisch.
- Wörtliche Texte (Leerzustände, Beratungshinweise) stehen in AGENTS.md, Abschnitt "Kompass" – nicht neu erfinden.
- Keine neuen Stilelemente: vorhandene CSS-Variablen, Dark Mode, mobile first.
- Neue Regeln immer zuerst als Fixture beschreiben, Tests lesen Fixtures aus `shared/testcases/`.
- Verifikation pro Track: `npx vitest run` und `npm run build` in `web/` müssen grün sein.
