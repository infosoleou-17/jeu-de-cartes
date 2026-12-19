import 'dart:math';

import 'package:jeu_de_cartes/data/modeles/carte.dart';
import 'package:jeu_de_cartes/data/modeles/effet_jeu.dart';
import 'package:jeu_de_cartes/features/combat/moteur/etat_combat.dart';

/// Les règles du « Cliché Battle ». Chaque action prend un état et en rend un
/// nouveau, avec la liste de ce qui s'est passé dans `evenements`.
///
/// Les actions interdites lèvent une [StateError] : l'écran ne les propose
/// jamais, et les tests vérifient qu'elles sont bien refusées.
final class MoteurCombat {
  const MoteurCombat(this.types);

  /// Qui est fort et faible contre qui (pierre-feuille-ciseaux).
  final Map<String, RelationType> types;

  // ---------------------------------------------------------------- départ

  /// Nouvelle partie. [commence] joue en premier ; l'autre camp reçoit
  /// [ReglesCombat.bonusSecondJoueur] euros à son premier tour.
  ///
  /// Le deck de [commence] est mélangé en premier : avec le même [alea], la
  /// partie est identique quel que soit le côté d'où on la regarde.
  EtatCombat demarrer({
    required List<Carte> deckJoueur,
    required List<Carte> deckOrdi,
    required Random alea,
    Camp commence = Camp.joueur,
  }) {
    Cote preparer(List<Carte> deck) {
      final pioche = [...deck]..shuffle(alea);
      final main = pioche.take(ReglesCombat.mainDeDepart).toList();
      return Cote(
        pioche: List.unmodifiable(pioche.skip(main.length)),
        main: List.unmodifiable(main),
      );
    }

    final decks = {Camp.joueur: deckJoueur, Camp.ordi: deckOrdi};
    final premier = preparer(decks[commence]!)
        .copier(tours: 1, budget: ReglesCombat.budgetDuTour(1));
    final second = preparer(decks[commence.adverse]!)
        .copier(ajustementBudget: ReglesCombat.bonusSecondJoueur);
    return EtatCombat(
      joueur: commence == Camp.joueur ? premier : second,
      ordi: commence == Camp.joueur ? second : premier,
      aQui: commence,
      tour: 1,
      prochainUid: 1,
      evenements: [EvNouveauTour(commence, premier.budget)],
    );
  }

  // ---------------------------------------------------------------- poser

  /// Prix pour poser [carte], règle Actu comprise.
  int coutPose(EtatCombat etat, Carte carte) {
    final regle = etat.actu?.regle;
    final bonus = regle != null && regle.type == carte.stats.type
        ? regle.cout
        : 0;
    return carte.stats.cout + bonus;
  }

  bool peutPoser(EtatCombat etat, Camp camp, int indexMain) {
    if (etat.termine || etat.aQui != camp) return false;
    final cote = etat.cote(camp);
    if (indexMain < 0 || indexMain >= cote.main.length) return false;
    return !cote.terrainPlein &&
        coutPose(etat, cote.main[indexMain]) <= cote.budget;
  }

  EtatCombat poser(EtatCombat etat, Camp camp, int indexMain) {
    if (!peutPoser(etat, camp, indexMain)) {
      throw StateError('Impossible de poser cette carte.');
    }
    final cote = etat.cote(camp);
    final carte = cote.main[indexMain];
    final evenements = <Evenement>[];
    var suite = etat;

    // Une carte Actu impose sa règle avant d'arriver sur le terrain.
    if (carte.regleActu case final regle?) {
      suite = _appliquerRegle(suite, ActuActive(carte: carte, regle: regle));
      evenements.add(EvActuActivee(camp, carte));
    }

    final pvMax = _pvAvecRegle(suite, carte);
    final enJeu = CarteEnJeu(
      uid: suite.prochainUid,
      carte: carte,
      pv: pvMax,
      pvMax: pvMax,
      tourPose: suite.tour,
    );
    final coteSuite = suite.cote(camp);
    final main = [...coteSuite.main]..removeAt(indexMain);
    suite = suite
        .avecCote(
          camp,
          coteSuite.copier(
            main: List.unmodifiable(main),
            terrain: List.unmodifiable([...coteSuite.terrain, enJeu]),
            budget: coteSuite.budget - coutPose(etat, carte),
          ),
        )
        .copier(prochainUid: suite.prochainUid + 1);
    evenements.insert(0, EvCartePosee(camp, enJeu));
    return suite.copier(evenements: List.unmodifiable(evenements));
  }

  int _pvAvecRegle(EtatCombat etat, Carte carte) {
    final regle = etat.actu?.regle;
    final bonus = regle != null && regle.type == carte.stats.type
        ? regle.pv
        : 0;
    return max(ReglesCombat.pvMinimum, carte.stats.pv + bonus);
  }

  /// Active une règle Actu : elle touche aussi les cartes déjà en jeu.
  EtatCombat _appliquerRegle(EtatCombat etat, ActuActive actu) {
    var suite = etat.copier(actu: actu);
    final regle = actu.regle;
    if (regle.pv == 0) return suite;
    for (final camp in Camp.values) {
      final cote = suite.cote(camp);
      suite = suite.avecCote(
        camp,
        cote.copier(
          terrain: List.unmodifiable([
            for (final c in cote.terrain)
              if (c.type == regle.type)
                c.copier(
                  pv: max(1, c.pv + regle.pv),
                  pvMax: max(1, c.pvMax + regle.pv),
                )
              else
                c,
          ]),
        ),
      );
    }
    return suite;
  }

  // -------------------------------------------------------------- attaquer

  /// 1 si [attaquant] est fort contre [cible], -1 s'il est faible, sinon 0.
  int efficacite(String attaquant, String cible) {
    final relation = types[attaquant];
    if (relation == null) return 0;
    if (relation.fortContre == cible) return 1;
    if (relation.faibleContre == cible) return -1;
    return 0;
  }

  bool peutAttaquer(
    EtatCombat etat,
    Camp camp,
    int uidAttaquant,
    int indexAttaque,
  ) {
    if (etat.termine || etat.aQui != camp) return false;
    final cote = etat.cote(camp);
    final attaquant = cote.enJeu(uidAttaquant);
    if (attaquant == null || attaquant.aAttaque) return false;
    final attaques = attaquant.carte.stats.attaques;
    if (indexAttaque < 0 || indexAttaque >= attaques.length) return false;
    return attaques[indexAttaque].cout <= cote.budget &&
        etat.cote(camp.adverse).terrain.isNotEmpty;
  }

  /// Vrai si la carte partenaire du combo de [attaquant] est dans son camp.
  bool comboActif(Cote cote, CarteEnJeu attaquant) {
    final combo = attaquant.carte.combo;
    if (combo == null) return false;
    return cote.terrain.any(
      (c) => c.uid != attaquant.uid && c.carte.id == combo.avec,
    );
  }

  bool _autreAllie(
    Cote cote,
    CarteEnJeu attaquant, {
    String? type,
    String? famille,
  }) => cote.terrain.any(
    (c) =>
        c.uid != attaquant.uid &&
        (type == null || c.type == type) &&
        (famille == null || c.carte.famille == famille),
  );

  /// Dégâts que ferait l'attaque, sans hasard ni coup critique. Sert à
  /// l'aperçu à l'écran et à l'ordinateur.
  int degatsPrevus(
    EtatCombat etat,
    Camp camp,
    CarteEnJeu attaquant,
    Attaque attaque,
    CarteEnJeu cible,
  ) => _degats(
    etat,
    etat.cote(camp),
    attaquant,
    attaque,
    cible,
    bonusHasard: 0,
    critique: false,
  );

  int _degats(
    EtatCombat etat,
    Cote cote,
    CarteEnJeu attaquant,
    Attaque attaque,
    CarteEnJeu cible, {
    required int bonusHasard,
    required bool critique,
  }) {
    var d = attaque.degats;
    switch (attaque.jeu) {
      case EffetBonus(:final valeur, :final siType, :final siFamille)
          when _autreAllie(cote, attaquant, type: siType, famille: siFamille):
        d += valeur;
      case EffetCumul(:final valeur):
        d += valeur * ((etat.tour - attaquant.tourPose) ~/ 2);
      case EffetHasard():
        d += bonusHasard;
      default:
        break;
    }
    switch (efficacite(attaquant.type, cible.type)) {
      case 1:
        d = ((d * 3 / 2) / 5).ceil() * 5;
      case -1:
        d = max(5, ((d / 2) / 5).floor() * 5);
    }
    if (attaque.jeu case EffetDouble(:final type) when cible.type == type) {
      d *= 2;
    }
    if (comboActif(cote, attaquant)) d *= 2;
    if (critique) d *= 2;
    return d;
  }

  EtatCombat attaquer(
    EtatCombat etat,
    Camp camp, {
    required int uidAttaquant,
    required int indexAttaque,
    required int uidCible,
    required Random alea,
    bool critique = false,
  }) {
    if (!peutAttaquer(etat, camp, uidAttaquant, indexAttaque)) {
      throw StateError('Attaque impossible.');
    }
    final adverse = camp.adverse;
    final cible = etat.cote(adverse).enJeu(uidCible);
    if (cible == null) throw StateError('Cible introuvable.');

    var cote = etat.cote(camp);
    final attaquant = cote.enJeu(uidAttaquant)!;
    final attaque = attaquant.carte.stats.attaques[indexAttaque];
    final effet = attaque.jeu;
    final evenements = <Evenement>[];

    // Payer et marquer l'attaquante.
    cote = cote.copier(
      budget: cote.budget - attaque.cout,
      terrain: _remplacer(cote.terrain, attaquant.copier(aAttaque: true)),
    );
    var suite = etat.avecCote(camp, cote);
    var adv = suite.cote(adverse);

    var issue = Issue.touche;
    if (cote.etourdi) {
      suite = suite.avecCote(camp, cote.copier(etourdi: false));
      if (effet is! EffetInfaillible && alea.nextBool()) issue = Issue.rate;
    }
    if (issue == Issue.touche &&
        (adv.bouclier?.bloque(attaquant.type) ?? false)) {
      adv = adv.copier(sansBouclier: true);
      suite = suite.avecCote(adverse, adv);
      issue = Issue.bloque;
    }
    if (issue == Issue.touche &&
        effet is EffetRenvoi &&
        (effet.type == null || effet.type == cible.type)) {
      adv = adv.copier(
        terrain: List.unmodifiable(
          adv.terrain.where((c) => c.uid != cible.uid),
        ),
        pioche: List.unmodifiable([...adv.pioche, cible.carte]),
      );
      suite = suite.avecCote(adverse, adv);
      issue = Issue.renvoye;
    }

    var degats = 0;
    if (issue == Issue.touche) {
      final hasard = effet is EffetHasard && alea.nextBool() ? effet.valeur : 0;
      degats = _degats(
        suite,
        suite.cote(camp),
        attaquant,
        attaque,
        cible,
        bonusHasard: hasard,
        critique: critique,
      );
    }
    evenements.add(
      EvAttaque(
        camp,
        attaquant: attaquant,
        attaque: attaque,
        cible: cible,
        issue: issue,
        degats: degats,
        efficacite: efficacite(attaquant.type, cible.type),
        critique: critique && issue == Issue.touche,
        combo: issue == Issue.touche && comboActif(suite.cote(camp), attaquant),
      ),
    );
    if (degats > 0) {
      suite = _blesser(suite, camp, cible.uid, degats, evenements);
    }
    if (issue != Issue.rate && effet != null) {
      suite = _effetApres(suite, camp, attaquant.uid, effet, evenements);
    }
    return _verifierFin(suite)
        .copier(evenements: List.unmodifiable(evenements));
  }

  List<CarteEnJeu> _remplacer(List<CarteEnJeu> terrain, CarteEnJeu carte) =>
      List.unmodifiable([
        for (final c in terrain)
          if (c.uid == carte.uid) carte else c,
      ]);

  /// Retire [degats] PV à une carte du camp adverse de [camp], et la met KO
  /// si besoin.
  EtatCombat _blesser(
    EtatCombat etat,
    Camp camp,
    int uid,
    int degats,
    List<Evenement> evenements,
  ) {
    final adverse = camp.adverse;
    final adv = etat.cote(adverse);
    final cible = adv.enJeu(uid);
    if (cible == null) return etat;
    final pv = cible.pv - degats;
    if (pv > 0) {
      return etat.avecCote(
        adverse,
        adv.copier(terrain: _remplacer(adv.terrain, cible.copier(pv: pv))),
      );
    }
    evenements.add(EvKo(camp, cible.carte));
    final suite = etat.avecCote(
      adverse,
      adv.copier(
        terrain: List.unmodifiable(adv.terrain.where((c) => c.uid != uid)),
        defausse: List.unmodifiable([...adv.defausse, cible.carte]),
      ),
    );
    final cote = suite.cote(camp);
    return suite.avecCote(camp, cote.copier(kos: cote.kos + 1));
  }

  EtatCombat _effetApres(
    EtatCombat etat,
    Camp camp,
    int uidAttaquant,
    EffetJeu effet,
    List<Evenement> evenements,
  ) {
    final adverse = camp.adverse;
    final cote = etat.cote(camp);
    switch (effet) {
      case EffetSoin():
        return _soigner(etat, camp, uidAttaquant, effet, evenements);
      case EffetBouclier(:final type):
        evenements.add(EvBouclier(camp));
        return etat.avecCote(camp, cote.copier(bouclier: Bouclier(type: type)));
      case EffetEtourdir():
        evenements.add(EvEtourdi(camp));
        return etat.avecCote(adverse, etat.cote(adverse).copier(etourdi: true));
      case EffetBudget(:final soi, :final adversaire):
        evenements.add(EvBudget(camp, soi: soi, adversaire: adversaire));
        final adv = etat.cote(adverse);
        return etat
            .avecCote(
              camp,
              cote.copier(ajustementBudget: cote.ajustementBudget + soi),
            )
            .avecCote(
              adverse,
              adv.copier(ajustementBudget: adv.ajustementBudget + adversaire),
            );
      case EffetZone(:final valeur, :final type):
        var suite = etat;
        for (final c in etat.cote(adverse).terrain) {
          if (c.type != type) continue;
          evenements.add(EvDegatsZone(camp, c.carte, valeur));
          suite = _blesser(suite, camp, c.uid, valeur, evenements);
        }
        return suite;
      case EffetAnnuleActu():
        if (etat.actu == null) return etat;
        evenements.add(EvActuAnnulee(camp));
        return etat.copier(sansActu: true);
      case EffetRappel(:final valeur):
        if (cote.defausse.isEmpty || cote.terrainPlein) return etat;
        final carte = cote.defausse.last;
        final pvMax = _pvAvecRegle(etat, carte);
        final revenue = CarteEnJeu(
          uid: etat.prochainUid,
          carte: carte,
          pv: min(valeur, pvMax),
          pvMax: pvMax,
          tourPose: etat.tour,
          aAttaque: true,
        );
        evenements.add(EvRappel(camp, revenue));
        return etat
            .avecCote(
              camp,
              cote.copier(
                defausse: List.unmodifiable(
                  cote.defausse.take(cote.defausse.length - 1),
                ),
                terrain: List.unmodifiable([...cote.terrain, revenue]),
              ),
            )
            .copier(prochainUid: etat.prochainUid + 1);
      case EffetBonus() ||
          EffetCumul() ||
          EffetDouble() ||
          EffetHasard() ||
          EffetRenvoi() ||
          EffetInfaillible():
        // Effets déjà comptés pendant l'attaque.
        return etat;
    }
  }

  EtatCombat _soigner(
    EtatCombat etat,
    Camp camp,
    int uidAttaquant,
    EffetSoin effet,
    List<Evenement> evenements,
  ) {
    final cote = etat.cote(camp);
    final attaquant = cote.enJeu(uidAttaquant);
    if (attaquant == null) return etat;
    if ((effet.siType != null || effet.siFamille != null) &&
        !_autreAllie(
          cote,
          attaquant,
          type: effet.siType,
          famille: effet.siFamille,
        )) {
      return etat;
    }
    bool eligible(CarteEnJeu c) =>
        (effet.type == null || c.type == effet.type) &&
        (effet.famille == null || c.carte.famille == effet.famille);

    final cibles = <int>{};
    switch (effet.cible) {
      case CibleSoin.soi:
        cibles.add(attaquant.uid);
      case CibleSoin.toutes:
        cibles.addAll(cote.terrain.where(eligible).map((c) => c.uid));
      case CibleSoin.une:
        final candidates = cote.terrain.where(eligible).toList()
          ..sort((a, b) => (b.pvMax - b.pv).compareTo(a.pvMax - a.pv));
        if (candidates.isNotEmpty) cibles.add(candidates.first.uid);
    }
    final terrain = <CarteEnJeu>[];
    for (final c in cote.terrain) {
      if (!cibles.contains(c.uid)) {
        terrain.add(c);
        continue;
      }
      final gain = min(effet.valeur, c.pvMax - c.pv);
      if (gain > 0) evenements.add(EvSoin(camp, c.carte, gain));
      terrain.add(c.copier(pv: c.pv + gain));
    }
    return etat.avecCote(
      camp,
      cote.copier(terrain: List.unmodifiable(terrain)),
    );
  }

  EtatCombat _verifierFin(EtatCombat etat) {
    for (final camp in Camp.values) {
      if (etat.cote(camp).kos >= ReglesCombat.koPourGagner) {
        return etat.copier(gagnant: camp);
      }
    }
    return etat;
  }

  // ------------------------------------------------------------ fin de tour

  EtatCombat finirTour(EtatCombat etat) {
    if (etat.termine) throw StateError('La partie est finie.');
    final camp = etat.aQui;
    final cote = etat.cote(camp);
    var suite = etat.avecCote(
      camp,
      cote.copier(
        terrain: List.unmodifiable([
          for (final c in cote.terrain) c.copier(aAttaque: false),
        ]),
      ),
    );

    final prochain = camp.adverse;
    final suivant = suite.cote(prochain);
    final tours = suivant.tours + 1;
    final budget = max(
      0,
      ReglesCombat.budgetDuTour(tours) + suivant.ajustementBudget,
    );
    var pioche = suivant.pioche;
    var main = suivant.main;
    if (main.length < ReglesCombat.mainMax && pioche.isNotEmpty) {
      main = List.unmodifiable([...main, pioche.first]);
      pioche = List.unmodifiable(pioche.skip(1));
    }
    final coteSuivant = suivant.copier(
      tours: tours,
      budget: budget,
      ajustementBudget: 0,
      main: main,
      pioche: pioche,
    );
    suite = suite
        .avecCote(prochain, coteSuivant)
        .copier(aQui: prochain, tour: etat.tour + 1);
    if (coteSuivant.epuise) suite = suite.copier(gagnant: camp);
    return suite.copier(
      evenements: List.unmodifiable([EvNouveauTour(prochain, budget)]),
    );
  }
}
