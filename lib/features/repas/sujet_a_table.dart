import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:jeu_de_cartes/data/modeles/carte.dart';

/// Forme du sujet posé à table, qui fixe son étiquette à l'écran.
enum FormeSujet {
  /// Question ouverte, sans bonne réponse : chacun donne son avis.
  debat,

  /// Deux clichés opposés à discuter.
  cliches,

  /// Question piège.
  piege,

  /// Affirmation à juger vraie ou fausse.
  vraiFaux,

  /// Question à choix multiple.
  choix,
}

/// Ce que le mode Repas de famille affiche pour une carte.
///
/// Tout le texte vient de la carte (`cartes.json`) : rien n'est inventé.
@immutable
final class SujetATable {
  const SujetATable({
    required this.forme,
    required this.invite,
    required this.fait,
    this.choix = const [],
    this.bonneReponse,
    this.complement,
  });

  final FormeSujet forme;

  /// Le sujet lu à voix haute.
  final String invite;

  /// Propositions, pour [FormeSujet.choix].
  final List<String> choix;

  /// Réponse attendue : `bool` pour vrai/faux, `int` (index) pour un choix.
  final Object? bonneReponse;

  /// Le fait révélé après la discussion (« en gros » de la carte).
  final String fait;

  /// Explication détaillée, quand elle apporte quelque chose de plus.
  final String? complement;
}

/// Choisit le meilleur sujet de discussion déjà écrit pour [carte] :
/// le champ `a_table` s'il existe, puis un encadré À table, Cliché vs cliché
/// ou Question piège, et sinon la question de la carte.
SujetATable sujetPour(Carte carte) {
  final explication = carte.question.explication;
  if (carte.aTable case final texte?) {
    return SujetATable(
      forme: FormeSujet.debat,
      invite: texte,
      fait: carte.enGros,
      complement: explication,
    );
  }
  final forme = switch (carte.encadre.type) {
    'a_table' => FormeSujet.debat,
    'cliche_vs_cliche' => FormeSujet.cliches,
    'question_piege' => FormeSujet.piege,
    _ => null,
  };
  if (forme != null) {
    return SujetATable(
      forme: forme,
      invite: carte.encadre.texte,
      fait: carte.enGros,
      complement: explication,
    );
  }
  return switch (carte.question) {
    QuestionVraiFaux(:final texte, :final reponse) => SujetATable(
      forme: FormeSujet.vraiFaux,
      invite: texte,
      bonneReponse: reponse,
      fait: explication,
      complement: carte.enGros,
    ),
    QuestionChoix(:final texte, :final choix, :final reponse) => SujetATable(
      forme: FormeSujet.choix,
      invite: texte,
      choix: choix,
      bonneReponse: reponse,
      fait: explication,
      complement: carte.enGros,
    ),
  };
}

/// Tire une carte de [cartes] pas encore vue. Quand toutes ont été vues,
/// on recommence un tour, sans reprendre tout de suite la dernière carte.
Carte? tirerSujet(
  List<Carte> cartes,
  Set<String> dejaVues,
  Random alea, {
  String? derniere,
}) {
  if (cartes.isEmpty) return null;
  var candidates = [
    for (final c in cartes)
      if (!dejaVues.contains(c.id)) c,
  ];
  if (candidates.isEmpty) {
    candidates = [
      for (final c in cartes)
        if (c.id != derniere) c,
    ];
    if (candidates.isEmpty) candidates = cartes;
  }
  return candidates[alea.nextInt(candidates.length)];
}
