import 'package:flutter_test/flutter_test.dart';

import 'package:kasbon_mobile/core/services/notification_api.dart';
import 'package:kasbon_mobile/models/enums/reminder_kind.dart';

void main() {
  test('ID notifikasi deterministik untuk id dan jenis yang sama', () {
    final a = notificationId('debt-123', ReminderKind.h1);
    final b = notificationId('debt-123', ReminderKind.h1);
    expect(a, b);
  });

  test('jenis pengingat berbeda tidak bertabrakan dan tetap positif', () {
    final ids = ReminderKind.values
        .map((jenis) => notificationId('debt-123', jenis))
        .toSet();
    expect(ids, hasLength(ReminderKind.values.length));
    for (final id in ids) {
      expect(id, greaterThanOrEqualTo(0));
      expect(id, lessThan(1 << 31));
    }
  });

  test('catatan berbeda menghasilkan ID berbeda', () {
    expect(
      notificationId('debt-1', ReminderKind.h0),
      isNot(notificationId('debt-2', ReminderKind.h0)),
    );
  });
}
