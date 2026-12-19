import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:jeu_de_cartes/features/combat/moteur/etat_combat.dart';
import 'package:jeu_de_cartes/features/combat/moteur/moteur_combat.dart';

/// Une action de jeu, jouée par le camp dont c'est le tour. Elle s'écrit en
/// JSON pour être envoyée à un ami et rejouée sur son téléphone.
@immutable
sealed class ActionCombat {
  const ActionCombat();

  /// Lit une action reçue ; lève une [FormatException] si elle est invalide.
  factory ActionCombat.depuisJson(Map<String, dynamic> json) => switch (json) {
    {'p': final int index} => PoserAction(index),
    {'a': final int attaquant, 'x': final int attaque, 'c': final int cible} =>
      AttaqueAction(
        uidAttaquant: attaquant,
        indexAttaque: attaque,
        uidCible: cible,
        critique: json['k'] == true,
      ),
    {'f': _} => const FinTourAction(),
    _ => throw FormatException('Action inconnue : $json'),
  };

  Map<String, Object> versJson();
}

final class PoserAction extends ActionCombat {
  const PoserAction(this.indexMain);

  final int indexMain;

  @override
  Map<String, Object> versJson() => {'p': indexMain};
}

final class AttaqueAction extends ActionCombat {
  const AttaqueAction({
    required this.uidAttaquant,
    required this.indexAttaque,
    required this.uidCible,
    this.critique = false,
  });

  final int uidAttaquant;
  final int indexAttaque;
  final int uidCible;

  /// Bonne réponse à la question rapide.
  final bool critique;

  @override
  Map<String, Object> versJson() => {
    'a': uidAttaquant,
    'x': indexAttaque,
    'c': uidCible,
    if (critique) 'k': true,
  };
}

final class FinTourAction extends ActionCombat {
  const FinTourAction();

  @override
  Map<String, Object> versJson() => {'f': 1};
}

/// Applique [action] pour le camp dont c'est le tour. Lève une [StateError]
/// si l'action est interdite.
EtatCombat appliquerAction(
  MoteurCombat moteur,
  EtatCombat etat,
  ActionCombat action,
  Random alea,
) => switch (action) {
  PoserAction(:final indexMain) => moteur.poser(etat, etat.aQui, indexMain),
  AttaqueAction(
    :final uidAttaquant,
    :final indexAttaque,
    :final uidCible,
    :final critique,
  ) =>
    moteur.attaquer(
      etat,
      etat.aQui,
      uidAttaquant: uidAttaquant,
      indexAttaque: indexAttaque,
      uidCible: uidCible,
      alea: alea,
      critique: critique,
    ),
  FinTourAction() => moteur.finirTour(etat),
};
