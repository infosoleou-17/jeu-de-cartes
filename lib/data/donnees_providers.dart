import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:jeu_de_cartes/data/modeles/carte.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Chemin du fichier de cartes embarqué dans l'appli.
const String cheminCartes = 'assets/data/cartes.json';

/// Le catalogue des cartes, lu une fois depuis `cartes.json`.
final catalogueProvider = FutureProvider<Catalogue>((ref) async {
  final texte = await rootBundle.loadString(cheminCartes);
  return Catalogue.depuisJson(jsonDecode(texte) as Map<String, dynamic>);
});

/// Le stockage local du téléphone, fourni au démarrage par `main()`.
final preferencesProvider = Provider<SharedPreferences>(
  (ref) => throw UnimplementedError('preferencesProvider non fourni'),
);

/// L'heure actuelle, remplaçable dans les tests.
final horlogeProvider = Provider<DateTime Function()>((ref) => DateTime.now);
