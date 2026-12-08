import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wbc_counter/core/app_locale.dart';
import 'package:wbc_counter/generated/l10n.dart';
import 'package:wbc_counter/pages/home/model/total_cells_blood_model.dart';

void main() {
  test('resolves device languages and migrates old saved aliases', () {
    expect(resolveAppLocale('br', []), const Locale('pt'));
    expect(resolveAppLocale('us', []), const Locale('en'));
    expect(resolveAppLocale('pt_BR', []), const Locale('pt'));
    expect(resolveAppLocale(null, [const Locale('fil', 'PH')]),
        const Locale('tl'));
    expect(
        resolveAppLocale(null, [const Locale('de', 'DE')]), const Locale('de'));
    expect(
        resolveAppLocale('ZZ', [const Locale('fr', 'CA')]), const Locale('fr'));
    expect(resolveAppLocale(null, [const Locale('ja')]), const Locale('en'));
  });

  test('every supported catalog provides all messages and placeholders', () {
    Map<String, String> read(String code) {
      final data = jsonDecode(
        File('lib/l10n/intl_$code.arb').readAsStringSync(),
      ) as Map<String, dynamic>;
      expect(data['@@locale'], code);
      return {
        for (final entry in data.entries)
          if (!entry.key.startsWith('@')) entry.key: entry.value as String,
      };
    }

    final source = read('en');
    final placeholders = RegExp(r'\{\w+\}');
    for (final locale in S.delegate.supportedLocales) {
      final messages = read(locale.languageCode);
      expect(messages.keys.toSet(), source.keys.toSet(), reason: '$locale');
      for (final entry in source.entries) {
        Set<String?> parameters(String value) =>
            placeholders.allMatches(value).map((match) => match[0]).toSet();
        expect(parameters(messages[entry.key]!), parameters(entry.value),
            reason: '$locale: ${entry.key}');
      }
    }
  });

  testWidgets('changing locale updates app, Flutter and stock cell labels',
      (tester) async {
    final selected = ValueNotifier(const Locale('en'));
    addTearDown(selected.dispose);
    await tester.pumpWidget(ValueListenableBuilder<Locale>(
      valueListenable: selected,
      builder: (_, locale, __) => MaterialApp(
        locale: locale,
        supportedLocales: S.delegate.supportedLocales,
        localizationsDelegates: const [
          S.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        home: Builder(builder: (context) {
          final strings = S.of(context);
          return Column(children: [
            Text(strings.sendImageTitle),
            Text(strings.availableCredits(3)),
            Text(MaterialLocalizations.of(context).cancelButtonLabel),
            Text(TotalCellsBlood.localizedTitles(strings)['Linfócitos']!),
          ]);
        }),
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.text('Send image to Gemini?'), findsOneWidget);
    selected.value = const Locale('de');
    await tester.pumpAndSettle();
    expect(find.text('Bild an Gemini senden?'), findsOneWidget);
    expect(find.text('Verfügbares Guthaben: 3'), findsOneWidget);
    expect(find.text('Abbrechen'), findsOneWidget);
    expect(find.text('Lymphozyten'), findsOneWidget);
    selected.value = const Locale('pt');
    await tester.pumpAndSettle();
    expect(find.text('Enviar imagem ao Gemini?'), findsOneWidget);
    expect(find.text('Créditos disponíveis: 3'), findsOneWidget);
  });
}
