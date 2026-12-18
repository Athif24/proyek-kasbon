import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'core/theme/app_theme.dart';
import 'routes/app_router.dart';

void main() {
  runApp(const ProviderScope(child: KasbonApp()));
}

class KasbonApp extends StatelessWidget {
  const KasbonApp({super.key, this.router});

  final GoRouter? router;

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: 'Kasbon',
      theme: AppTheme.light,
      routerConfig: router ?? createAppRouter(),
      debugShowCheckedModeBanner: false,
    );
  }
}
