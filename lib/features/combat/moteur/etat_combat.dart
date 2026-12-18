import 'package:flutter/foundation.dart';
import 'package:jeu_de_cartes/data/modeles/carte.dart';
import 'package:jeu_de_cartes/data/modeles/effet_jeu.dart';

/// Les réglages du « Cliché Battle ».
abstract final class ReglesCombat {
  /// Nombre de cartes adverses à mettre KO pour gagner.
  static const int koPourGagner = 3;
  static const int tailleDeck = 20;
  static const int mainDeDepart = 5;
  static const int mainMax = 7;

  /// Cartes en jeu en même temps, par camp.
  static const int terrainMax = 3;

  /// Budget maximum par tour, en euros fictifs.
  static const int budgetMax = 6;

  /// Euros en plus au premier tour de celui qui joue en second, pour
  /// compenser l'avantage de commencer (mesuré sur 1 000 parties simulées).
  static const int bonusSecondJoueur = 2;

  /// PV minimum d'une carte posée, même après une règle Actu.
  static const int pvMinimum = 10;

  /// Budget d'un camp pour son n-ième tour (à partir de 1) : 2 €, 3 €…
  static int budgetDuTour(int numero) => (numero + 1).clamp(0, budgetMax);
}

/// Les deux camps.
enum Camp {
  joueur,
  ordi;

  Camp get adverse => this == joueur ? ordi : joueur;
}

/// Une carte posée sur le terrain, avec ses PV du moment.
@immutable
final class CarteEnJeu {
  const CarteEnJeu({
    required this.uid,
    required this.carte,
    required this.pv,
    required this.pvMax,
    required this.tourPose,
    this.aAttaque = false,
  });

  /// Identifiant unique dans la partie (deux exemplaires d'une carte sont
  /// deux cartes en jeu différentes).
  final int uid;
  final Carte carte;
  final int pv;
  final int pvMax;

  /// Tour global où la carte a été posée.
  final int tourPose;

  /// La carte a déjà attaqué ce tour-ci.
  final bool aAttaque;

  String get type => carte.stats.type;

  CarteEnJeu copier({int? pv, int? pvMax, bool? aAttaque}) => CarteEnJeu(
    uid: uid,
    carte: carte,
    pv: pv ?? this.pv,
    pvMax: pvMax ?? this.pvMax,
    tourPose: tourPose,
    aAttaque: aAttaque ?? this.aAttaque,
  );
}

/// Bouclier posé par un effet : bloque la prochaine attaque adverse.
@immutable
final class Bouclier {
  const Bouclier({this.type});

  /// Ne bloque que les attaques de ce type, s'il est précisé.
  final String? type;

  bool bloque(String typeAttaquant) => type == null || type == typeAttaquant;
}

/// Tout ce qui appartient à un camp.
@immutable
final class Cote {
  const Cote({
    required this.pioche,
    required this.main,
    this.terrain = const [],
    this.defausse = const [],
    this.kos = 0,
    this.budget = 0,
    this.ajustementBudget = 0,
    this.bouclier,
    this.etourdi = false,
    this.tours = 0,
  });

  final List<Carte> pioche;
  final List<Carte> main;
  final List<CarteEnJeu> terrain;

  /// Cartes de ce camp mises KO, la dernière en fin de liste.
  final List<Carte> defausse;

  /// Cartes adverses que ce camp a mises KO.
  final int kos;
  final int budget;

  /// Euros en plus (ou en moins) pour le prochain tour de ce camp.
  final int ajustementBudget;
  final Bouclier? bouclier;

  /// La prochaine attaque de ce camp a une chance sur deux de rater.
  final bool etourdi;

  /// Nombre de tours déjà commencés par ce camp.
  final int tours;

  bool get terrainPlein => terrain.length >= ReglesCombat.terrainMax;

  /// Plus rien à jouer : ni carte en jeu, ni en main, ni dans la pioche.
  bool get epuise => terrain.isEmpty && main.isEmpty && pioche.isEmpty;

  CarteEnJeu? enJeu(int uid) {
    for (final c in terrain) {
      if (c.uid == uid) return c;
    }
    return null;
  }

  Cote copier({
    List<Carte>? pioche,
    List<Carte>? main,
    List<CarteEnJeu>? terrain,
    List<Carte>? defausse,
    int? kos,
    int? budget,
    int? ajustementBudget,
    Bouclier? bouclier,
    bool sansBouclier = false,
    bool? etourdi,
    int? tours,
  }) => Cote(
    pioche: pioche ?? this.pioche,
    main: main ?? this.main,
    terrain: terrain ?? this.terrain,
    defausse: defausse ?? this.defausse,
    kos: kos ?? this.kos,
    budget: budget ?? this.budget,
    ajustementBudget: ajustementBudget ?? this.ajustementBudget,
    bouclier: sansBouclier ? null : bouclier ?? this.bouclier,
    etourdi: etourdi ?? this.etourdi,
    tours: tours ?? this.tours,
  );
}

/// Règle Actu active, avec la carte qui l'a imposée.
@immutable
final class ActuActive {
  const ActuActive({required this.carte, required this.regle});

  final Carte carte;
  final RegleActu regle;
}

/// Ce qui vient de se passer, pour l'affichage et le journal.
@immutable
sealed class Evenement {
  const Evenement(this.camp);

  /// Camp qui a provoqué l'événement.
  final Camp camp;
}

final class EvCartePosee extends Evenement {
  const EvCartePosee(super.camp, this.carte);

  final CarteEnJeu carte;
}

final class EvActuActivee extends Evenement {
  const EvActuActivee(super.camp, this.carte);

  final Carte carte;
}

final class EvActuAnnulee extends Evenement {
  const EvActuAnnulee(super.camp);
}

/// Résultat d'une attaque sur sa cible.
enum Issue { touche, rate, bloque, renvoye }

final class EvAttaque extends Evenement {
  const EvAttaque(
    super.camp, {
    required this.attaquant,
    required this.attaque,
    required this.cible,
    required this.issue,
    this.degats = 0,
    this.efficacite = 0,
    this.critique = false,
    this.combo = false,
  });

  final CarteEnJeu attaquant;
  final Attaque attaque;
  final CarteEnJeu cible;
  final Issue issue;
  final int degats;

  /// 1 : super efficace, -1 : peu efficace, 0 : normal.
  final int efficacite;
  final bool critique;
  final bool combo;
}

final class EvKo extends Evenement {
  /// [camp] : le camp qui a mis la carte KO.
  const EvKo(super.camp, this.carte);

  final Carte carte;
}

final class EvSoin extends Evenement {
  const EvSoin(super.camp, this.carte, this.valeur);

  final Carte carte;
  final int valeur;
}

final class EvDegatsZone extends Evenement {
  const EvDegatsZone(super.camp, this.carte, this.valeur);

  /// Carte adverse touchée.
  final Carte carte;
  final int valeur;
}

final class EvBouclier extends Evenement {
  const EvBouclier(super.camp);
}

final class EvEtourdi extends Evenement {
  const EvEtourdi(super.camp);
}

final class EvBudget extends Evenement {
  const EvBudget(super.camp, {required this.soi, required this.adversaire});

  final int soi;
  final int adversaire;
}

final class EvRappel extends Evenement {
  const EvRappel(super.camp, this.carte);

  final CarteEnJeu carte;
}

final class EvNouveauTour extends Evenement {
  const EvNouveauTour(super.camp, this.budget);

  final int budget;
}

/// L'état complet d'une partie, jamais modifié en place.
@immutable
final class EtatCombat {
  const EtatCombat({
    required this.joueur,
    required this.ordi,
    required this.aQui,
    required this.tour,
    required this.prochainUid,
    this.actu,
    this.gagnant,
    this.evenements = const [],
  });

  final Cote joueur;
  final Cote ordi;
  final Camp aQui;

  /// Tour global, à partir de 1.
  final int tour;
  final int prochainUid;
  final ActuActive? actu;
  final Camp? gagnant;

  /// Événements de la dernière action seulement.
  final List<Evenement> evenements;

  bool get termine => gagnant != null;

  Cote cote(Camp camp) => camp == Camp.joueur ? joueur : ordi;

  EtatCombat avecCote(Camp camp, Cote cote) =>
      camp == Camp.joueur ? copier(joueur: cote) : copier(ordi: cote);

  EtatCombat copier({
    Cote? joueur,
    Cote? ordi,
    Camp? aQui,
    int? tour,
    int? prochainUid,
    ActuActive? actu,
    bool sansActu = false,
    Camp? gagnant,
    List<Evenement>? evenements,
  }) => EtatCombat(
    joueur: joueur ?? this.joueur,
    ordi: ordi ?? this.ordi,
    aQui: aQui ?? this.aQui,
    tour: tour ?? this.tour,
    prochainUid: prochainUid ?? this.prochainUid,
    actu: sansActu ? null : actu ?? this.actu,
    gagnant: gagnant ?? this.gagnant,
    evenements: evenements ?? this.evenements,
  );
}
