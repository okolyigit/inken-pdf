import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:inken/features/viewer/page_insert_dialog.dart';
import 'package:inken/l10n/app_localizations.dart';
import 'package:inken/theme/inken_theme.dart';
import 'package:inken_core/inken_core.dart';

void main() {
  /// Pencereyi açan düğme; sonuç [result]'a yazılır.
  Future<void> pump(
    WidgetTester t, {
    required void Function(PageTemplate?) result,
    List<Object> changes = const [],
    int index = 3,
  }) async {
    t.view.physicalSize = const Size(1280, 900);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      MaterialApp(
        theme: inkenTheme(Brightness.light),
        locale: const Locale('tr'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () async => result(
              await showPageInsertDialog(
                context,
                index: index,
                orientation: PageOrientation.portrait,
                onOrientation: (o) => (changes as List).add(o),
                color: PageColor.white,
                onColor: (c) => (changes as List).add(c),
                last: PageTemplate.grid,
              ),
            ),
            child: const Text('aç'),
          ),
        ),
      ),
    );
    await t.tap(find.text('aç'));
    await t.pumpAndSettle();
  }

  testWidgets('gruplar, bütün zeminler ve not', (t) async {
    await pump(t, result: (_) {});
    for (final g in ['Temel', 'Planlayıcı', 'Soru çözümü']) {
      expect(find.text(g), findsOneWidget);
    }
    for (final p in PageTemplate.values) {
      expect(
        find.byKey(ValueKey('page-insert-${p.name}')),
        findsOneWidget,
        reason: p.name,
      );
    }
    expect(find.text('3. sayfanın arkasına eklenir'), findsOneWidget);
    expect(find.text('Haftalık'), findsOneWidget);
    expect(find.text('4 soru'), findsOneWidget);
    expect(find.bySemanticsLabel('4 soruluk sayfa'), findsOneWidget);
    TemplateThumbnailPainter painterOf(PageTemplate p) =>
        t
                .widget<CustomPaint>(
                  find.descendant(
                    of: find.byKey(ValueKey('page-insert-${p.name}')),
                    matching: find.byType(CustomPaint),
                  ),
                )
                .painter!
            as TemplateThumbnailPainter;
    expect(
      painterOf(PageTemplate.grid).closeUp,
      isTrue,
      reason: 'temel zeminde yakın görünüm',
    );
    expect(painterOf(PageTemplate.plannerWeekly).closeUp, isFalse);
    expect(painterOf(PageTemplate.questions2).closeUp, isFalse);
  });

  testWidgets('küçük resme dokununca zemin döner, pencere kapanır', (t) async {
    PageTemplate? got;
    await pump(t, result: (v) => got = v);
    final q3 = find.byKey(const ValueKey('page-insert-questions3'));
    await t.ensureVisible(q3);
    await t.pumpAndSettle();
    await t.tap(q3);
    await t.pumpAndSettle();
    expect(got, PageTemplate.questions3);
    expect(find.byType(PageInsertDialog), findsNothing);
  });

  testWidgets('yön ve kâğıt hemen bildirilir; vazgeçince null', (t) async {
    final changes = <Object>[];
    PageTemplate? got = PageTemplate.blank;
    await pump(t, result: (v) => got = v, changes: changes);
    await t.tap(find.byKey(const ValueKey('seg-PageOrientation.landscape')));
    await t.tap(find.byKey(const ValueKey('page-insert-color-straw')));
    await t.pumpAndSettle();
    expect(changes, [PageOrientation.landscape, PageColor.straw]);
    final painter =
        t
                .widget<CustomPaint>(
                  find.descendant(
                    of: find.byKey(
                      const ValueKey('page-insert-plannerMonthly'),
                    ),
                    matching: find.byType(CustomPaint),
                  ),
                )
                .painter!
            as TemplateThumbnailPainter;
    expect(painter.color, PageColor.straw);
    expect(painter.pageWidth, greaterThan(painter.pageHeight));
    await t.tap(find.byKey(const ValueKey('page-insert-cancel')));
    await t.pumpAndSettle();
    expect(got, isNull);
  });

  testWidgets('ilk sayfanın önüne', (t) async {
    await pump(t, result: (_) {}, index: 0);
    expect(find.text('İlk sayfanın önüne eklenir'), findsOneWidget);
  });
}
