import 'package:andromeda_pos/app.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'test_helpers.dart';

void main() {
  testWidgets('first launch asks for the first owner account', (tester) async {
    final repository = await createMemoryRepository();
    await tester.pumpWidget(AndromedaPosApp(repository: repository));
    await tester.pumpAndSettle();

    expect(find.text('Set up your POS'), findsOneWidget);
    expect(find.text('API server URL'), findsNothing);
    expect(find.byKey(const Key('owner-email')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
