import { describe, expect, it } from 'vitest'

import { decodeCursor } from '../utils/time.js'
import type {
  DebtRecord,
  PaymentRecord,
  PullRow,
  SkippedRow,
  SyncRepository,
} from './sync-service.js'
import { FUTURE_TOLERANCE_MS, SyncService } from './sync-service.js'

const DEBT_ID = '11111111-1111-4111-8111-111111111111'
const PAYMENT_ID = '22222222-2222-4222-8222-222222222222'
const FUTURE_DEBT_ID = '33333333-3333-4333-8333-333333333333'
const FUTURE_PAYMENT_ID = '44444444-4444-4444-8444-444444444444'
const TIME = '2026-01-01T00:00:00.000Z'

const validDebt = {
  id: DEBT_ID,
  arah: 'piutang',
  nama: 'Satu',
  nominal_total: 1000,
  tanggal_pinjam: '2026-01-01',
  jatuh_tempo: '2026-01-05',
  pengingat_h3: true,
  pengingat_h1: true,
  pengingat_h0: true,
  created_at: TIME,
  updated_at: TIME,
}

const validPayment = {
  id: PAYMENT_ID,
  debt_id: DEBT_ID,
  nominal: 500,
  tanggal: '2026-01-02',
  created_at: TIME,
  updated_at: TIME,
}

class FakeSyncRepository implements SyncRepository {
  pushed: { debts: DebtRecord[]; payments: PaymentRecord[] } | null = null
  skipped: SkippedRow[] = []

  async push(_userId: string, debts: DebtRecord[], payments: PaymentRecord[]) {
    this.pushed = { debts, payments }
    return {
      acceptedDebts: debts.map((row) => row.id),
      acceptedPayments: payments.map((row) => row.id),
      skipped: this.skipped,
    }
  }

  async pull(): Promise<{ rows: PullRow[]; hasMore: boolean }> {
    return {
      rows: [
        {
          entity: 'debts',
          id: DEBT_ID,
          synced_at: new Date(TIME),
          payload: { ...validDebt, synced_at: TIME, nomor_wa: null, catatan: null, deleted_at: null },
        },
        {
          entity: 'payments',
          id: PAYMENT_ID,
          synced_at: new Date(TIME),
          payload: { ...validPayment, synced_at: TIME, deleted_at: null },
        },
      ],
      hasMore: false,
    }
  }
}

describe('SyncService', () => {
  it('push memisahkan baris valid dan tidak valid', async () => {
    const repo = new FakeSyncRepository()
    const service = new SyncService(repo)
    const result = await service.push('user-1', {
      debts: [validDebt, { ...validDebt, arah: 'salah' }],
      payments: [validPayment],
    })

    expect(result.accepted.debts).toEqual([DEBT_ID])
    expect(result.accepted.payments).toEqual([PAYMENT_ID])
    expect(result.rejected).toHaveLength(1)
    expect(result.rejected[0]?.reason).toBe('invalid_payload')
    expect(repo.pushed?.debts[0]?.updated_at).toBeInstanceOf(Date)
    expect(result.server_time).toMatch(/^\d{4}-\d{2}-\d{2}T/)
  })

  it('push menolak total lebih dari 500 baris', async () => {
    const service = new SyncService(new FakeSyncRepository())
    await expect(
      service.push('user-1', { debts: Array.from({ length: 501 }, () => validDebt) }),
    ).rejects.toThrow()
  })

  it('pull memetakan baris dan menghasilkan kursor', async () => {
    const service = new SyncService(new FakeSyncRepository())
    const result = await service.pull('user-1', { limit: '1' })
    expect(result.debts).toHaveLength(1)
    expect(result.debts[0]?.nominal_total).toBe(1000)
    expect(result.payments[0]?.debt_id).toBe(DEBT_ID)
    expect(decodeCursor(result.next_cursor).id).toBe(PAYMENT_ID)
    expect(decodeCursor(result.next_cursor).entity).toBe('payments')
    expect(result.has_more).toBe(false)
  })

  it('push menolak created_at atau updated_at terlalu jauh di depan', async () => {
    const repo = new FakeSyncRepository()
    const service = new SyncService(repo)
    const future = new Date(Date.now() + FUTURE_TOLERANCE_MS + 60_000).toISOString()
    const result = await service.push('user-1', {
      debts: [{ ...validDebt, id: FUTURE_DEBT_ID, updated_at: future }],
      payments: [{ ...validPayment, id: FUTURE_PAYMENT_ID, created_at: future }],
    })

    expect(result.accepted.debts).toEqual([])
    expect(result.accepted.payments).toEqual([])
    expect(result.rejected.map((row) => row.reason)).toEqual([
      'timestamp_in_future',
      'timestamp_in_future',
    ])
    expect(repo.pushed?.debts).toEqual([])
    expect(repo.pushed?.payments).toEqual([])
  })

  it('push menerima waktu di dalam toleransi', async () => {
    const repo = new FakeSyncRepository()
    const service = new SyncService(repo)
    const almostFuture = new Date(Date.now() + FUTURE_TOLERANCE_MS - 1000).toISOString()
    const result = await service.push('user-1', {
      debts: [{ ...validDebt, updated_at: almostFuture }],
    })

    expect(result.accepted.debts).toEqual([DEBT_ID])
    expect(result.rejected).toEqual([])
  })

  it('push meneruskan alasan not_newer dan not_allowed dari repository', async () => {
    const repo = new FakeSyncRepository()
    repo.skipped = [
      { entity: 'debts', id: DEBT_ID, reason: 'not_newer' },
      { entity: 'payments', id: PAYMENT_ID, reason: 'not_allowed' },
    ]
    const service = new SyncService(repo)
    const result = await service.push('user-1', {
      debts: [validDebt],
      payments: [validPayment],
    })

    expect(result.skipped).toEqual(repo.skipped)
  })
})
