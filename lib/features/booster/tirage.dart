import 'dart:math';

import 'package:jeu_de_cartes/data/modeles/carte.dart';

/// Nombre de cartes dans un booster.
const int cartesParBooster = 3;

/// Poids de tirage par rareté : environ 60 % de communes, 30 % de rares,
/// 10 % d'Actu, comme la répartition prévue dans le cahier des charges.
int poidsRarete(Rarete rarete) => switch (rarete) {
  Rarete.commune => 6,
  Rarete.rare => 3,
  Rarete.actu => 1,
};

/// Tire [taille] cartes différentes dans la [pioche], pondérées par rareté.
///
/// Si la pioche contient moins de [taille] cartes, toutes sont tirées.
List<Carte> tirerBooster(
  List<Carte> pioche,
  Random alea, {
  int taille = cartesParBooster,
}) {
  final restantes = [...pioche];
  final tirees = <Carte>[];
  while (tirees.length < taille && restantes.isNotEmpty) {
    final total = restantes.fold<int>(
      0,
      (somme, c) => somme + poidsRarete(c.rarete),
    );
    var cible = alea.nextInt(total);
    for (var i = 0; i < restantes.length; i++) {
      cible -= poidsRarete(restantes[i].rarete);
      if (cible < 0) {
        tirees.add(restantes.removeAt(i));
        break;
      }
    }
  }
  return List.unmodifiable(tirees);
}

/// Réponse donnée par le joueur.
sealed class ReponseJoueur {
  const ReponseJoueur();
}

final class ReponseVraiFaux extends ReponseJoueur {
  const ReponseVraiFaux(this.valeur);

  final bool valeur;
}

final class ReponseChoix extends ReponseJoueur {
  const ReponseChoix(this.index);

  final int index;
}

/// Vrai si [reponse] est la bonne réponse à [question].
bool estCorrecte(QuestionCarte question, ReponseJoueur reponse) =>
    switch ((question, reponse)) {
      (QuestionVraiFaux(:final reponse), ReponseVraiFaux(:final valeur)) =>
        reponse == valeur,
      (QuestionChoix(:final reponse), ReponseChoix(:final index)) =>
        reponse == index,
      _ => false,
    };
