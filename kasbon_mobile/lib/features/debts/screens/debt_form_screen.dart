import 'package:flutter/material.dart';

import '../../../widgets/placeholder_screen.dart';

class DebtFormScreen extends StatelessWidget {
  const DebtFormScreen({super.key, this.debtId});

  final String? debtId;

  @override
  Widget build(BuildContext context) {
    final title = debtId == null ? 'Tambah Catatan' : 'Edit Catatan';
    return PlaceholderScreen(title: title);
  }
}
