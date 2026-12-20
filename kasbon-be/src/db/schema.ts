import {
  boolean,
  date,
  index,
  integer,
  pgTable,
  text,
  timestamp,
  uniqueIndex,
} from 'drizzle-orm/pg-core'

const timestamptz = (name: string) => timestamp(name, { withTimezone: true })
// Pull memakai JS Date (milidetik), jadi kolom kursor disimpan presisi milidetik.
const timestamptzMs = (name: string) =>
  timestamp(name, { withTimezone: true, precision: 3 })

export const users = pgTable(
  'users',
  {
    id: text('id').primaryKey(),
    user_id: text('user_id').notNull(),
    nama: text('nama').notNull(),
    email: text('email').notNull(),
    nomor_wa: text('nomor_wa'),
    password_hash: text('password_hash').notNull(),
    created_at: timestamptz('created_at').notNull().defaultNow(),
    updated_at: timestamptz('updated_at').notNull().defaultNow(),
    synced_at: timestamptz('synced_at').notNull().defaultNow(),
  },
  (table) => [
    uniqueIndex('users_email_idx').on(table.email),
    uniqueIndex('users_user_id_idx').on(table.user_id),
    index('users_user_synced_idx').on(table.user_id, table.synced_at, table.id),
  ],
)

export const refresh_tokens = pgTable(
  'refresh_tokens',
  {
    id: text('id').primaryKey(),
    user_id: text('user_id').notNull(),
    family_id: text('family_id').notNull(),
    token_hash: text('token_hash').notNull(),
    replaced_at: timestamptz('replaced_at'),
    retry_used: boolean('retry_used').notNull().default(false),
    revoked_at: timestamptz('revoked_at'),
    expires_at: timestamptz('expires_at').notNull(),
    created_at: timestamptz('created_at').notNull().defaultNow(),
    synced_at: timestamptz('synced_at').notNull().defaultNow(),
  },
  (table) => [
    uniqueIndex('refresh_tokens_hash_idx').on(table.token_hash),
    index('refresh_tokens_user_synced_idx').on(table.user_id, table.synced_at, table.id),
    index('refresh_tokens_family_idx').on(table.family_id),
  ],
)

export const login_attempts = pgTable(
  'login_attempts',
  {
    id: text('id').primaryKey(),
    user_id: text('user_id'),
    email: text('email'),
    ip: text('ip'),
    kind: text('kind').notNull().default('login'),
    success: boolean('success').notNull().default(false),
    created_at: timestamptz('created_at').notNull().defaultNow(),
    synced_at: timestamptz('synced_at').notNull().defaultNow(),
  },
  (table) => [
    index('login_attempts_user_synced_idx').on(table.user_id, table.synced_at, table.id),
    index('login_attempts_lookup_idx').on(
      table.kind,
      table.email,
      table.ip,
      table.created_at,
    ),
  ],
)

export const debts = pgTable(
  'debts',
  {
    id: text('id').primaryKey(),
    user_id: text('user_id').notNull(),
    arah: text('arah').notNull(),
    nama: text('nama').notNull(),
    nomor_wa: text('nomor_wa'),
    nominal_total: integer('nominal_total').notNull(),
    tanggal_pinjam: date('tanggal_pinjam', { mode: 'string' }).notNull(),
    jatuh_tempo: date('jatuh_tempo', { mode: 'string' }).notNull(),
    catatan: text('catatan'),
    pengingat_h3: boolean('pengingat_h3').notNull().default(true),
    pengingat_h1: boolean('pengingat_h1').notNull().default(true),
    pengingat_h0: boolean('pengingat_h0').notNull().default(true),
    created_at: timestamptz('created_at').notNull(),
    updated_at: timestamptz('updated_at').notNull(),
    deleted_at: timestamptz('deleted_at'),
    synced_at: timestamptzMs('synced_at').notNull().defaultNow(),
  },
  (table) => [
    index('debts_user_synced_idx').on(table.user_id, table.synced_at, table.id),
    index('debts_user_updated_idx').on(table.user_id, table.updated_at),
    index('debts_user_deleted_due_idx').on(table.user_id, table.deleted_at, table.jatuh_tempo),
  ],
)

export const payments = pgTable(
  'payments',
  {
    id: text('id').primaryKey(),
    user_id: text('user_id').notNull(),
    debt_id: text('debt_id')
      .notNull()
      .references(() => debts.id, { onDelete: 'cascade' }),
    nominal: integer('nominal').notNull(),
    tanggal: date('tanggal', { mode: 'string' }).notNull(),
    created_at: timestamptz('created_at').notNull(),
    updated_at: timestamptz('updated_at').notNull(),
    deleted_at: timestamptz('deleted_at'),
    synced_at: timestamptzMs('synced_at').notNull().defaultNow(),
  },
  (table) => [
    index('payments_user_synced_idx').on(table.user_id, table.synced_at, table.id),
    index('payments_user_updated_idx').on(table.user_id, table.updated_at),
    index('payments_debt_idx').on(table.user_id, table.debt_id, table.deleted_at),
  ],
)

export type UserRow = typeof users.$inferSelect
export type RefreshTokenRow = typeof refresh_tokens.$inferSelect
export type DebtRow = typeof debts.$inferSelect
export type PaymentRow = typeof payments.$inferSelect
