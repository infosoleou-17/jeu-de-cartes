import 'package:flutter/foundation.dart';
import 'package:jeu_de_cartes/data/modeles/effet_jeu.dart';
import 'package:jeu_de_cartes/features/combat/moteur/etat_combat.dart';
import 'package:jeu_de_cartes/features/combat/moteur/moteur_combat.dart';

/// Une décision de l'ordinateur, jouée une à une pour qu'on la voie.
@immutable
sealed class ActionIa {
  const ActionIa();
}

final class PoserIa extends ActionIa {
  const PoserIa(this.indexMain);

  final int indexMain;
}

final class AttaquerIa extends ActionIa {
  const AttaquerIa({
    required this.uidAttaquant,
    required this.indexAttaque,
    required this.uidCible,
  });

  final int uidAttaquant;
  final int indexAttaque;
  final int uidCible;
}

final class FinirIa extends ActionIa {
  const FinirIa();
}

/// Stratégie simple et lisible : garder au moins deux cartes en jeu, attaquer
/// en priorité ce qu'on peut mettre KO, puis dépenser le reste du budget.
ActionIa choisirActionIa(MoteurCombat moteur, EtatCombat etat) {
  final camp = etat.aQui;
  final cote = etat.cote(camp);

  int? meilleurePose() {
    int? choix;
    var meilleur = -1;
    for (var i = 0; i < cote.main.length; i++) {
      if (!moteur.peutPoser(etat, camp, i)) continue;
      final stats = cote.main[i].stats;
      final valeur = stats.pv + 10 * stats.cout;
      if (valeur > meilleur) {
        meilleur = valeur;
        choix = i;
      }
    }
    return choix;
  }

  final pose = meilleurePose();
  if (cote.terrain.length < 2 && pose != null) return PoserIa(pose);

  AttaquerIa? choix;
  var meilleurScore = -1;
  for (final attaquant in cote.terrain) {
    final attaques = attaquant.carte.stats.attaques;
    for (var i = 0; i < attaques.length; i++) {
      if (!moteur.peutAttaquer(etat, camp, attaquant.uid, i)) continue;
      for (final cible in etat.cote(camp.adverse).terrain) {
        final attaque = attaques[i];
        final degats = attaque.jeu is EffetRenvoi
            ? cible.pv
            : moteur.degatsPrevus(etat, camp, attaquant, attaque, cible);
        // Mettre KO vaut beaucoup ; sinon, les plus gros dégâts par euro.
        final score =
            (degats >= cible.pv ? 1000 : 0) +
            degats * 10 ~/ (attaque.cout + 1) +
            (attaque.jeu == null ? 0 : 5);
        if (score > meilleurScore) {
          meilleurScore = score;
          choix = AttaquerIa(
            uidAttaquant: attaquant.uid,
            indexAttaque: i,
            uidCible: cible.uid,
          );
        }
      }
    }
  }
  if (choix != null) return choix;
  if (pose != null) return PoserIa(pose);
  return const FinirIa();
}
