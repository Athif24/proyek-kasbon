import 'package:flutter/material.dart';

import '../../../widgets/placeholder_screen.dart';

class DebtDetailScreen extends StatelessWidget {
  const DebtDetailScreen({super.key, required this.debtId});

  final String debtId;

  @override
  Widget build(BuildContext context) {
    return const PlaceholderScreen(title: 'Detail Catatan');
  }
}
