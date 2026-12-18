import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:jeu_de_cartes/data/donnees_providers.dart';
import 'package:jeu_de_cartes/data/modeles/carte.dart';
import 'package:jeu_de_cartes/features/booster/booster_notifier.dart';
import 'package:jeu_de_cartes/features/repas/sujet_a_table.dart';

/// Durées proposées pour le minuteur ; `null` = sans minuteur.
const List<Duration?> dureesMinuteur = [
  Duration(seconds: 30),
  Duration(minutes: 1),
  Duration(minutes: 2),
  Duration(minutes: 3),
  null,
];

/// Minuteur choisi par défaut.
const Duration dureeParDefaut = Duration(minutes: 1);

const String _cleDuree = 'repas.duree_secondes';

@immutable
final class EtatRepas {
  const EtatRepas({
    required this.duree,
    this.familleId,
    this.carte,
    this.revele = false,
    this.dejaVues = const {},
    this.tour = 0,
  });

  /// Famille choisie ; `null` tant qu'on est sur l'écran de réglage.
  final String? familleId;

  /// Durée du minuteur ; `null` = pas de minuteur.
  final Duration? duree;

  /// Carte tirée pour le sujet en cours.
  final Carte? carte;

  /// Le fait a été révélé.
  final bool revele;

  /// Cartes déjà tirées pendant cette partie.
  final Set<String> dejaVues;

  /// Numéro du sujet, pour relancer le minuteur à chaque nouveau sujet.
  final int tour;

  SujetATable? get sujet => carte == null ? null : sujetPour(carte!);
}

/// Mode Repas de famille : réglage, puis sujets tirés un par un.
final NotifierProvider<RepasNotifier, EtatRepas> repasProvider =
    NotifierProvider.autoDispose<RepasNotifier, EtatRepas>(RepasNotifier.new);

class RepasNotifier extends Notifier<EtatRepas> {
  @override
  EtatRepas build() {
    final secondes = ref.read(preferencesProvider).getInt(_cleDuree);
    return EtatRepas(
      duree: switch (secondes) {
        null => dureeParDefaut,
        0 => null,
        final s => Duration(seconds: s),
      },
    );
  }

  void choisirDuree(Duration? duree) {
    ref
        .read(preferencesProvider)
        .setInt(_cleDuree, duree?.inSeconds ?? 0)
        .ignore();
    state = EtatRepas(
      duree: duree,
      familleId: state.familleId,
      carte: state.carte,
      revele: state.revele,
      dejaVues: state.dejaVues,
      tour: state.tour,
    );
  }

  /// Lance la partie sur la famille [familleId] et tire le premier sujet.
  void commencer(String familleId) {
    state = EtatRepas(duree: state.duree, familleId: familleId);
    _tirer();
  }

  /// Sujet suivant, après la révélation.
  void suivant() => _tirer();

  /// « Joker : on change de sujet », avant la révélation.
  void joker() => _tirer();

  void reveler() {
    if (state.carte == null || state.revele) return;
    state = EtatRepas(
      duree: state.duree,
      familleId: state.familleId,
      carte: state.carte,
      revele: true,
      dejaVues: state.dejaVues,
      tour: state.tour,
    );
  }

  /// Retour à l'écran de réglage pour choisir une autre famille.
  void changerFamille() => state = EtatRepas(duree: state.duree);

  void _tirer() {
    final familleId = state.familleId;
    final catalogue = ref.read(catalogueProvider).value;
    if (familleId == null || catalogue == null) return;
    final cartes = catalogue.cartesDe(familleId);
    final vues = state.dejaVues.length >= cartes.length
        ? <String>{}
        : state.dejaVues;
    final carte = tirerSujet(
      cartes,
      vues,
      ref.read(aleaProvider),
      derniere: state.carte?.id,
    );
    state = EtatRepas(
      duree: state.duree,
      familleId: familleId,
      carte: carte,
      dejaVues: {...vues, ?carte?.id},
      tour: state.tour + 1,
    );
  }
}
