import { inArray, sql } from 'drizzle-orm'
import type { BatchItem } from 'drizzle-orm/batch'

import type {
  ProfileRepository,
  ProfileUser,
} from '../services/profile-service.js'
import type {
  DebtRecord,
  PaymentRecord,
  PullRow,
  PushOutcome,
  SyncRepository,
} from '../services/sync-service.js'
import { newId } from '../utils/token.js'
import type { Cursor } from '../utils/time.js'
import { getDb } from './client.js'
import { debts, payments, users } from './schema.js'

type ReturnedId = { id: string }
type QueryWithRows<T> = { rows: T[] }

const toProfileUser = (row: typeof users.$inferSelect): ProfileUser => ({
  id: row.id,
  user_id: row.user_id,
  firebase_uid: row.firebase_uid,
  nama: row.nama,
  email: row.email,
  nomor_wa: row.nomor_wa,
})

export class DbProfileRepository implements ProfileRepository {
  async findUserIdByFirebaseUid(firebaseUid: string): Promise<string | null> {
    const rows = await getDb()
      .select({ id: users.id })
      .from(users)
      .where(sql`${users.firebase_uid} = ${firebaseUid}`)
      .limit(1)
    return rows[0]?.id ?? null
  }

  async findUserByFirebaseUid(firebaseUid: string): Promise<ProfileUser | null> {
    const rows = await getDb()
      .select()
      .from(users)
      .where(sql`${users.firebase_uid} = ${firebaseUid}`)
      .limit(1)
    return rows[0] ? toProfileUser(rows[0]) : null
  }

  async findUserById(id: string): Promise<ProfileUser | null> {
    const rows = await getDb()
      .select()
      .from(users)
      .where(sql`${users.id} = ${id}`)
      .limit(1)
    return rows[0] ? toProfileUser(rows[0]) : null
  }

  async createUser(data: {
    firebase_uid: string
    nama: string
    email: string
    nomor_wa: string | null
  }): Promise<ProfileUser> {
    const id = newId()
    const rows = await getDb()
      .insert(users)
      .values({
        id,
        user_id: id,
        firebase_uid: data.firebase_uid,
        nama: data.nama,
        email: data.email,
        nomor_wa: data.nomor_wa,
      })
      .returning()
    return toProfileUser(rows[0])
  }
}

export class DbSyncRepository implements SyncRepository {
  async push(
    userId: string,
    debtsRows: DebtRecord[],
    paymentRows: PaymentRecord[],
  ): Promise<PushOutcome> {
    const statements: ReturnType<typeof sql>[] = []

    for (const row of debtsRows) {
      statements.push(sql`
        INSERT INTO debts (
          id, user_id, arah, nama, nomor_wa, nominal_total,
          tanggal_pinjam, jatuh_tempo, catatan,
          pengingat_h3, pengingat_h1, pengingat_h0,
          created_at, updated_at, deleted_at, synced_at
        ) VALUES (
          ${row.id}, ${userId}, ${row.arah}, ${row.nama}, ${row.nomor_wa}, ${row.nominal_total},
          ${row.tanggal_pinjam}::date, ${row.jatuh_tempo}::date, ${row.catatan},
          ${row.pengingat_h3}, ${row.pengingat_h1}, ${row.pengingat_h0},
          ${row.created_at}, ${row.updated_at}, ${row.deleted_at},
          date_trunc('milliseconds', now())
        )
        ON CONFLICT (id) DO UPDATE SET
          user_id = EXCLUDED.user_id,
          arah = EXCLUDED.arah,
          nama = EXCLUDED.nama,
          nomor_wa = EXCLUDED.nomor_wa,
          nominal_total = EXCLUDED.nominal_total,
          tanggal_pinjam = EXCLUDED.tanggal_pinjam,
          jatuh_tempo = EXCLUDED.jatuh_tempo,
          catatan = EXCLUDED.catatan,
          pengingat_h3 = EXCLUDED.pengingat_h3,
          pengingat_h1 = EXCLUDED.pengingat_h1,
          pengingat_h0 = EXCLUDED.pengingat_h0,
          created_at = EXCLUDED.created_at,
          updated_at = EXCLUDED.updated_at,
          deleted_at = EXCLUDED.deleted_at,
          synced_at = date_trunc('milliseconds', now())
        WHERE debts.user_id = EXCLUDED.user_id
          AND EXCLUDED.updated_at > debts.updated_at
        RETURNING id
      `)
    }

    for (const row of paymentRows) {
      statements.push(sql`
        INSERT INTO payments (
          id, user_id, debt_id, nominal, tanggal,
          created_at, updated_at, deleted_at, synced_at
        )
        SELECT
          ${row.id}, ${userId}, ${row.debt_id}, ${row.nominal}, ${row.tanggal}::date,
          ${row.created_at}, ${row.updated_at}, ${row.deleted_at},
          date_trunc('milliseconds', now())
        WHERE EXISTS (
          SELECT 1 FROM debts d
          WHERE d.id = ${row.debt_id} AND d.user_id = ${userId}
        )
        ON CONFLICT (id) DO UPDATE SET
          user_id = EXCLUDED.user_id,
          debt_id = EXCLUDED.debt_id,
          nominal = EXCLUDED.nominal,
          tanggal = EXCLUDED.tanggal,
          created_at = EXCLUDED.created_at,
          updated_at = EXCLUDED.updated_at,
          deleted_at = EXCLUDED.deleted_at,
          synced_at = date_trunc('milliseconds', now())
        WHERE payments.user_id = EXCLUDED.user_id
          AND EXCLUDED.updated_at > payments.updated_at
          AND EXISTS (
            SELECT 1 FROM debts d
            WHERE d.id = EXCLUDED.debt_id AND d.user_id = EXCLUDED.user_id
          )
        RETURNING id
      `)
    }

    if (statements.length === 0) {
      return { acceptedDebts: [], acceptedPayments: [], skipped: [] }
    }

    // neon-http batch butuh query Drizzle, bukan SQL mentah.
    const queries = statements.map((statement) => getDb().execute(statement))
    const results = (await getDb().batch(
      queries as unknown as [BatchItem<'pg'>, ...BatchItem<'pg'>[]],
    )) as unknown as QueryWithRows<ReturnedId>[]
    const accepted = new Set(results.flatMap((result) => result.rows.map((row) => row.id)))

    const skipped: PushOutcome['skipped'] = []
    const skippedDebts = debtsRows.filter((row) => !accepted.has(row.id))
    const skippedPayments = paymentRows.filter((row) => !accepted.has(row.id))

    if (skippedDebts.length > 0) {
      const existing = await getDb()
        .select({ id: debts.id, user_id: debts.user_id, updated_at: debts.updated_at })
        .from(debts)
        .where(inArray(debts.id, skippedDebts.map((row) => row.id)))
      const byId = new Map(existing.map((row) => [row.id, row]))
      for (const row of skippedDebts) {
        const found = byId.get(row.id)
        const reason =
          found && found.user_id === userId && found.updated_at >= row.updated_at
            ? 'not_newer'
            : 'not_allowed'
        skipped.push({ entity: 'debts', id: row.id, reason })
      }
    }

    if (skippedPayments.length > 0) {
      const existing = await getDb()
        .select({
          id: payments.id,
          user_id: payments.user_id,
          updated_at: payments.updated_at,
        })
        .from(payments)
        .where(inArray(payments.id, skippedPayments.map((row) => row.id)))
      const byId = new Map(existing.map((row) => [row.id, row]))
      for (const row of skippedPayments) {
        const found = byId.get(row.id)
        const reason =
          found && found.user_id === userId && found.updated_at >= row.updated_at
            ? 'not_newer'
            : 'not_allowed'
        skipped.push({ entity: 'payments', id: row.id, reason })
      }
    }

    return {
      acceptedDebts: debtsRows.filter((row) => accepted.has(row.id)).map((row) => row.id),
      acceptedPayments: paymentRows.filter((row) => accepted.has(row.id)).map((row) => row.id),
      skipped,
    }
  }

  async pull(
    userId: string,
    cursor: Cursor,
    limit: number,
  ): Promise<{ rows: PullRow[]; hasMore: boolean }> {
    const result = (await getDb().execute<PullRow>(sql`
      SELECT entity, id, synced_at, payload
      FROM (
        SELECT 'debts'::text AS entity, id, synced_at, to_jsonb(t) AS payload
        FROM debts t
        WHERE user_id = ${userId}
          AND (synced_at, id, 'debts'::text) > (
            ${cursor.synced_at}::timestamptz, ${cursor.id}, ${cursor.entity}
          )
        UNION ALL
        SELECT 'payments'::text AS entity, id, synced_at, to_jsonb(p) AS payload
        FROM payments p
        WHERE user_id = ${userId}
          AND (synced_at, id, 'payments'::text) > (
            ${cursor.synced_at}::timestamptz, ${cursor.id}, ${cursor.entity}
          )
      ) AS changes
      ORDER BY synced_at, id, entity
      LIMIT ${limit + 1}
    `)) as QueryWithRows<PullRow>
    const rows = result.rows.slice(0, limit)
    return { rows, hasMore: result.rows.length > limit }
  }
}

export const profileRepository = new DbProfileRepository()
export const syncRepository = new DbSyncRepository()
