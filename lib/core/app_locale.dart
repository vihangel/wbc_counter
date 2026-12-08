import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:wbc_counter/generated/l10n.dart';

final appLocale = ValueNotifier<Locale>(const Locale('en'));

Locale resolveAppLocale(String? stored, List<Locale> preferred) {
  final language = stored?.toLowerCase().split(RegExp(r'[-_]')).first;
  final normalized = switch (language) {
    'br' => 'pt',
    'us' || 'gb' => 'en',
    'fil' => 'tl',
    _ => language,
  };
  final supported = S.delegate.supportedLocales;
  if (normalized != null && supported.contains(Locale(normalized))) {
    return Locale(normalized);
  }
  return basicLocaleListResolution(
    preferred.map((locale) {
      return locale.languageCode == 'fil' ? const Locale('tl') : locale;
    }).toList(),
    supported,
  );
}

Future<void> loadAppLocale() async {
  final prefs = await SharedPreferences.getInstance();
  appLocale.value = resolveAppLocale(
    prefs.getString('language'),
    WidgetsBinding.instance.platformDispatcher.locales,
  );
  if (prefs.containsKey('language')) {
    await prefs.setString('language', appLocale.value.languageCode);
  }
}

Future<void> selectAppLocale(String languageCode) async {
  final prefs = await SharedPreferences.getInstance();
  await prefs.setString('language', languageCode);
  appLocale.value = Locale(languageCode);
}
