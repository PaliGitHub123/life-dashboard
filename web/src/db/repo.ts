import type { Table, UpdateSpec } from 'dexie'
import type { AppEvent, BaseEntity } from '@shared/types'
import { db } from './database'

/** UUID v4 via the Web Crypto API. */
export function newId(): string {
  return crypto.randomUUID()
}

/**
 * Strips Vue reactivity proxies from a value. IndexedDB's structured clone
 * cannot clone proxies (DataCloneError), so every object written to the
 * database must go through this.
 */
function plain<T>(value: T): T {
  return JSON.parse(JSON.stringify(value)) as T
}

/** Creates a soft-deletable entity; deletedAt stays null until deleted. */
export async function createEntity<T extends BaseEntity>(
  table: Table<T, string>,
  data: Omit<T, 'id' | 'createdAt' | 'updatedAt' | 'deletedAt'>,
): Promise<T> {
  const now = new Date().toISOString()
  const entity = plain({ ...data, id: newId(), createdAt: now, updatedAt: now, deletedAt: null } as T)
  await table.add(entity)
  return entity
}

/** Patches an entity and bumps updatedAt. */
export async function updateEntity<T extends BaseEntity>(
  table: Table<T, string>,
  id: string,
  patch: Partial<T>,
): Promise<void> {
  await table.update(id, plain({ ...patch, updatedAt: new Date().toISOString() }) as UpdateSpec<T>)
}

/** Deletion only ever sets deletedAt (important for the later sync). */
export async function softDelete<T extends BaseEntity>(table: Table<T, string>, id: string): Promise<void> {
  await updateEntity(table, id, { deletedAt: new Date().toISOString() } as Partial<T>)
}

export function notDeleted<T extends BaseEntity>(entity: T): boolean {
  return entity.deletedAt === null
}

/**
 * Appends an event to the log. Events are append-only: an id can never be
 * written twice, and there is no update or delete path.
 */
export async function appendEvent(event: AppEvent): Promise<void> {
  const existing = await db.events.get(event.id)
  if (existing !== undefined) {
    throw new Error(`Event ${event.id} already exists; the event log is append-only`)
  }
  await db.events.add(plain(event))
}
