import 'dart:async';

import 'package:fl_clash/l10n/l10n.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/plugins/app.dart';
import 'package:fl_clash/state.dart';
import 'package:fl_clash/views/office_mode.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _Client extends Mock implements App {}

void main() {
  late _Client client;
  setUp(() {
    client = _Client();
    when(client.officeSettings).thenAnswer(
      (_) async => {'enabled': false, 'granted': false, 'packages': <String>[]},
    );
    when(client.getPackages).thenAnswer(
      (_) async => [
        for (final name in ['Mail', 'Calendar'])
          Package(
            packageName: 'org.example.$name',
            label: name,
            system: false,
            internet: true,
            lastUpdateTime: 1,
          ),
      ],
    );
    when(() => client.setOfficeSettings(any(), any())).thenAnswer((_) async {});
  });

  Future<void> open(WidgetTester tester) async {
    final container = ProviderContainer();
    globalState.container = container;
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
          ],
          supportedLocales: AppLocalizations.delegate.supportedLocales,
          home: OfficeModeView(client: client),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets(
    'filters packages and saves selection independently of the switch',
    (tester) async {
      await open(tester);
      await tester.enterText(find.byType(TextField), 'MAIL');
      await tester.pumpAndSettle();
      expect(find.text('Calendar'), findsNothing);
      await tester.tap(find.text('Mail'));
      await tester.pumpAndSettle();
      verify(
        () => client.setOfficeSettings(false, {'org.example.Mail'}),
      ).called(1);
      await tester.tap(find.byType(Switch));
      await tester.pumpAndSettle();
      verify(
        () => client.setOfficeSettings(true, {'org.example.Mail'}),
      ).called(1);
      expect(find.text(AppLocalizations.current.officeAccess), findsWidgets);
    },
  );

  testWidgets('failed save leaves the previous switch state intact', (
    tester,
  ) async {
    when(
      () => client.setOfficeSettings(any(), any()),
    ).thenThrow(StateError('save'));
    await open(tester);
    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();
    expect(find.text(AppLocalizations.current.officeError), findsOneWidget);
    expect(tester.widget<Switch>(find.byType(Switch)).value, isFalse);
  });

  testWidgets('closing during an async load is safe', (tester) async {
    final pending = Completer<List<Package>>();
    when(client.getPackages).thenAnswer((_) => pending.future);
    final container = ProviderContainer();
    globalState.container = container;
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          localizationsDelegates: const [AppLocalizations.delegate],
          home: OfficeModeView(client: client),
        ),
      ),
    );
    await tester.pump();
    await tester.pumpWidget(const SizedBox());
    pending.complete([]);
    await tester.pump();
    expect(tester.takeException(), isNull);
  });
}
