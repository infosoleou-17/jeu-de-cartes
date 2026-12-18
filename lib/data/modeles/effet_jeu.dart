import 'package:flutter/foundation.dart';

/// Effet d'une attaque, tel que le moteur de combat l'applique.
///
/// Le texte affiché au joueur reste dans `cartes.json` (champ `effet`) ; ce
/// champ-ci (`jeu`) dit au moteur ce qu'il doit faire. Les deux sont relus
/// ensemble par le comité.
@immutable
sealed class EffetJeu {
  const EffetJeu();

  factory EffetJeu.depuisJson(Map<String, dynamic> json) {
    final valeur = json['valeur'] as int? ?? 0;
    final type = json['type'] as String?;
    return switch (json['action']) {
      'soin' => EffetSoin(
        valeur: valeur,
        cible: CibleSoin.depuisJson(json['cible'] as String),
        type: type,
        famille: json['famille'] as String?,
        siType: json['si_type'] as String?,
        siFamille: json['si_famille'] as String?,
      ),
      'bouclier' => EffetBouclier(type: type),
      'etourdir' => const EffetEtourdir(),
      'budget' => EffetBudget(
        soi: json['soi'] as int? ?? 0,
        adversaire: json['adversaire'] as int? ?? 0,
      ),
      'bonus' => EffetBonus(
        valeur: valeur,
        siType: json['si_type'] as String?,
        siFamille: json['si_famille'] as String?,
      ),
      'cumul' => EffetCumul(valeur: valeur),
      'double' => EffetDouble(type: type!),
      'hasard' => EffetHasard(valeur: valeur),
      'renvoi' => EffetRenvoi(type: type),
      'zone' => EffetZone(valeur: valeur, type: type!),
      'annule_actu' => const EffetAnnuleActu(),
      'rappel' => EffetRappel(valeur: valeur),
      'infaillible' => const EffetInfaillible(),
      final autre => throw FormatException('Effet de jeu inconnu : $autre'),
    };
  }
}

/// Qui reçoit les PV d'un [EffetSoin].
enum CibleSoin {
  /// La carte alliée la plus abîmée (l'attaquante comprise).
  une,

  /// Toutes les cartes alliées en jeu.
  toutes,

  /// L'attaquante seulement.
  soi;

  static CibleSoin depuisJson(String valeur) => switch (valeur) {
    'une' => une,
    'toutes' => toutes,
    'soi' => soi,
    _ => throw FormatException('Cible de soin inconnue : $valeur'),
  };
}

/// Rend des PV à des cartes alliées, sans dépasser leur maximum.
final class EffetSoin extends EffetJeu {
  const EffetSoin({
    required this.valeur,
    required this.cible,
    this.type,
    this.famille,
    this.siType,
    this.siFamille,
  });

  final int valeur;
  final CibleSoin cible;

  /// Ne soigne que les cartes de ce type de combat.
  final String? type;

  /// Ne soigne que les cartes de cette famille.
  final String? famille;

  /// Ne s'applique que si une autre carte alliée de ce type est en jeu.
  final String? siType;

  /// Ne s'applique que si une autre carte alliée de cette famille est en jeu.
  final String? siFamille;
}

/// Protège son camp : la prochaine attaque adverse (de [type], si précisé)
/// est bloquée.
final class EffetBouclier extends EffetJeu {
  const EffetBouclier({this.type});

  final String? type;
}

/// La prochaine attaque adverse a une chance sur deux de rater.
final class EffetEtourdir extends EffetJeu {
  const EffetEtourdir();
}

/// Ajoute ou retire des euros au budget du tour suivant.
final class EffetBudget extends EffetJeu {
  const EffetBudget({this.soi = 0, this.adversaire = 0});

  final int soi;
  final int adversaire;
}

/// Dégâts en plus si une autre carte alliée de ce type ou de cette famille
/// est en jeu.
final class EffetBonus extends EffetJeu {
  const EffetBonus({required this.valeur, this.siType, this.siFamille});

  final int valeur;
  final String? siType;
  final String? siFamille;
}

/// Dégâts en plus pour chaque tour déjà passé en jeu.
final class EffetCumul extends EffetJeu {
  const EffetCumul({required this.valeur});

  final int valeur;
}

/// Dégâts doublés contre une carte de ce type.
final class EffetDouble extends EffetJeu {
  const EffetDouble({required this.type});

  final String type;
}

/// Au hasard : [valeur] dégâts en plus, ou rien.
final class EffetHasard extends EffetJeu {
  const EffetHasard({required this.valeur});

  final int valeur;
}

/// La cible repart dans la pioche au lieu de subir des dégâts (seulement si
/// elle est de [type], quand il est précisé).
final class EffetRenvoi extends EffetJeu {
  const EffetRenvoi({this.type});

  final String? type;
}

/// Toutes les cartes adverses de [type] perdent [valeur] PV.
final class EffetZone extends EffetJeu {
  const EffetZone({required this.valeur, required this.type});

  final int valeur;
  final String type;
}

/// Supprime la règle Actu en cours.
final class EffetAnnuleActu extends EffetJeu {
  const EffetAnnuleActu();
}

/// La dernière carte alliée mise KO revient en jeu avec [valeur] PV.
final class EffetRappel extends EffetJeu {
  const EffetRappel({required this.valeur});

  final int valeur;
}

/// L'attaque ne peut pas rater.
final class EffetInfaillible extends EffetJeu {
  const EffetInfaillible();
}

/// Règle qu'une carte Actu impose à toute la partie, une fois posée.
@immutable
final class RegleActu {
  const RegleActu({required this.type, this.pv = 0, this.cout = 0});

  factory RegleActu.depuisJson(Map<String, dynamic> json) => RegleActu(
    type: json['type'] as String,
    pv: json['pv'] as int? ?? 0,
    cout: json['cout'] as int? ?? 0,
  );

  /// Type de combat concerné.
  final String type;

  /// PV gagnés (positif) ou perdus (négatif) par les cartes de [type].
  final int pv;

  /// Euros en plus pour poser une carte de [type].
  final int cout;
}
