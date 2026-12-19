import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:jeu_de_cartes/app.dart';
import 'package:jeu_de_cartes/data/donnees_providers.dart';
import 'package:jeu_de_cartes/data/en_ligne/compte_service.dart';
import 'package:jeu_de_cartes/data/en_ligne/compte_supabase.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  LicenseRegistry.addLicense(_licencesPolices);
  await initializeDateFormatting('fr');
  final preferences = await SharedPreferences.getInstance();
  runApp(
    ProviderScope(
      overrides: [
        preferencesProvider.overrideWithValue(preferences),
        compteServiceProvider.overrideWithValue(await _compteEnLigne()),
      ],
      child: const App(),
    ),
  );
}

/// Relie l'appli au serveur. S'il est injoignable, le jeu reste jouable :
/// seul le compte en ligne est indisponible.
Future<CompteService> _compteEnLigne() async {
  try {
    final supabase = await Supabase.initialize(
      url: urlSupabase,
      publishableKey: clePubliqueSupabase,
    );
    return CompteSupabase(supabase.client);
  } on Exception {
    return const CompteHorsLigne();
  }
}

/// Licences des polices, affichées avec celles des bibliothèques.
Stream<LicenseEntry> _licencesPolices() async* {
  for (final (police, fichier) in [
    ('Bricolage Grotesque', 'assets/fonts/OFL-bricolagegrotesque.txt'),
    ('Inter', 'assets/fonts/OFL-inter.txt'),
  ]) {
    yield LicenseEntryWithLineBreaks([
      police,
    ], await rootBundle.loadString(fichier));
  }
}
