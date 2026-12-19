import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:jeu_de_cartes/data/en_ligne/cartes_distantes.dart';
import 'package:jeu_de_cartes/data/modeles/carte.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Chemin du fichier de cartes embarqué dans l'appli.
const String cheminCartes = 'assets/data/cartes.json';

/// Le catalogue des cartes : `cartes.json`, plus les cartes corrigées
/// publiées depuis (dernière copie gardée sur le téléphone).
final catalogueProvider = FutureProvider<Catalogue>((ref) async {
  final texte = await rootBundle.loadString(cheminCartes);
  return Catalogue.depuisJson(jsonDecode(texte) as Map<String, dynamic>)
      .avecCorrections(cartesDistantesEnCache(ref));
});

/// Le stockage local du téléphone, fourni au démarrage par `main()`.
final preferencesProvider = Provider<SharedPreferences>(
  (ref) => throw UnimplementedError('preferencesProvider non fourni'),
);

/// L'heure actuelle, remplaçable dans les tests.
final horlogeProvider = Provider<DateTime Function()>((ref) => DateTime.now);
