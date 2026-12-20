import { and, count, eq, gt, inArray, isNull, sql } from 'drizzle-orm'
import type { BatchItem } from 'drizzle-orm/batch'

import type {
  AuthRepository,
  AuthUser,
  RefreshInfo,
} from '../services/auth-service.js'
import type {
  DebtRecord,
  PaymentRecord,
  PullRow,
  PushOutcome,
  SyncRepository,
} from '../services/sync-service.js'
import { newId, newRefreshToken } from '../utils/token.js'
import type { Cursor } from '../utils/time.js'
import { getDb } from './client.js'
import { debts, login_attempts, payments, refresh_tokens, users } from './schema.js'

type ReturnedId = { id: string }
type QueryWithRows<T> = { rows: T[] }

const toAuthUser = (row: typeof users.$inferSelect): AuthUser => ({
  id: row.id,
  user_id: row.user_id,
  nama: row.nama,
  email: row.email,
  nomor_wa: row.nomor_wa,
  password_hash: row.password_hash,
})

export class DbAuthRepository implements AuthRepository {
  async findUserByEmail(email: string): Promise<AuthUser | null> {
    const rows = await getDb()
      .select()
      .from(users)
      .where(eq(users.email, email))
      .limit(1)
    return rows[0] ? toAuthUser(rows[0]) : null
  }

  async findUserById(id: string): Promise<AuthUser | null> {
    const rows = await getDb()
      .select()
      .from(users)
      .where(eq(users.id, id))
      .limit(1)
    return rows[0] ? toAuthUser(rows[0]) : null
  }

  async createUser(data: {
    nama: string
    email: string
    nomor_wa: string | null
    password_hash: string
  }): Promise<AuthUser> {
    const id = newId()
    const rows = await getDb()
      .insert(users)
      .values({
        id,
        user_id: id,
        nama: data.nama,
        email: data.email,
        nomor_wa: data.nomor_wa,
        password_hash: data.password_hash,
      })
      .returning()
    return toAuthUser(rows[0])
  }

  async countAttempts(filter: {
    kind: string
    email?: string
    ip?: string
    success?: boolean
    since: Date
  }): Promise<number> {
    const conditions = [
      eq(login_attempts.kind, filter.kind),
      gt(login_attempts.created_at, filter.since),
      filter.email ? eq(login_attempts.email, filter.email) : undefined,
      filter.ip ? eq(login_attempts.ip, filter.ip) : undefined,
      filter.success === undefined ? undefined : eq(login_attempts.success, filter.success),
    ]
    const rows = await getDb()
      .select({ value: count() })
      .from(login_attempts)
      .where(and(...conditions))
    return Number(rows[0]?.value ?? 0)
  }

  async recordAttempt(data: {
    user_id?: string | null
    email?: string | null
    ip?: string | null
    kind: string
    success: boolean
  }): Promise<void> {
    await getDb().insert(login_attempts).values({
      id: newId(),
      user_id: data.user_id ?? null,
      email: data.email ?? null,
      ip: data.ip ?? null,
      kind: data.kind,
      success: data.success,
    })
  }

  async findRefreshByHash(token_hash: string): Promise<RefreshInfo | null> {
    const rows = await getDb()
      .select()
      .from(refresh_tokens)
      .where(eq(refresh_tokens.token_hash, token_hash))
      .limit(1)
    const row = rows[0]
    if (!row) return null
    return {
      id: row.id,
      user_id: row.user_id,
      family_id: row.family_id,
      replaced_at: row.replaced_at,
      retry_used: row.retry_used,
      revoked_at: row.revoked_at,
      expires_at: row.expires_at,
    }
  }

  async insertRefreshToken(data: {
    user_id: string
    family_id: string
    token_hash: string
    expires_at: Date
  }): Promise<void> {
    await getDb().insert(refresh_tokens).values({
      id: newId(),
      user_id: data.user_id,
      family_id: data.family_id,
      token_hash: data.token_hash,
      expires_at: data.expires_at,
    })
  }

  async rotateActiveToken(
    id: string,
    next_token_hash: string,
  ): Promise<{ user_id: string; family_id: string } | null> {
    return this.rotate(sql`
      WITH rotated AS (
        UPDATE refresh_tokens
        SET replaced_at = now(), synced_at = now()
        WHERE id = ${id}
          AND replaced_at IS NULL
          AND revoked_at IS NULL
          AND expires_at > now()
        RETURNING user_id, family_id
      )
      INSERT INTO refresh_tokens (id, user_id, family_id, token_hash, expires_at, synced_at)
      SELECT ${newId()}, user_id, family_id, ${next_token_hash}, now() + interval '30 days', now()
      FROM rotated
      RETURNING user_id, family_id
    `)
  }

  async rotateRetryToken(
    id: string,
    next_token_hash: string,
  ): Promise<{ user_id: string; family_id: string } | null> {
    return this.rotate(sql`
      WITH rotated AS (
        UPDATE refresh_tokens
        SET replaced_at = now(), retry_used = true, synced_at = now()
        WHERE id = ${id}
          AND replaced_at IS NOT NULL
          AND replaced_at > now() - interval '90 seconds'
          AND retry_used = false
          AND revoked_at IS NULL
          AND expires_at > now()
        RETURNING user_id, family_id
      )
      INSERT INTO refresh_tokens (id, user_id, family_id, token_hash, expires_at, synced_at)
      SELECT ${newId()}, user_id, family_id, ${next_token_hash}, now() + interval '30 days', now()
      FROM rotated
      RETURNING user_id, family_id
    `)
  }

  private async rotate(
    query: ReturnType<typeof sql>,
  ): Promise<{ user_id: string; family_id: string } | null> {
    const result = (await getDb().execute<{ user_id: string; family_id: string }>(query)) as QueryWithRows<{
      user_id: string
      family_id: string
    }>
    return result.rows[0] ?? null
  }

  async revokeFamily(family_id: string): Promise<void> {
    await getDb()
      .update(refresh_tokens)
      .set({ revoked_at: sql`now()`, synced_at: sql`now()` })
      .where(and(eq(refresh_tokens.family_id, family_id), isNull(refresh_tokens.revoked_at)))
  }

  async resetPasswordAndRevoke(userId: string, password_hash: string): Promise<void> {
    await getDb().batch([
      getDb()
        .update(users)
        .set({ password_hash, updated_at: sql`now()`, synced_at: sql`now()` })
        .where(eq(users.id, userId)),
      getDb()
        .update(refresh_tokens)
        .set({ revoked_at: sql`now()`, synced_at: sql`now()` })
        .where(and(eq(refresh_tokens.user_id, userId), isNull(refresh_tokens.revoked_at))),
    ])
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

export const authRepository = new DbAuthRepository()
export const syncRepository = new DbSyncRepository()

/** Retensi oportunistik: dijalankan lewat `npm run db:cleanup`, tanpa cron. */
export async function cleanupExpiredData(): Promise<{
  loginAttempts: number
  refreshTokens: number
}> {
  const attempts = await getDb()
    .delete(login_attempts)
    .where(sql`${login_attempts.created_at} < now() - interval '24 hours'`)
    .returning({ id: login_attempts.id })

  const tokens = await getDb()
    .delete(refresh_tokens)
    .where(sql`
      (${refresh_tokens.revoked_at} IS NOT NULL OR ${refresh_tokens.expires_at} < now())
      AND coalesce(${refresh_tokens.revoked_at}, ${refresh_tokens.expires_at})
        < now() - interval '7 days'
    `)
    .returning({ id: refresh_tokens.id })

  return { loginAttempts: attempts.length, refreshTokens: tokens.length }
}
