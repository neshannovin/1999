import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shavix/ui/ava.dart';
import 'package:shavix/main.dart' show ShavixApp;
import 'package:shavix/ui/studio.dart';
import 'package:shavix/core/store.dart';

void main() {
  test('application entry point compiles', () => expect(const ShavixApp(), isA<StatelessWidget>()));
  test('both directions preserve language order', () {
    for (final text in [
      '{"source":"Hello","target":"سلام","lang":"en"}',
      '{"source":"سلام","target":"Hello","lang":"fa"}'
    ]) {
      final p = PairText.decode(text);
      expect(p.en, 'Hello');
      expect(p.fa, 'سلام');
    }
    expect(() => PairText.decode('{"lang":"en","source":"a","target":""}'),
        throwsFormatException);
  });
  testWidgets('studio at phone and desktop widths, all workshop pages',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    await Store.init();
    expect(Store.theme.value, 'lagoon');
    addTearDown(() => tester.binding.setSurfaceSize(null));
    for (final width in [340.0, 1100.0]) {
      await tester.binding.setSurfaceSize(Size(width, 900));
      await tester.pumpWidget(MaterialApp(
          home: Directionality(
              textDirection: TextDirection.rtl, child: Studio(go: (_) {}))));
      await tester.pumpAndSettle();
      expect(find.text('آوای مستقل • ۱۱۳'), findsOneWidget);
      expect(tester.takeException(), isNull);
      for (int i = -1; i < activities.length; i++) {
        await tester.pumpWidget(MaterialApp(
            home: Directionality(
                textDirection: TextDirection.rtl,
                child: Lab(i, key: ValueKey(i)))));
        await tester.pumpAndSettle();
        expect(find.text(i < 0 ? 'گفتار و ترجمه' : activities[i].$2),
            findsOneWidget);
        expect(tester.takeException(), isNull);
      }
    }
  });
}

