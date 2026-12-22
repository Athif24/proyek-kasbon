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
    firebase_uid: text('firebase_uid').notNull(),
    nama: text('nama').notNull(),
    email: text('email').notNull(),
    nomor_wa: text('nomor_wa'),
    created_at: timestamptz('created_at').notNull().defaultNow(),
    updated_at: timestamptz('updated_at').notNull().defaultNow(),
    synced_at: timestamptz('synced_at').notNull().defaultNow(),
  },
  (table) => [
    uniqueIndex('users_firebase_uid_idx').on(table.firebase_uid),
    uniqueIndex('users_user_id_idx').on(table.user_id),
    index('users_user_synced_idx').on(table.user_id, table.synced_at, table.id),
  ],
)

export const claim_attempts = pgTable(
  'claim_attempts',
  {
    id: text('id').primaryKey(),
    firebase_uid: text('firebase_uid').notNull(),
    ip: text('ip'),
    created_at: timestamptz('created_at').notNull().defaultNow(),
  },
  (table) => [
    index('claim_attempts_uid_created_idx').on(table.firebase_uid, table.created_at),
    index('claim_attempts_ip_created_idx').on(table.ip, table.created_at),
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
export type ClaimAttemptRow = typeof claim_attempts.$inferSelect
export type DebtRow = typeof debts.$inferSelect
export type PaymentRow = typeof payments.$inferSelect
