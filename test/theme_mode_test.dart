import 'package:andromeda_pos/app.dart';
import 'package:andromeda_pos/auth/local_auth_service.dart';
import 'package:andromeda_pos/data/pos_service.dart';
import 'package:andromeda_pos/screens/settings_page.dart';
import 'package:andromeda_pos/theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'test_helpers.dart';

void main() {
  test('POS theme supports both brightness modes', () {
    final light = buildPosTheme();
    final dark = buildPosTheme(brightness: Brightness.dark);
    expect(light.brightness, Brightness.light);
    expect(dark.brightness, Brightness.dark);
    expect(dark.scaffoldBackgroundColor, isNot(light.scaffoldBackgroundColor));
  });

  testWidgets('app loads a saved dark theme preference', (tester) async {
    final repository = await createMemoryRepository();
    await repository.save('settings', {
      '_id': 'ui_preferences',
      'darkTheme': true,
    });
    await tester.pumpWidget(AndromedaPosApp(repository: repository));
    await tester.pumpAndSettle();
    final firstRunField = find.byKey(const Key('owner-name'));
    expect(firstRunField, findsOneWidget);
    expect(Theme.of(tester.element(firstRunField)).brightness, Brightness.dark);
  });

  testWidgets('settings dark theme switch persists the selection', (
    tester,
  ) async {
    final repository = await createMemoryRepository();
    final service = PosService(repository, userId: 'owner', userName: 'Owner');
    final auth = LocalAuthService(repository);
    const owner = LocalUser(
      id: 'owner',
      name: 'Owner',
      email: 'owner@example.com',
      role: 'admin',
    );
    var dark = false;
    await tester.pumpWidget(
      MaterialApp(
        theme: buildPosTheme(),
        home: StatefulBuilder(
          builder: (context, setState) => Theme(
            data: buildPosTheme(
              brightness: dark ? Brightness.dark : Brightness.light,
            ),
            child: Scaffold(
              body: SettingsPage(
                service: service,
                authService: auth,
                currentUser: owner,
                onRestored: () {},
                onDataChanged: () {},
                darkTheme: dark,
                onDarkThemeChanged: (enabled) {
                  setState(() => dark = enabled);
                  repository.save('settings', {
                    '_id': 'ui_preferences',
                    'darkTheme': enabled,
                  });
                },
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final toggle = find.byKey(const Key('dark-theme-toggle'));
    expect(toggle, findsOneWidget);

    await tester.tap(toggle);
    await tester.pumpAndSettle();
    expect(Theme.of(tester.element(toggle)).brightness, Brightness.dark);
    expect(
      (await repository.findById('settings', 'ui_preferences'))?['darkTheme'],
      isTrue,
    );
  });
}
