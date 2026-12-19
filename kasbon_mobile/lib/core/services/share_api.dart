import 'dart:io';

import 'package:share_plus/share_plus.dart';

/// Lapisan tipis agar pemanggilan share sheet bisa di-override di test.
abstract class ShareApi {
  Future<void> shareFile(File file, {String? subject});
}

class ShareService implements ShareApi {
  @override
  Future<void> shareFile(File file, {String? subject}) async {
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(file.path)],
        subject: subject,
      ),
    );
  }
}
