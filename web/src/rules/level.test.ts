import { describe, expect, it } from 'vitest'
import testcases from '@shared/testcases/level.testcases.json'
import { levelInfo, levelFromXp, totalXpForLevel } from './level'

describe('level rules (testcases from shared/testcases/level.testcases.json)', () => {
  it.each(testcases.cases)('$name', (testCase) => {
    expect(levelFromXp(testCase.xp)).toBe(testCase.expectedLevel)
    const info = levelInfo(testCase.xp)
    expect(info.level).toBe(testCase.expectedLevel)
    expect(info.xpIntoLevel).toBe(testCase.expectedXpIntoLevel)
    expect(info.xpForNextLevel).toBe(testCase.expectedXpForNextLevel)
  })
})

describe('level curve', () => {
  it('level n needs 100 * n * (n + 1) / 2 xp in total', () => {
    expect(totalXpForLevel(1)).toBe(100)
    expect(totalXpForLevel(2)).toBe(300)
    expect(totalXpForLevel(3)).toBe(600)
    expect(totalXpForLevel(10)).toBe(5500)
  })
})
