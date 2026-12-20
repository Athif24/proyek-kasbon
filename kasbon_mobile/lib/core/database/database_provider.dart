import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app_database.dart';

/// Provider database lokal. Bisa di-override dengan AppDatabase(NativeDatabase.memory())
/// di test.
final databaseProvider = Provider<AppDatabase>((ref) {
  final db = AppDatabase();
  ref.onDispose(db.close);
  return db;
});

/// Naik setiap kali tabel catatan/pembayaran berubah.
///
/// Provider turunan cukup me-watch tick ini, sehingga tidak perlu invalidate
/// manual di setiap titik simpan. Memakai `tableUpdates` dari drift: lebih
/// sederhana daripada mengubah semua query repository menjadi stream, dan
/// hanya bereaksi pada dua tabel yang memang dipakai turunan tersebut.
final databaseChangeTickProvider = StreamProvider<int>((ref) {
  final db = ref.watch(databaseProvider);
  return _hitungPerubahan(db);
});

Stream<int> _hitungPerubahan(AppDatabase db) async* {
  yield 0;
  var jumlah = 0;
  await for (final _ in db.tableUpdates(
    TableUpdateQuery.allOf([
      TableUpdateQuery.onTableName('debts'),
      TableUpdateQuery.onTableName('payments'),
    ]),
  )) {
    yield ++jumlah;
  }
}
