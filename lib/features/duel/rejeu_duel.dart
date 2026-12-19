import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:jeu_de_cartes/data/en_ligne/duel_service.dart';
import 'package:jeu_de_cartes/data/modeles/carte.dart';
import 'package:jeu_de_cartes/features/combat/moteur/action_combat.dart';
import 'package:jeu_de_cartes/features/combat/moteur/etat_combat.dart';
import 'package:jeu_de_cartes/features/combat/moteur/moteur_combat.dart';

/// Le hasard de l'action n° [numero] d'un duel (0 : le mélange des decks).
///
/// Chaque action a son propre tirage : les deux téléphones obtiennent les
/// mêmes résultats sans rien s'envoyer d'autre que les actions.
Random aleaDuel(int graine, int numero) =>
    Random((graine + numero * 104729) & 0x3fffffff);

/// Un duel rejoué, vu depuis le téléphone du joueur : il est toujours
/// [Camp.joueur], son ami est [Camp.ordi].
@immutable
final class DuelRejoue {
  const DuelRejoue({
    required this.etat,
    required this.journal,
    required this.actionsValides,
  });

  final EtatCombat etat;

  /// Événements des dernières actions, le plus récent en premier.
  final List<Evenement> journal;

  /// Actions rejouées sans erreur. Moins que le total : les deux téléphones
  /// n'ont pas les mêmes cartes (versions différentes de l'appli).
  final int actionsValides;
}

/// Camp d'un rôle, vu par [moi].
Camp campDe(RoleDuel role, RoleDuel moi) =>
    role == moi ? Camp.joueur : Camp.ordi;

/// Rôle d'un camp, vu par [moi].
RoleDuel roleDe(Camp camp, RoleDuel moi) =>
    camp == Camp.joueur ? moi : moi.autre;

List<Carte> _cartes(Catalogue catalogue, List<String> ids) => [
  for (final id in ids) ?catalogue.carte(id),
];

/// Reconstruit la partie à partir des actions enregistrées.
DuelRejoue rejouerDuel(
  MoteurCombat moteur,
  Catalogue catalogue,
  DonneesDuel duel, {
  List<ActionCombat> enPlus = const [],
}) {
  final deckA = _cartes(catalogue, duel.deckA);
  final deckB = _cartes(catalogue, duel.deckB ?? const []);
  final moiA = duel.moi == RoleDuel.a;
  var etat = moteur.demarrer(
    deckJoueur: moiA ? deckA : deckB,
    deckOrdi: moiA ? deckB : deckA,
    alea: aleaDuel(duel.graine, 0),
    commence: campDe(RoleDuel.a, duel.moi),
  );
  final journal = <Evenement>[...etat.evenements];
  var valides = 0;
  final actions = [
    for (final json in duel.actions) () => ActionCombat.depuisJson(json),
    for (final action in enPlus) () => action,
  ];
  for (final (i, lire) in actions.indexed) {
    if (etat.termine) break;
    try {
      etat = appliquerAction(
        moteur,
        etat,
        lire(),
        aleaDuel(duel.graine, i + 1),
      );
    } on Object {
      break;
    }
    valides++;
    journal.addAll(etat.evenements);
  }
  // Abandon : le serveur désigne le gagnant.
  if (duel.gagnant case final gagnant? when !etat.termine) {
    etat = etat.copier(gagnant: campDe(gagnant, duel.moi));
  }
  return DuelRejoue(
    etat: etat,
    journal: List.unmodifiable(journal.reversed.take(8)),
    actionsValides: valides,
  );
}
