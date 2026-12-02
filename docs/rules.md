# Regeln

XP, Level, Münzen und Streaks werden ausschließlich aus dem **Event-Log** berechnet.
Ereignisse werden nur angehängt, nie verändert oder gelöscht. Kein Punktabzug, keine Strafen.

## Ereignisse

| Ereignis | XP |
|---|---|
| Mini-Start (ab 5 Min Fokus) | 5 |
| Fokusrunde 15 Min | 10 |
| Fokusrunde 25 Min | 20 |
| Quest klein / mittel / groß | 10 / 20 / 40 |
| Habit abgehakt | 5 |
| Erholung / Zeit zu zweit abgehakt | 0 (Streak ja, XP nein) |
| Joker / Belohnung eingelöst | 0 |

Startwerte liegen in `shared/config/defaults.json` und sind dort leicht änderbar.

## Level und Münzen

- Level n braucht insgesamt `100 * n * (n + 1) / 2` XP (Level 1 ab 100, Level 2 ab 300, Level 3 ab 600, …).
- 1 Münze pro 10 XP (`floor(gesamtXP / 10)`), eingelöste Belohnungen werden abgezogen.

## Streaks

Berechnung in `web/src/rules/streaks.ts`, Testfälle in `shared/testcases/streaks.testcases.json`.

- **Habits mit festen Wochentagen:** Nur die eingestellten Tage zählen. Freie Tage brechen den Streak nie. Ein verpasster Termin-Tage bricht den Streak, außer ein Joker rettet ihn.
- **Habits mit Wochenziel ("4 von 7"):** Der Streak zählt volle Wochen. Die laufende Woche bricht nie, solange das Ziel noch erreichbar ist. Eine abgeschlossene Woche unter dem Ziel bricht, außer ein Joker rettet sie.
- **Joker:** 1 pro Habit und ISO-Woche, rettet genau einen verpassten Tag bzw. eine verpasste Woche.
- **Lernen:** Streak über Tage mit mindestens einer Fokus-Session (Mini-Start zählt mit).
- **Erholung / Zeit zu zweit:** Streak über Tage mit abgehaktem Block der jeweiligen Kategorie.
- „Heute" bricht nie einen Streak, solange der Tag läuft.

## Wochenziele (Startwerte)

6 Fokusrunden · 3 Erholungsblöcke · 2 Termine zu zweit.
