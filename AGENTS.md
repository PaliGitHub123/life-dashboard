# AGENTS.md

Persönliches Dashboard (Web-App): gamifiziert Studium, Job, Erholung und Beziehung.
Hauptproblem der Nutzerin/des Nutzers: Anfangen und Fokussieren beim Lernen.

## Struktur

- `web/` — Vue-App (Vue 3 `<script setup>`, Vite, TypeScript strict, Pinia, Vue Router)
- `web/src/rules/` — XP-, Level-, Streak-Regeln als reine Funktionen, **ohne** Vue- oder Dexie-Abhängigkeit (müssen später nach Swift portierbar sein)
- `shared/` — JSON-Schema (versioniert), Testfälle für XP- und Streak-Regeln
- `docs/` — Regeln, späterer Sync-Ablauf

## Konventionen

- Code und Bezeichner auf Englisch, Oberfläche auf Deutsch.
- Kein UI-Framework, eigenes schlichtes CSS mit CSS-Variablen in `web/src/assets/main.css`.
- Light Mode, Nothing-inspiriert: knochenfarbener Hintergrund `#f3f1ea`, Tinte `#131311`, Rot `#d71921` nur für Aktionen, Gelb `#f0b429` nur für Streaks/Wochenziele. Struktur über gepunktete Trennlinien statt Karten. Space Grotesk für Headlines und Zahlen. Keine Animationen außer dezente Übergänge.
- Mobile first, Breakpoint 768 px. Unter 768 px untere Leiste, darüber linke Seitenleiste. Touch-Ziele mind. 44 × 44 px, Eingabefelder mind. 16 px Schrift.
- Daten: Dexie (IndexedDB), kein Backend. Jede Entität hat `id`, `createdAt`, `updatedAt`, `deletedAt` (Soft-Delete). XP/Streaks/Münzen werden ausschließlich aus dem Event-Log berechnet, Ereignisse werden nur angehängt.
- Kein Punktabzug, keine Strafen. Erholung und Zeit zu zweit geben keine XP, haben aber Streaks.

## Befehle (in `web/`)

- `npm run dev` — Dev-Server
- `npm run test` — Vitest-Tests (Regeln gegen Testfälle aus `shared/testcases/`)
- `npm run build` — Produktions-Build

## Arbeitsweise

- In kleinen Schritten arbeiten, nach jedem funktionierenden Schritt committen.
- Regeln immer mit Tests.
- Vor größeren Entscheidungen, die nicht in der Spezifikation stehen, kurz nachfragen.
