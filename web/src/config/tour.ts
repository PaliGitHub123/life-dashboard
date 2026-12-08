export interface TourStep {
  /** Heading of the popup. */
  title: string
  /** Explaining text, one or two short sentences. */
  text: string
  /** CSS selector of the element to highlight; may be missing on the page. */
  selector?: string
}

/**
 * Guided tours, one per page. Texts follow the app voice: Du-Form, kurz,
 * nüchtern. Each sentence carries a fact; no staging, no dashes, no
 * decorative emphasis.
 */

export const TODAY_TOUR_STEPS: TourStep[] = [
  {
    title: 'Termine',
    text: 'Hier stehen deine Termine für heute. Erholung und Zeit zu zweit kannst du abhaken, wenn sie stattgefunden haben.',
    selector: 'section[aria-label="Termine heute"]',
  },
  {
    title: 'Wochenziele heute',
    text: 'Diese Rechnung zeigt, was heute übrig ist, um die Wochenziele bis Sonntag zu erreichen. Gezählt werden deine Ereignisse der Woche, die Ziele selbst stellst du in der Woche ein.',
    selector: 'section[aria-label="Wochenziel-Prognose"]',
  },
  {
    title: 'Quests',
    text: 'Hier stehen bis zu drei offene Quests. Über den Titel „Quests“ kommst du zu allen, eine neue legst du mit dem Plus an. „Kleiner machen“ an der ersten Quest teilt eine zu große Aufgabe in einen winzigen ersten Schritt.',
    selector: 'section[aria-label="Quests"]',
  },
  {
    title: 'Fokus',
    text: 'Der Fokus-Timer läuft 15 oder 25 Minuten mit einer Pause danach. Schon 5 Minuten zählen. Wenn dich etwas ablenkt, schreib es auf den Ablenkungszettel. Punktabzüge gibt es hier nicht.',
    selector: 'section[aria-label="Fokus"]',
  },
  {
    title: 'Habits',
    text: 'Deine Routinen für heute. Abhaken bringt XP und hält den Streak am Laufen. Freie Tage brechen nichts, und fehlt ein geplanter Tag, rettet ein Joker (einer pro Woche) den Streak.',
    selector: 'section[aria-label="Habits heute"]',
  },
  {
    title: 'Das war’s',
    text: 'Das war der Rundgang. Über das „?“ oben rechts startest du ihn jederzeit wieder. Im Profil liegt außerdem der Kompass, falls der Faden mal reißt.',
    selector: '.page-help',
  },
]

export const QUESTS_TOUR_STEPS: TourStep[] = [
  {
    title: 'Kategorien',
    text: 'Kategorien sortieren deine Quests, zum Beispiel Uni oder Job. Eigene kannst du hier anlegen und löschen.',
    selector: 'section[aria-label="Quest-Kategorien verwalten"]',
  },
  {
    title: 'Neue Quest',
    text: 'Schreib den Titel konkret: Übungsblatt 3, Aufgabe 1 statt nur Lernen. Die Größe bestimmt die XP, Datum und Kategorie kannst du optional dazunehmen.',
    selector: 'section[aria-label="Neue Quest"]',
  },
  {
    title: 'Deine Quests',
    text: 'Alle Quests nach Kategorie sortiert. Ziehe sie in eine andere Kategorie. Tippe auf eine Quest, um den vollen Titel zu sehen und sie abzuschließen oder zu löschen. Abschließen gibt dir die XP der Quest. Mit „Kleiner machen“ teilst du eine zu große Quest in einen winzigen ersten Schritt.',
    selector: 'section[aria-label="Quests nach Kategorie"]',
  },
  {
    title: 'Das war’s',
    text: 'Der Rundgang lässt sich über das „?“ oben rechts jederzeit wieder starten.',
    selector: '.page-help',
  },
]

export const WEEK_TOUR_STEPS: TourStep[] = [
  {
    title: 'Woche blättern',
    text: 'Mit ‹ und › gehst du eine Woche vor oder zurück, das + legt einen neuen Termin an. Termine können sich wöchentlich oder alle zwei Wochen wiederholen.',
    selector: '.week-head',
  },
  {
    title: 'Wochenziele',
    text: 'Deine Ziele für diese Woche mit Fortschritt, gezählt aus deinen Ereignissen: Fokusrunden, Erholung, Zeit zu zweit oder erledigte Quests. Über den Stift passt du ein Ziel an, mit + Ziel legst du ein neues an.',
    selector: 'div[aria-label="Wochenziele"]',
  },
  {
    title: 'Kalender',
    text: 'Deine Woche im Überblick. Erholung und Zeit zu zweit kannst du abhaken, wenn sie stattgefunden haben. Job-Schichten, die nur ein Vorschlag sind, bestätigst du direkt im Termin.',
    selector: 'div[aria-label="Wochenkalender"]',
  },
  {
    title: 'Das war’s',
    text: 'Der Rundgang lässt sich über das „?“ oben rechts jederzeit wieder starten.',
    selector: '.page-help',
  },
]

export const PROFILE_TOUR_STEPS: TourStep[] = [
  {
    title: 'Kompass',
    text: 'Der Kompass sammelt dein Warum, deine Zwischenziele und Spaßaufgaben. Er ist der Ort, an dem du den Faden wiederfindest, wenn die Motivation fehlt.',
    selector: 'section[aria-label="Kompass"]',
  },
  {
    title: 'Level und Münzen',
    text: 'Fokusrunden, Quests und abgehakte Habits bringen XP. XP bestimmen dein Level, und alle 10 XP gibt es eine Münze.',
    selector: 'section[aria-label="Level und Münzen"]',
  },
  {
    title: 'Belohnungen',
    text: 'Lege dir selbst Belohnungen fest und löse sie mit Münzen ein. Name und Preis legst du fest, eingelöste bleiben sichtbar.',
    selector: 'section[aria-label="Belohnungen"]',
  },
  {
    title: 'Habits',
    text: 'Neue Routinen legst du hier an: feste Wochentage oder ein Wochenziel wie 4 von 7.',
    selector: 'section[aria-label="Habits verwalten"]',
  },
  {
    title: 'Fokus-Routine',
    text: 'Deine persönliche Checkliste vor jeder Fokusrunde. Was hier steht, erscheint vor dem Start.',
    selector: 'section[aria-label="Fokus-Erinnerungen bearbeiten"]',
  },
  {
    title: 'Backup',
    text: 'Export sichert alle Daten als JSON-Datei, Import lädt sie zurück. Die Daten liegen nur auf diesem Gerät, also zieh ein Backup gelegentlich durch.',
    selector: 'section[aria-label="Backup"]',
  },
  {
    title: 'Das war’s',
    text: 'Der Rundgang lässt sich über das „?“ oben rechts jederzeit wieder starten.',
    selector: '.page-help',
  },
]

export const COMPASS_TOUR_STEPS: TourStep[] = [
  {
    title: 'Mein Warum',
    text: 'Drei Fragen, die du beantwortest, solange du motiviert bist. Über den Stift neben jeder Frage passt du die Frage an, zum Beispiel auf dein eigenes Studium oder deinen Job. Alles jederzeit änderbar.',
    selector: 'section[aria-label="Mein Warum"]',
  },
  {
    title: 'Das habe ich schon geschafft',
    text: 'Fokuszeit, erledigte Quests und längste Serie, gerechnet aus deinem Event-Log. Nichts davon wird gespeichert, die App rechnet bei jedem Öffnen neu.',
    selector: 'section[aria-label="Das habe ich schon geschafft"]',
  },
  {
    title: 'Zwischenziele',
    text: 'Etappen mit Datum, zum Beispiel Semester, Prüfungen oder ein Wunschziel. Das nächste Zwischenziel wird hervorgehoben und zeigt die Tage bis dahin. Über den Stift lässt sich ein Zwischenziel ändern, das × löscht es.',
    selector: 'section[aria-label="Zwischenziele"]',
  },
  {
    title: 'Kleiner Neustart',
    text: 'Sammle Spaßaufgaben und starte per Knopfdruck eine zufällige davon. 15 Minuten Fokus, keine Pflicht, die normalen XP gibt es trotzdem.',
    selector: 'section[aria-label="Kleiner Neustart"]',
  },
  {
    title: 'Noch ein Wort',
    text: 'Unten weist die App auf die psychologische Studienberatung hin, falls die fehlende Motivation über Wochen anhält. Sie ist meist kostenlos.',
    selector: 'section[aria-label="Beratungshinweis"]',
  },
  {
    title: 'Das war’s',
    text: 'Der Rundgang lässt sich über das „?“ oben rechts jederzeit wieder starten.',
    selector: '.page-help',
  },
]

export const COMPASS_LOST_TOUR_STEPS: TourStep[] = [
  {
    title: 'Mein Warum',
    text: 'Deine Antworten, nur zum Lesen. Ändern kannst du sie im Kompass.',
    selector: 'section[aria-label="Mein Warum"]',
  },
  {
    title: 'Das habe ich schon geschafft',
    text: 'Fokuszeit, erledigte Quests und längste Serie. Jede Zahl stammt aus deinem Event-Log.',
    selector: 'section[aria-label="Das habe ich schon geschafft"]',
  },
  {
    title: 'Nächstes Zwischenziel',
    text: 'Der nächste Termin auf deiner Route, mit den Tagen bis dahin.',
    selector: 'section[aria-label="Nächstes Zwischenziel"]',
  },
  {
    title: 'Kleiner Neustart',
    text: 'Wenn du magst: 15 Minuten mit einer zufälligen Spaßaufgabe. Keine Pflicht, normale XP gibt es trotzdem.',
    selector: 'section[aria-label="Kleiner Neustart"]',
  },
]
