import 'dart:convert';

import 'package:drift/drift.dart';

import '../../../core/database/app_database.dart';

/// Batas aman body push (server membatasi total 500 baris / 1 MB).
const int syncPushBatchLimit = 200;
const int syncPullPageLimit = 200;

/// Pesan wajib bila server menolak waktu HP terlalu jauh di depan.
const String syncTimestampInFutureMessage =
    'Jam HP tidak sesuai, aktifkan waktu otomatis';

/// Bandingkan waktu sebagai DateTime (presisi milidetik), bukan teks ISO.
int parseTimestampMs(String? iso) {
  if (iso == null || iso.isEmpty) return 0;
  return DateTime.tryParse(iso)?.toUtc().millisecondsSinceEpoch ?? 0;
}

class SyncDebt {
  const SyncDebt({
    required this.id,
    required this.arah,
    required this.nama,
    required this.nomorWa,
    required this.nominalTotal,
    required this.tanggalPinjam,
    required this.jatuhTempo,
    required this.catatan,
    required this.pengingatH3,
    required this.pengingatH1,
    required this.pengingatH0,
    required this.createdAt,
    required this.updatedAt,
    required this.deletedAt,
  });

  factory SyncDebt.fromRow(DebtRow row) => SyncDebt(
        id: row.id,
        arah: row.arah,
        nama: row.nama,
        nomorWa: row.nomorWa,
        nominalTotal: row.nominalTotal,
        tanggalPinjam: row.tanggalPinjam,
        jatuhTempo: row.jatuhTempo,
        catatan: row.catatan,
        pengingatH3: row.pengingatH3,
        pengingatH1: row.pengingatH1,
        pengingatH0: row.pengingatH0,
        createdAt: row.createdAt,
        updatedAt: row.updatedAt,
        deletedAt: row.deletedAt,
      );

  factory SyncDebt.fromJson(Map<String, dynamic> json) => SyncDebt(
        id: json['id'] as String,
        arah: json['arah'] as String,
        nama: json['nama'] as String,
        nomorWa: json['nomor_wa'] as String?,
        nominalTotal: (json['nominal_total'] as num).toInt(),
        tanggalPinjam: json['tanggal_pinjam'] as String,
        jatuhTempo: json['jatuh_tempo'] as String,
        catatan: json['catatan'] as String?,
        pengingatH3: json['pengingat_h3'] as bool,
        pengingatH1: json['pengingat_h1'] as bool,
        pengingatH0: json['pengingat_h0'] as bool,
        createdAt: json['created_at'] as String,
        updatedAt: json['updated_at'] as String,
        deletedAt: json['deleted_at'] as String?,
      );

  final String id;
  final String arah;
  final String nama;
  final String? nomorWa;
  final int nominalTotal;
  final String tanggalPinjam;
  final String jatuhTempo;
  final String? catatan;
  final bool pengingatH3;
  final bool pengingatH1;
  final bool pengingatH0;
  final String createdAt;
  final String updatedAt;
  final String? deletedAt;

  Map<String, dynamic> toJson() => {
        'id': id,
        'arah': arah,
        'nama': nama,
        'nomor_wa': nomorWa,
        'nominal_total': nominalTotal,
        'tanggal_pinjam': tanggalPinjam,
        'jatuh_tempo': jatuhTempo,
        'catatan': catatan,
        'pengingat_h3': pengingatH3,
        'pengingat_h1': pengingatH1,
        'pengingat_h0': pengingatH0,
        'created_at': createdAt,
        'updated_at': updatedAt,
        'deleted_at': deletedAt,
      };

  /// Dipakai saat apply pull: isDirty selalu false (data berasal dari server).
  DebtsCompanion toCompanion() => DebtsCompanion(
        id: Value(id),
        arah: Value(arah),
        nama: Value(nama),
        nomorWa: Value(nomorWa),
        nominalTotal: Value(nominalTotal),
        tanggalPinjam: Value(tanggalPinjam),
        jatuhTempo: Value(jatuhTempo),
        catatan: Value(catatan),
        pengingatH3: Value(pengingatH3),
        pengingatH1: Value(pengingatH1),
        pengingatH0: Value(pengingatH0),
        createdAt: Value(createdAt),
        updatedAt: Value(updatedAt),
        deletedAt: Value(deletedAt),
        isDirty: const Value(false),
      );
}

class SyncPayment {
  const SyncPayment({
    required this.id,
    required this.debtId,
    required this.nominal,
    required this.tanggal,
    required this.createdAt,
    required this.updatedAt,
    required this.deletedAt,
  });

  factory SyncPayment.fromRow(PaymentRow row) => SyncPayment(
        id: row.id,
        debtId: row.debtId,
        nominal: row.nominal,
        tanggal: row.tanggal,
        createdAt: row.createdAt,
        updatedAt: row.updatedAt,
        deletedAt: row.deletedAt,
      );

  factory SyncPayment.fromJson(Map<String, dynamic> json) => SyncPayment(
        id: json['id'] as String,
        debtId: json['debt_id'] as String,
        nominal: (json['nominal'] as num).toInt(),
        tanggal: json['tanggal'] as String,
        createdAt: json['created_at'] as String,
        updatedAt: json['updated_at'] as String,
        deletedAt: json['deleted_at'] as String?,
      );

  final String id;
  final String debtId;
  final int nominal;
  final String tanggal;
  final String createdAt;
  final String updatedAt;
  final String? deletedAt;

  Map<String, dynamic> toJson() => {
        'id': id,
        'debt_id': debtId,
        'nominal': nominal,
        'tanggal': tanggal,
        'created_at': createdAt,
        'updated_at': updatedAt,
        'deleted_at': deletedAt,
      };

  PaymentsCompanion toCompanion() => PaymentsCompanion(
        id: Value(id),
        debtId: Value(debtId),
        nominal: Value(nominal),
        tanggal: Value(tanggal),
        createdAt: Value(createdAt),
        updatedAt: Value(updatedAt),
        deletedAt: Value(deletedAt),
        isDirty: const Value(false),
      );
}

class PushRowResult {
  const PushRowResult({required this.entity, required this.id, this.reason});

  final String entity;
  /// Null bila server menolak payload yang tidak memuat id valid.
  final String? id;
  final String? reason;
}

class PushResponse {
  const PushResponse({
    required this.acceptedDebts,
    required this.acceptedPayments,
    required this.skipped,
    required this.rejected,
  });

  factory PushResponse.fromJson(Map<String, dynamic> json) {
    final accepted = (json['accepted'] as Map<String, dynamic>? ?? const {});
    List<String> strings(List<dynamic>? list) =>
        [for (final item in list ?? const []) item as String];
    return PushResponse(
      acceptedDebts: strings(accepted['debts'] as List<dynamic>?),
      acceptedPayments: strings(accepted['payments'] as List<dynamic>?),
      skipped: [
        for (final item in json['skipped'] as List<dynamic>? ?? const [])
          PushRowResult(
            entity: (item as Map<String, dynamic>)['entity'] as String,
            id: item['id'] as String?,
            reason: item['reason'] as String?,
          ),
      ],
      rejected: [
        for (final item in json['rejected'] as List<dynamic>? ?? const [])
          PushRowResult(
            entity: (item as Map<String, dynamic>)['entity'] as String,
            id: item['id'] as String?,
            reason: item['reason'] as String?,
          ),
      ],
    );
  }

  final List<String> acceptedDebts;
  final List<String> acceptedPayments;
  final List<PushRowResult> skipped;
  final List<PushRowResult> rejected;
}

class PullResponse {
  const PullResponse({
    required this.debts,
    required this.payments,
    required this.nextCursor,
    required this.hasMore,
  });

  factory PullResponse.fromJson(Map<String, dynamic> json) => PullResponse(
        debts: [
          for (final item in json['debts'] as List<dynamic>? ?? const [])
            Map<String, dynamic>.from(item as Map<String, dynamic>),
        ],
        payments: [
          for (final item in json['payments'] as List<dynamic>? ?? const [])
            Map<String, dynamic>.from(item as Map<String, dynamic>),
        ],
        nextCursor: json['next_cursor'] as String?,
        hasMore: json['has_more'] as bool? ?? false,
      );

  final List<Map<String, dynamic>> debts;
  final List<Map<String, dynamic>> payments;
  final String? nextCursor;
  final bool hasMore;
}

/// Baris yang ditolak server, diingat berdasarkan (entity, id, updated_at).
/// Bila baris lokal berubah (updated_at lain), catatan ini otomatis tidak lagi
/// cocok sehingga baris tersebut dicoba kirim lagi.
class SyncBlockedEntry {
  const SyncBlockedEntry({
    required this.entity,
    required this.id,
    required this.updatedAt,
    required this.reason,
  });

  factory SyncBlockedEntry.fromJson(Map<String, dynamic> json) =>
      SyncBlockedEntry(
        entity: json['entity'] as String,
        id: json['id'] as String,
        updatedAt: json['updated_at'] as String,
        reason: json['reason'] as String,
      );

  final String entity;
  final String id;
  final String updatedAt;
  final String reason;

  Map<String, dynamic> toJson() => {
        'entity': entity,
        'id': id,
        'updated_at': updatedAt,
        'reason': reason,
      };

  bool matches(String entityValue, String idValue, String updatedAtValue) =>
      entity == entityValue && id == idValue && updatedAt == updatedAtValue;
}

List<SyncBlockedEntry> decodeBlockedRows(String? encoded) {
  if (encoded == null || encoded.isEmpty) return const [];
  try {
    final decoded = jsonDecode(encoded) as List<dynamic>;
    return [
      for (final item in decoded)
        SyncBlockedEntry.fromJson(Map<String, dynamic>.from(item as Map)),
    ];
  } catch (_) {
    return const [];
  }
}

String encodeBlockedRows(List<SyncBlockedEntry> entries) =>
    jsonEncode([for (final entry in entries) entry.toJson()]);

/// Hasil satu siklus sinkronisasi. [ok] = tidak ada kegagalan jaringan/HTTP
/// yang menghentikan siklus; [hasUnsent] = masih ada baris belum terkirim
/// (dirty atau ditolak server), dipakai pada aturan Keluar.
class SyncRunOutcome {
  const SyncRunOutcome({
    required this.ok,
    required this.hasUnsent,
    required this.pendingCount,
    required this.blockedCount,
    this.errorCode,
    this.errorMessage,
    this.pushedDebts = 0,
    this.pushedPayments = 0,
    this.pulledDebts = 0,
    this.pulledPayments = 0,
  });

  final bool ok;
  final bool hasUnsent;
  final int pendingCount;
  final int blockedCount;
  final String? errorCode;
  final String? errorMessage;
  final int pushedDebts;
  final int pushedPayments;
  final int pulledDebts;
  final int pulledPayments;
}

class SyncProfileMissingException implements Exception {
  @override
  String toString() => 'BELUM_ADA_PROFIL';
}

class SyncHttpException implements Exception {
  SyncHttpException(this.statusCode, this.code, this.message);
  final int statusCode;
  final String? code;
  final String message;

  @override
  String toString() => 'SyncHttpException($statusCode, $code, $message)';
}

class SyncTransportException implements Exception {
  const SyncTransportException(this.message);
  final String message;

  @override
  String toString() => 'SyncTransportException($message)';
}
