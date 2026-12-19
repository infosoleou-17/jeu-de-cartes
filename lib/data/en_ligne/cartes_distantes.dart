import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:jeu_de_cartes/data/donnees_providers.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Source des cartes corrigées publiées après la sortie de l'appli
/// (cartes Actu quand la loi change, corrections du comité de relecture).
abstract interface class SourceCartesDistantes {
  /// Les cartes publiées, au format de `cartes.json`.
  Future<List<Map<String, dynamic>>> cartes();
}

/// Aucune source : rien n'est jamais corrigé à distance.
final class AucuneCarteDistante implements SourceCartesDistantes {
  const AucuneCarteDistante();

  @override
  Future<List<Map<String, dynamic>>> cartes() async => const [];
}

/// Cartes lues dans la table `cartes_distantes` du serveur Supabase.
final class CartesDistantesSupabase implements SourceCartesDistantes {
  const CartesDistantesSupabase(this._client);

  final SupabaseClient _client;

  @override
  Future<List<Map<String, dynamic>>> cartes() async {
    final lignes = await _client.from('cartes_distantes').select('carte');
    return [for (final ligne in lignes) ligne['carte'] as Map<String, dynamic>];
  }
}

/// La source utilisée par l'appli, fournie par `main()`.
final sourceCartesDistantesProvider = Provider<SourceCartesDistantes>(
  (ref) => const AucuneCarteDistante(),
);

/// Clé de la copie locale des cartes publiées, pour jouer hors connexion.
const String cleCartesDistantes = 'cartes_distantes.v1';

/// Les cartes publiées gardées sur le téléphone.
List<Map<String, dynamic>> cartesDistantesEnCache(Ref ref) {
  final brut = ref.read(preferencesProvider).getString(cleCartesDistantes);
  if (brut == null) return const [];
  try {
    return [
      for (final c in jsonDecode(brut) as List<dynamic>)
        c as Map<String, dynamic>,
    ];
  } on Object {
    return const [];
  }
}

/// Récupère les cartes publiées, les garde sur le téléphone et recharge le
/// catalogue si elles ont changé. Sans réseau, la dernière copie sert.
final majCartesDistantesProvider = FutureProvider<void>((ref) async {
  final List<Map<String, dynamic>> recues;
  try {
    recues = await ref.read(sourceCartesDistantesProvider).cartes();
  } on Object {
    return;
  }
  final preferences = ref.read(preferencesProvider);
  final texte = jsonEncode(recues);
  final avant = preferences.getString(cleCartesDistantes);
  if (texte == avant || (recues.isEmpty && avant == null)) return;
  await preferences.setString(cleCartesDistantes, texte);
  ref.invalidate(catalogueProvider);
});
