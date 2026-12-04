export interface TourStep {
  /** Heading of the popup. */
  title: string
  /** Explaining text, one or two short sentences. */
  text: string
  /** CSS selector of the element to highlight; may be missing on the page. */
  selector?: string
}

/**
 * The guided tour on the Today page ("?" button). Kept short and sober:
 * one thing per step, no moralizing.
 */
export const TODAY_TOUR_STEPS: TourStep[] = [
  {
    title: 'Termine',
    text: 'Deine Termine des Tages: Uni, Job und eingeplante Zeit. Erholung und Zeit zu zweit kannst du hier abhaken.',
    selector: 'section[aria-label="Termine heute"]',
  },
  {
    title: 'Quests',
    text: 'Deine nächste Aufgabe steht hier. Große Aufgaben kannst du in kleine Schritte teilen — der nächste Schritt wird angezeigt.',
    selector: 'section[aria-label="Quests"]',
  },
  {
    title: 'Fokus',
    text: 'Der Fokus-Timer: 15/5 oder 25/5, und schon 5 Minuten zählen. Abgelenkt? Notiere es auf dem Ablenkungszettel — Abschweifen gibt keinen Punktabzug.',
    selector: 'section[aria-label="Fokus"]',
  },
  {
    title: 'Habits',
    text: 'Deine Routinen für heute. Abhaken gibt XP und wächst den Streak. Ein Joker pro Woche rettet den Streak, freie Tage brechen ihn nicht.',
    selector: 'section[aria-label="Habits heute"]',
  },
  {
    title: 'Das war’s',
    text: 'Diesen Rundgang kannst du jederzeit mit dem „?“ oben rechts wieder starten. Wenn der Faden mal reißt, hilft dir der Kompass im Profil.',
    selector: '.today-help',
  },
]
