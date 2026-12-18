import 'package:jeu_de_cartes/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

export 'package:jeu_de_cartes/l10n/app_localizations.dart';

/// Accès court aux textes de l'interface : `context.l10n.accueilTitre`.
extension L10nContexte on BuildContext {
  AppLocalizations get l10n => AppLocalizations.of(this);
}
