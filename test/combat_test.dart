import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:jeu_de_cartes/data/modeles/carte.dart';
import 'package:jeu_de_cartes/data/modeles/collection.dart';
import 'package:jeu_de_cartes/data/modeles/effet_jeu.dart';
import 'package:jeu_de_cartes/features/combat/moteur/deck.dart';
import 'package:jeu_de_cartes/features/combat/moteur/etat_combat.dart';
import 'package:jeu_de_cartes/features/combat/moteur/ia.dart';
import 'package:jeu_de_cartes/features/combat/moteur/moteur_combat.dart';

Catalogue lireCatalogue() => Catalogue.depuisJson(
  jsonDecode(File('assets/data/cartes.json').readAsStringSync())
      as Map<String, dynamic>,
);

/// Carte de test aux stats choisies.
Carte carte(
  String id, {
  String type = 'Institution',
  int pv = 80,
  int cout = 1,
  List<Attaque> attaques = const [
    Attaque(nom: 'Petite', cout: 1, degats: 20),
    Attaque(nom: 'Grosse', cout: 2, degats: 50),
  ],
  String famille = 'test',
  RegleActu? regleActu,
  Combo? combo,
}) => Carte(
  id: id,
  famille: famille,
  numero: 1,
  nom: id,
  rarete: Rarete.commune,
  enGros: '',
  encadre: const Encadre(type: 'chiffre', titre: '', texte: ''),
  question: const QuestionVraiFaux(texte: '', explication: '', reponse: true),
  stats: Stats(type: type, pv: pv, cout: cout, attaques: attaques),
  liens: const [],
  sources: const [],
  maj: DateTime(2026),
  illustration: '',
  regleActu: regleActu,
  combo: combo,
);

void main() {
  final catalogue = lireCatalogue();
  final moteur = MoteurCombat(catalogue.types);

  /// Partie où chaque camp a déjà [terrainJoueur] et [terrainOrdi] en jeu.
  EtatCombat partie({
    List<Carte> terrainJoueur = const [],
    List<Carte> terrainOrdi = const [],
    List<Carte> mainJoueur = const [],
    int budget = 6,
  }) {
    var uid = 1;
    List<CarteEnJeu> poser(List<Carte> cartes) => [
      for (final c in cartes)
        CarteEnJeu(
          uid: uid++,
          carte: c,
          pv: c.stats.pv,
          pvMax: c.stats.pv,
          tourPose: 1,
        ),
    ];
    final pioche = [for (var i = 0; i < 10; i++) carte('pioche$i')];
    return EtatCombat(
      joueur: Cote(
        pioche: pioche,
        main: mainJoueur,
        terrain: poser(terrainJoueur),
        budget: budget,
        tours: 1,
      ),
      ordi: Cote(pioche: pioche, main: const [], terrain: poser(terrainOrdi)),
      aQui: Camp.joueur,
      tour: 1,
      prochainUid: uid,
    );
  }

  group('données', () {
    test('chaque effet affiché a sa règle de jeu, et inversement', () {
      for (final c in catalogue.cartes) {
        for (final a in c.stats.attaques) {
          expect(a.effet == null, a.jeu == null, reason: '${c.id} ${a.nom}');
        }
        expect(
          c.effetActu == null,
          c.regleActu == null,
          reason: '${c.id} : effet Actu',
        );
        expect(
          c.regleActu == null || catalogue.types.containsKey(c.regleActu!.type),
          isTrue,
          reason: c.id,
        );
      }
    });

    test('les types forment un pierre-feuille-ciseaux complet', () {
      for (final MapEntry(:key, :value) in catalogue.types.entries) {
        expect(catalogue.types[value.fortContre]!.faibleContre, key);
      }
    });
  });

  group('début de partie', () {
    test('5 cartes en main, 2 € pour commencer, le joueur commence', () {
      final deck = deckDeLOrdi(catalogue, Random(1)).cartes;
      final etat = moteur.demarrer(
        deckJoueur: deck,
        deckOrdi: deck,
        alea: Random(1),
      );
      expect(etat.aQui, Camp.joueur);
      expect(etat.joueur.main, hasLength(ReglesCombat.mainDeDepart));
      expect(etat.joueur.pioche, hasLength(15));
      expect(etat.joueur.budget, 2);
    });

    test('le deck du joueur se complète avec des cartes prêtées', () {
      const collection = Collection(exemplaires: {'secu-01': 5, 'sante-02': 1});
      final deck = deckDuJoueur(catalogue, collection, Random(3));
      expect(deck.cartes, hasLength(ReglesCombat.tailleDeck));
      expect(deck.cartes.where((c) => c.id == 'secu-01'), hasLength(2));
      expect(deck.pretees, 17);
      for (final c in deck.cartes) {
        expect(
          deck.cartes.where((x) => x.id == c.id).length,
          lessThanOrEqualTo(exemplairesMaxParDeck),
        );
      }
    });
  });

  group('poser', () {
    test("coûte des euros et refuse ce qu'on ne peut pas payer", () {
      final etat = partie(
        mainJoueur: [carte('a', cout: 2), carte('b', cout: 3)],
        budget: 3,
      );
      final apres = moteur.poser(etat, Camp.joueur, 0);
      expect(apres.joueur.budget, 1);
      expect(apres.joueur.terrain.single.carte.id, 'a');
      expect(moteur.peutPoser(apres, Camp.joueur, 0), isFalse);
      expect(() => moteur.poser(apres, Camp.joueur, 0), throwsStateError);
    });

    test('trois cartes en jeu au maximum', () {
      final etat = partie(
        terrainJoueur: [carte('a'), carte('b'), carte('c')],
        mainJoueur: [carte('d')],
      );
      expect(moteur.peutPoser(etat, Camp.joueur, 0), isFalse);
    });

    test('une carte Actu impose sa règle, même aux cartes déjà en jeu', () {
      final actu = carte(
        'actu',
        regleActu: const RegleActu(type: 'Solidarité', pv: -10),
      );
      final etat = partie(
        terrainOrdi: [carte('s', type: 'Solidarité')],
        mainJoueur: [
          actu,
          carte('s2', type: 'Solidarité'),
        ],
      );
      var apres = moteur.poser(etat, Camp.joueur, 0);
      expect(apres.actu?.carte.id, 'actu');
      expect(apres.ordi.terrain.single.pv, 70);
      expect(apres.evenements.whereType<EvActuActivee>(), hasLength(1));
      apres = moteur.poser(apres, Camp.joueur, 0);
      expect(apres.joueur.terrain.last.pv, 70);
    });

    test('une règle Actu de coût rend une carte plus chère', () {
      final etat = partie(mainJoueur: [carte('b', type: 'Budget', cout: 2)])
          .copier(
            actu: ActuActive(
              carte: carte('x'),
              regle: const RegleActu(type: 'Budget', cout: 1),
            ),
          );
      expect(moteur.coutPose(etat, etat.joueur.main.single), 3);
    });
  });

  group('attaquer', () {
    test('dégâts normaux, puis forte et faible efficacité', () {
      // Solidarité est forte contre Budget et faible contre Droits.
      final sol = carte('sol', type: 'Solidarité');
      final etat = partie(
        terrainJoueur: [sol],
        terrainOrdi: [
          carte('inst', pv: 200),
          carte('bud', type: 'Budget', pv: 200),
          carte('dr', type: 'Droits', pv: 200),
        ],
      );
      final attaquant = etat.joueur.terrain.single;
      final attaque = sol.stats.attaques[1];
      int degatsContre(int i) => moteur.degatsPrevus(
        etat,
        Camp.joueur,
        attaquant,
        attaque,
        etat.ordi.terrain[i],
      );
      expect(degatsContre(0), 50);
      expect(degatsContre(1), 75);
      expect(degatsContre(2), 25);
    });

    test("une carte ne peut attaquer qu'une fois par tour", () {
      final etat = partie(
        terrainJoueur: [carte('a')],
        terrainOrdi: [carte('b')],
      );
      final apres = moteur.attaquer(
        etat,
        Camp.joueur,
        uidAttaquant: 1,
        indexAttaque: 0,
        uidCible: 2,
        alea: Random(1),
      );
      expect(apres.ordi.terrain.single.pv, 60);
      expect(apres.joueur.budget, 5);
      expect(moteur.peutAttaquer(apres, Camp.joueur, 1, 1), isFalse);
    });

    test('KO à 0 PV, et trois KO font gagner', () {
      final fort = carte(
        'fort',
        attaques: const [Attaque(nom: 'Boum', cout: 0, degats: 500)],
      );
      var etat = partie(
        terrainJoueur: [fort, fort, fort],
        terrainOrdi: [carte('x'), carte('y'), carte('z')],
      );
      for (var i = 0; i < 3; i++) {
        etat = moteur.attaquer(
          etat,
          Camp.joueur,
          uidAttaquant: 1 + i,
          indexAttaque: 0,
          uidCible: 4 + i,
          alea: Random(1),
        );
        expect(etat.evenements.whereType<EvKo>(), hasLength(1));
      }
      expect(etat.joueur.kos, 3);
      expect(etat.ordi.defausse, hasLength(3));
      expect(etat.gagnant, Camp.joueur);
    });

    test('le coup critique double les dégâts', () {
      final etat = partie(
        terrainJoueur: [carte('a')],
        terrainOrdi: [carte('b')],
      );
      final apres = moteur.attaquer(
        etat,
        Camp.joueur,
        uidAttaquant: 1,
        indexAttaque: 0,
        uidCible: 2,
        alea: Random(1),
        critique: true,
      );
      expect(apres.ordi.terrain.single.pv, 40);
    });

    test('le combo double les dégâts quand la partenaire est en jeu', () {
      final avecCombo = carte(
        'a',
        combo: const Combo(avec: 'p', effet: ''),
      );
      final etat = partie(
        terrainJoueur: [avecCombo, carte('p')],
        terrainOrdi: [carte('b', pv: 200)],
      );
      final apres = moteur.attaquer(
        etat,
        Camp.joueur,
        uidAttaquant: 1,
        indexAttaque: 0,
        uidCible: 3,
        alea: Random(1),
      );
      expect(apres.ordi.terrain.single.pv, 160);
      expect((apres.evenements.first as EvAttaque).combo, isTrue);
    });
  });

  group('effets', () {
    EtatCombat attaqueAvec(EffetJeu effet, {EtatCombat? depart}) {
      final attaquant = carte(
        'a',
        attaques: [
          Attaque(nom: 'E', cout: 1, degats: 10, effet: 'x', jeu: effet),
        ],
      );
      final etat =
          depart ??
          partie(
            terrainJoueur: [attaquant, carte('allie')],
            terrainOrdi: [carte('b', pv: 200, type: 'Solidarité')],
          );
      return moteur.attaquer(
        etat,
        Camp.joueur,
        uidAttaquant: 1,
        indexAttaque: 0,
        uidCible: 3,
        alea: Random(1),
      );
    }

    test('soin : la carte la plus abîmée, sans dépasser son maximum', () {
      final base = partie(
        terrainJoueur: [
          carte(
            'a',
            attaques: const [
              Attaque(
                nom: 'E',
                cout: 1,
                degats: 10,
                effet: 'x',
                jeu: EffetSoin(valeur: 20, cible: CibleSoin.une),
              ),
            ],
          ),
          carte('allie'),
        ],
        terrainOrdi: [carte('b', pv: 200)],
      );
      final blesse = base.avecCote(
        Camp.joueur,
        base.joueur.copier(
          terrain: [
            base.joueur.terrain[0],
            base.joueur.terrain[1].copier(pv: 70),
          ],
        ),
      );
      final apres = attaqueAvec(
        const EffetSoin(valeur: 20, cible: CibleSoin.une),
        depart: blesse,
      );
      expect(apres.joueur.terrain[1].pv, 80);
    });

    test('bouclier : bloque la prochaine attaque adverse', () {
      final apres = attaqueAvec(const EffetBouclier());
      expect(apres.joueur.bouclier, isNotNull);
      final tourOrdi = moteur.finirTour(apres);
      final riposte = moteur.attaquer(
        tourOrdi,
        Camp.ordi,
        uidAttaquant: 3,
        indexAttaque: 0,
        uidCible: 1,
        alea: Random(1),
      );
      expect((riposte.evenements.first as EvAttaque).issue, Issue.bloque);
      expect(riposte.joueur.terrain.first.pv, 80);
      expect(riposte.joueur.bouclier, isNull);
    });

    test('étourdir : la prochaine attaque adverse peut rater', () {
      final apres = moteur.finirTour(attaqueAvec(const EffetEtourdir()));
      expect(apres.ordi.etourdi, isTrue);
      final issues = <Issue>{};
      for (var graine = 0; graine < 20; graine++) {
        final riposte = moteur.attaquer(
          apres,
          Camp.ordi,
          uidAttaquant: 3,
          indexAttaque: 0,
          uidCible: 1,
          alea: Random(graine),
        );
        issues.add((riposte.evenements.first as EvAttaque).issue);
      }
      expect(issues, {Issue.rate, Issue.touche});
    });

    test("budget : l'adversaire perd 1 € à son prochain tour", () {
      final apres = moteur.finirTour(
        attaqueAvec(const EffetBudget(adversaire: -1)),
      );
      // Partie construite à la main : pas de bonus de départ ici.
      expect(apres.ordi.budget, ReglesCombat.budgetDuTour(1) - 1);
    });

    test('renvoi : la cible repart dans la pioche sans dégâts', () {
      final apres = attaqueAvec(const EffetRenvoi());
      expect(apres.ordi.terrain, isEmpty);
      expect(apres.ordi.pioche.last.id, 'b');
      expect(apres.joueur.kos, 0);
    });

    test('zone : toutes les cartes adverses du type perdent des PV', () {
      final apres = attaqueAvec(
        const EffetZone(valeur: 10, type: 'Solidarité'),
      );
      // 10 dégâts de l'attaque (Institution contre Solidarité : normal),
      // puis 10 de zone.
      expect(apres.ordi.terrain.single.pv, 180);
    });

    test('annule la règle Actu en cours', () {
      final etat =
          partie(
            terrainJoueur: [
              carte(
                'a',
                attaques: const [
                  Attaque(
                    nom: 'E',
                    cout: 1,
                    degats: 10,
                    effet: 'x',
                    jeu: EffetAnnuleActu(),
                  ),
                ],
              ),
              carte('allie'),
            ],
            terrainOrdi: [carte('b', pv: 200)],
          ).copier(
            actu: ActuActive(
              carte: carte('x'),
              regle: const RegleActu(type: 'Budget', cout: 1),
            ),
          );
      final apres = attaqueAvec(const EffetAnnuleActu(), depart: etat);
      expect(apres.actu, isNull);
    });
  });

  group('fin de tour', () {
    test('le budget augmente chaque tour et on pioche une carte', () {
      final deck = deckDeLOrdi(catalogue, Random(2)).cartes;
      var etat = moteur.demarrer(
        deckJoueur: deck,
        deckOrdi: deck,
        alea: Random(2),
      );
      etat = moteur.finirTour(etat);
      expect(etat.aQui, Camp.ordi);
      // Celui qui joue en second reçoit un bonus à son premier tour.
      expect(etat.ordi.budget, 2 + ReglesCombat.bonusSecondJoueur);
      expect(etat.ordi.main, hasLength(6));
      etat = moteur.finirTour(etat);
      expect(etat.joueur.budget, 3);
      expect(ReglesCombat.budgetDuTour(20), ReglesCombat.budgetMax);
    });
  });

  group('parties complètes', () {
    test('ordi contre ordi : chaque partie se termine, en 3 à 30 tours', () {
      final tours = <int>[];
      for (var graine = 0; graine < 200; graine++) {
        final alea = Random(graine);
        var etat = moteur.demarrer(
          deckJoueur: deckDeLOrdi(catalogue, alea).cartes,
          deckOrdi: deckDeLOrdi(catalogue, alea).cartes,
          alea: alea,
        );
        var actions = 0;
        while (!etat.termine) {
          expect(actions++, lessThan(2000), reason: 'graine $graine bloquée');
          etat = switch (choisirActionIa(moteur, etat)) {
            PoserIa(:final indexMain) => moteur.poser(
              etat,
              etat.aQui,
              indexMain,
            ),
            AttaquerIa(
              :final uidAttaquant,
              :final indexAttaque,
              :final uidCible,
            ) =>
              moteur.attaquer(
                etat,
                etat.aQui,
                uidAttaquant: uidAttaquant,
                indexAttaque: indexAttaque,
                uidCible: uidCible,
                alea: alea,
              ),
            FinirIa() => moteur.finirTour(etat),
          };
          // Aucune carte en jeu ne dépasse son maximum ni ne reste à 0 PV.
          for (final camp in Camp.values) {
            for (final c in etat.cote(camp).terrain) {
              expect(c.pv, inInclusiveRange(1, c.pvMax));
            }
          }
        }
        tours.add(etat.tour);
      }
      tours.sort();
      final mediane = tours[tours.length ~/ 2];
      // Une partie dure en général 3 à 5 minutes : une dizaine de tours.
      expect(mediane, inInclusiveRange(6, 24));
      expect(tours.last, lessThanOrEqualTo(60));
    });
  });
}
