import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:jeu_de_cartes/data/donnees_providers.dart';
import 'package:jeu_de_cartes/data/modeles/carte.dart';
import 'package:jeu_de_cartes/data/modeles/collection.dart';

const String _cleStockage = 'collection.v1';

/// La collection du joueur. Seul point d'écriture de la progression.
final collectionProvider = NotifierProvider<CollectionNotifier, Collection>(
  CollectionNotifier.new,
);

/// Boosters encore disponibles aujourd'hui.
final boostersRestantsProvider = Provider<int>((ref) {
  final jour = cleDuJour(ref.watch(horlogeProvider)());
  return ref.watch(collectionProvider).boostersRestants(jour);
});

class CollectionNotifier extends Notifier<Collection> {
  @override
  Collection build() {
    final brut = ref.read(preferencesProvider).getString(_cleStockage);
    if (brut == null) return const Collection();
    // Sauvegarde abîmée (JSON invalide ou mauvais format) : on repart d'une
    // collection vide plutôt que de bloquer l'appli.
    try {
      return Collection.depuisJson(jsonDecode(brut) as Map<String, dynamic>);
    } on FormatException {
      return const Collection();
      // Les conversions de type du JSON lèvent TypeError si le format change.
      // ignore: avoid_catching_errors
    } on TypeError {
      return const Collection();
    }
  }

  String get _jour => cleDuJour(ref.read(horlogeProvider)());

  /// Utilise un booster du jour. Renvoie `false` s'il n'en reste plus.
  bool consommerBooster() {
    final jour = _jour;
    if (state.boostersRestants(jour) <= 0) return false;
    final dejaOuverts = state.jourBoosters == jour ? state.boostersOuverts : 0;
    _ecrire(
      state.copyWith(jourBoosters: jour, boostersOuverts: dejaOuverts + 1),
    );
    return true;
  }

  /// Ajoute un exemplaire de [carte] à l'album.
  void ajouter(Carte carte) {
    final exemplaires = {...state.exemplaires};
    exemplaires[carte.id] = (exemplaires[carte.id] ?? 0) + 1;
    final actuVues = {...state.actuVues};
    if (carte.rarete == Rarete.actu) {
      actuVues[carte.id] = cleDeDate(carte.maj);
    }
    _ecrire(state.copyWith(exemplaires: exemplaires, actuVues: actuVues));
  }

  /// Note que le joueur a vu la dernière version de la carte Actu [carte].
  void marquerActuVue(Carte carte) {
    _ecrire(
      state.copyWith(
        actuVues: {...state.actuVues, carte.id: cleDeDate(carte.maj)},
      ),
    );
  }

  /// Ajoute les cartes d'une collection venue du serveur (voir
  /// [Collection.fusionnee]). Ne retire jamais rien.
  void fusionnerAvec(Collection autre) {
    final fusion = state.fusionnee(autre);
    if (fusion != state) _ecrire(fusion);
  }

  /// Prototype uniquement : rend les boosters du jour.
  void rechargerBoosters() {
    _ecrire(state.copyWith(jourBoosters: _jour, boostersOuverts: 0));
  }

  void _ecrire(Collection nouvelle) {
    state = nouvelle;
    // L'écriture locale est rapide ; son échec éventuel n'empêche pas de jouer.
    ref
        .read(preferencesProvider)
        .setString(_cleStockage, jsonEncode(nouvelle.versJson()))
        .ignore();
  }
}

/// Cartes Actu possédées dont le contenu a changé depuis la dernière visite.
List<Carte> actusModifiees(Catalogue catalogue, Collection collection) => [
  for (final carte in catalogue.cartes)
    if (carte.rarete == Rarete.actu &&
        collection.possede(carte.id) &&
        collection.actuVues[carte.id] != cleDeDate(carte.maj))
      carte,
];
