import 'package:flutter/widgets.dart';

import '../ui/format.dart';
import 'generated/app_localizations.dart';

export 'generated/app_localizations.dart';

extension L10nContext on BuildContext {
  AppLocalizations get l10n => AppLocalizations.of(this);

  Formatter get format =>
      Formatter(Localizations.localeOf(this).toLanguageTag());
}
