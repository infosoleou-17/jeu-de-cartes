import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:jeu_de_cartes/data/donnees_providers.dart';
import 'package:jeu_de_cartes/data/modeles/carte.dart';
import 'package:jeu_de_cartes/features/booster/tirage.dart';
import 'package:jeu_de_cartes/features/collection/collection_notifier.dart';

/// Hasard du tirage, remplaçable dans les tests.
final aleaProvider = Provider<Random>((ref) => Random());

/// Étapes de l'ouverture d'un booster.
enum PhaseBooster {
  /// Plus de booster aujourd'hui.
  aucun,

  /// Le paquet fermé attend d'être touché.
  paquet,

  /// L'animation d'ouverture joue.
  ouverture,

  /// Une carte est retournée et sa question est posée.
  question,

  /// Le joueur a répondu : bonne ou mauvaise réponse, explication.
  resultat,

  /// Bilan des cartes gagnées.
  bilan,
}

@immutable
final class EtatBooster {
  const EtatBooster({
    required this.phase,
    this.cartes = const [],
    this.index = 0,
    this.resultats = const [],
    this.derniereReponse,
  });

  final PhaseBooster phase;

  /// Les cartes tirées.
  final List<Carte> cartes;

  /// Carte en cours, de 0 à 2.
  final int index;

  /// Pour chaque carte déjà jouée : gagnée (`true`) ou repartie (`false`).
  final List<bool> resultats;

  /// Réponse donnée à la carte en cours, pendant [PhaseBooster.resultat].
  final ReponseJoueur? derniereReponse;

  Carte get carteEnCours => cartes[index];

  bool get derniereCarte => index >= cartes.length - 1;

  int get gagnees => resultats.where((r) => r).length;

  EtatBooster copyWith({
    PhaseBooster? phase,
    List<Carte>? cartes,
    int? index,
    List<bool>? resultats,
    ReponseJoueur? derniereReponse,
  }) => EtatBooster(
    phase: phase ?? this.phase,
    cartes: cartes ?? this.cartes,
    index: index ?? this.index,
    resultats: resultats ?? this.resultats,
    derniereReponse: derniereReponse,
  );
}

/// Déroulement d'un booster, de l'ouverture au bilan.
final NotifierProvider<BoosterNotifier, EtatBooster> boosterProvider =
    NotifierProvider.autoDispose<BoosterNotifier, EtatBooster>(
      BoosterNotifier.new,
    );

class BoosterNotifier extends Notifier<EtatBooster> {
  @override
  EtatBooster build() => EtatBooster(
    phase: ref.read(boostersRestantsProvider) > 0
        ? PhaseBooster.paquet
        : PhaseBooster.aucun,
  );

  /// Le joueur touche le paquet : on utilise un booster et on tire les cartes.
  void ouvrir() {
    if (state.phase != PhaseBooster.paquet) return;
    final catalogue = ref.read(catalogueProvider).value;
    if (catalogue == null) return;
    if (!ref.read(collectionProvider.notifier).consommerBooster()) {
      state = const EtatBooster(phase: PhaseBooster.aucun);
      return;
    }
    state = EtatBooster(
      phase: PhaseBooster.ouverture,
      cartes: tirerBooster(catalogue.cartes, ref.read(aleaProvider)),
    );
  }

  /// L'animation d'ouverture est terminée : première question.
  void finOuverture() {
    if (state.phase != PhaseBooster.ouverture) return;
    state = state.copyWith(
      phase: state.cartes.isEmpty ? PhaseBooster.bilan : PhaseBooster.question,
    );
  }

  void repondre(ReponseJoueur reponse) {
    if (state.phase != PhaseBooster.question) return;
    final carte = state.carteEnCours;
    final bonne = estCorrecte(carte.question, reponse);
    if (bonne) ref.read(collectionProvider.notifier).ajouter(carte);
    state = state.copyWith(
      phase: PhaseBooster.resultat,
      resultats: [...state.resultats, bonne],
      derniereReponse: reponse,
    );
  }

  void suivante() {
    if (state.phase != PhaseBooster.resultat) return;
    state = state.derniereCarte
        ? state.copyWith(phase: PhaseBooster.bilan)
        : state.copyWith(phase: PhaseBooster.question, index: state.index + 1);
  }
}
