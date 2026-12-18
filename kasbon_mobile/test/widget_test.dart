import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:kasbon_mobile/main.dart';

void main() {
  testWidgets('App Kasbon dapat dirender', (WidgetTester tester) async {
    await tester.pumpWidget(const ProviderScope(child: KasbonApp()));
    await tester.pumpAndSettle();

    expect(find.text('Beranda'), findsWidgets);
  });
}
