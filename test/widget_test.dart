import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:chakki_flow/main.dart';

void main() {
  testWidgets('ChakkiFlow app starts successfully', (tester) async {
    await tester.pumpWidget(const ProviderScope(child: ChakkiFlowApp()));

    // Allow the initial frame and asynchronous loading to begin.
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    expect(find.text('ChakkiFlow'), findsWidgets);
  });
}
