// @vitest-environment happy-dom
import { beforeEach, describe, expect, it, vi } from 'vitest'
import 'fake-indexeddb/auto'
import { createPinia, setActivePinia } from 'pinia'
import { db } from '@/db/database'
import { useCompassStore } from './compass'

describe('compass store', () => {
  beforeEach(async () => {
    setActivePinia(createPinia())
    await Promise.all(db.tables.map((table) => table.clear()))
  })

  it('creates one entry per person and saves each of the three fields on its own', async () => {
    const compass = useCompassStore()
    await compass.load()
    expect(compass.entry).toBeNull()

    await compass.saveEntryField('whyStudy', 'Ich will bauen, nicht nur auswendig lernen.')
    await compass.saveEntryField('wantToReach', 'Ein Jahr als Entwickler arbeiten.')

    const stored = await db.compassEntries.toArray()
    expect(stored).toHaveLength(1)
    expect(stored[0]).toMatchObject({
      whyStudy: 'Ich will bauen, nicht nur auswendig lernen.',
      wantToReach: 'Ein Jahr als Entwickler arbeiten.',
      whatExcited: '',
    })

    await compass.saveEntryField('whatExcited', 'Die ersten eigenen Programme.')
    const reloaded = await db.compassEntries.toArray()
    expect(reloaded).toHaveLength(1)
    expect(reloaded[0].whatExcited).toBe('Die ersten eigenen Programme.')
    expect(compass.entry?.whyStudy).toBe('Ich will bauen, nicht nur auswendig lernen.')
  })

  it('saves a custom question as its own field and resolves it back to the default when empty', async () => {
    const compass = useCompassStore()
    await compass.load()

    await compass.saveEntryField('whyStudyQuestion', 'Warum lerne ich Japanisch?')
    expect(compass.entry?.whyStudyQuestion).toBe('Warum lerne ich Japanisch?')
    expect(compass.entry?.whyStudy).toBe('')

    const stored = await db.compassEntries.toArray()
    expect(stored).toHaveLength(1)
    expect(stored[0]).toMatchObject({
      whyStudyQuestion: 'Warum lerne ich Japanisch?',
      whyStudy: '',
      wantToReachQuestion: '',
    })

    await compass.saveEntryField('whyStudyQuestion', '')
    expect(compass.entry?.whyStudyQuestion).toBe('')
  })

  it('manages milestones as a chronological list and keeps the next open one highlighted', async () => {
    const compass = useCompassStore()
    await compass.load()

    const exam = await compass.addMilestone({ title: 'Erste Prüfung', date: '2027-02-15', kind: 'exam' })
    const semester = await compass.addMilestone({ title: 'Semesterende', date: '2026-12-31', kind: 'semester' })
    expect(compass.milestones.map((milestone) => milestone.title)).toEqual(['Semesterende', 'Erste Prüfung'])
    expect(compass.nextMilestone?.title).toBe('Semesterende')

    await compass.setMilestoneDone(semester, true)
    expect(compass.nextMilestone?.title).toBe('Erste Prüfung')
    expect((await db.milestones.get(semester.id))?.doneAt).not.toBeNull()

    await compass.updateMilestone(exam, { title: 'Zweite Prüfung', date: '2027-03-01', kind: 'exam' })
    expect(compass.milestones.find((milestone) => milestone.id === exam.id)).toMatchObject({
      title: 'Zweite Prüfung',
      date: '2027-03-01',
    })

    await compass.deleteMilestone(exam)
    expect(compass.milestones.some((milestone) => milestone.id === exam.id)).toBe(false)
    expect((await db.milestones.get(exam.id))?.deletedAt).not.toBeNull()
  })

  it('manages fun tasks with soft delete', async () => {
    const compass = useCompassStore()
    await compass.load()

    const task = await compass.addFunTask('  Mit einer kleinen Idee spielen  ')
    expect(task.title).toBe('Mit einer kleinen Idee spielen')

    await compass.updateFunTask(task, 'Einen Spaziergang machen')
    expect(compass.funTasks[0].title).toBe('Einen Spaziergang machen')

    await compass.deleteFunTask(task)
    expect(compass.funTasks).toHaveLength(0)
    expect((await db.funTasks.get(task.id))?.deletedAt).not.toBeNull()
  })

  it('starts a 15-minute focus round with a random fun task and returns null when the list is empty', async () => {
    const compass = useCompassStore()
    await compass.load()

    expect(await compass.restart()).toBeNull()

    const random = vi.spyOn(Math, 'random').mockReturnValue(0.9)
    await compass.addFunTask('Erste Aufgabe')
    await compass.addFunTask('Zweite Aufgabe')

    const picked = await compass.restart()
    random.mockRestore()
    // The store may sort equal createdAt values by uuid, so derive the
    // expected task from the store's current order instead of a fixed one.
    const expected = compass.funTasks[Math.floor(0.9 * compass.funTasks.length)]
    expect(picked?.id).toBe(expected.id)
    const open = await db.focusSessions.filter((session) => session.endedAt === null).toArray()
    expect(open).toHaveLength(1)
  })
})
