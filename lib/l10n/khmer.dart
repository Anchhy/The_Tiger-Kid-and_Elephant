import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

const khmerLocale = Locale('km');
const gameTitleKm = 'ខ្លា កុមារ និងដំរី';

// The pinned material_ui package does not provide localization delegates.
// ignore: deprecated_member_use
const khmerLocalizationDelegates = GlobalMaterialLocalizations.delegates;

bool usesKhmer(BuildContext context) =>
    Localizations.maybeLocaleOf(context)?.languageCode ==
    khmerLocale.languageCode;

String khmerNumber(int number) => number.toString().replaceAllMapped(
  RegExp(r'[0-9]'),
  (digit) => '០១២៣៤៥៦៧៨៩'[int.parse(digit[0]!)],
);

String levelTitleKm(int level) => 'កម្រិតទី${khmerNumber(level)}';
