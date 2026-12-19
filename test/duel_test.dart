import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jeu_de_cartes/data/donnees_providers.dart';
import 'package:jeu_de_cartes/data/en_ligne/compte_service.dart';
import 'package:jeu_de_cartes/data/en_ligne/duel_service.dart';
import 'package:jeu_de_cartes/data/modeles/carte.dart';
import 'package:jeu_de_cartes/features/booster/booster_notifier.dart';
import 'package:jeu_de_cartes/features/combat/combat_notifier.dart';
import 'package:jeu_de_cartes/features/combat/moteur/action_combat.dart';
import 'package:jeu_de_cartes/features/combat/moteur/etat_combat.dart';
import 'package:jeu_de_cartes/features/combat/moteur/moteur_combat.dart';
import 'package:jeu_de_cartes/features/duel/duel_notifier.dart';
import 'package:jeu_de_cartes/features/duel/rejeu_duel.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'combat_test.dart' show lireCatalogue;

/// Une action permise au hasard pour le camp dont c'est le tour.
ActionCombat actionAuHasard(MoteurCombat moteur, EtatCombat etat, Random r) {
  final camp = etat.aQui;
  final cote = etat.cote(camp);
  final poses = [
    for (var i = 0; i < cote.main.length; i++)
      if (moteur.peutPoser(etat, camp, i)) PoserAction(i),
  ];
  final attaques = [
    for (final c in cote.terrain)
      for (var x = 0; x < c.carte.stats.attaques.length; x++)
        if (moteur.peutAttaquer(etat, camp, c.uid, x))
          for (final cible in etat.cote(camp.adverse).terrain)
            AttaqueAction(
              uidAttaquant: c.uid,
              indexAttaque: x,
              uidCible: cible.uid,
              critique: r.nextBool(),
            ),
  ];
  final possibles = <ActionCombat>[...poses, ...attaques];
  if (possibles.isEmpty || r.nextInt(5) == 0) return const FinTourAction();
  return possibles[r.nextInt(possibles.length)];
}

DonneesDuel donnees(
  RoleDuel moi,
  Catalogue catalogue,
  List<Map<String, dynamic>> actions, {
  int graine = 4242,
}) {
  final ids = [for (final c in catalogue.cartes) c.id];
  return DonneesDuel(
    id: 'd1',
    moi: moi,
    adversaire: moi == RoleDuel.a ? 'Zoé' : 'Léo',
    graine: graine,
    deckA: ids.take(20).toList(),
    deckB: ids.skip(30).take(20).toList(),
    actions: actions,
    statut: StatutDuel.enCours,
    aQui: RoleDuel.a,
  );
}

/// Faux serveur de duels, partagé par deux « téléphones ».
final class FauxDuels {
  final Map<String, Map<String, dynamic>> duels = {};
  var _n = 0;

  DuelService pour(RoleDuel role) => _FauxDuelService(this, role);
}

final class _FauxDuelService implements DuelService {
  _FauxDuelService(this.serveur, this.role);

  final FauxDuels serveur;
  final RoleDuel role;

  @override
  Future<String> defier(String amiId, List<String> deck) async {
    final id = 'duel-${serveur._n++}';
    serveur.duels[id] = {
      'graine': 777,
      'deck_a': deck,
      'deck_b': null,
      'actions': <Map<String, dynamic>>[],
      'statut': 'propose',
      'a_qui': 'a',
      'gagnant': null,
    };
    return id;
  }

  @override
  Future<void> repondreDuel(String id, List<String>? deck) async {
    final d = serveur.duels[id]!;
    d['deck_b'] = deck;
    d['statut'] = deck == null ? 'refuse' : 'en_cours';
  }

  @override
  Future<void> jouerTour(
    String id, {
    required int deja,
    required List<Map<String, Object>> actions,
    RoleDuel? gagnant,
  }) async {
    final d = serveur.duels[id]!;
    final connues = d['actions'] as List<Map<String, dynamic>>;
    if (d['a_qui'] != role.name || connues.length != deja) {
      throw const CompteException(ErreurCompte.pasTonTour);
    }
    connues.addAll(actions);
    if (gagnant == null) {
      d['a_qui'] = role.autre.name;
    } else {
      d['statut'] = 'fini';
      d['gagnant'] = gagnant.name;
    }
  }

  @override
  Future<void> quitterDuel(String id) async {}

  @override
  Future<List<ResumeDuel>> duels() async => const [];

  @override
  Future<DonneesDuel> duel(String id) async {
    final d = serveur.duels[id]!;
    return DonneesDuel.depuisJson(id, {
      ...d,
      'actions': List<Map<String, dynamic>>.of(
        d['actions'] as List<Map<String, dynamic>>,
      ),
      'role': role.name,
      'pseudo': role == RoleDuel.a ? 'Zoé' : 'Léo',
    });
  }
}

void main() {
  final catalogue = lireCatalogue();
  final moteur = MoteurCombat(catalogue.types);

  group('rejeu', () {
    test('une action se relit telle quelle depuis le JSON', () {
      const actions = <ActionCombat>[
        PoserAction(2),
        AttaqueAction(uidAttaquant: 1, indexAttaque: 0, uidCible: 3),
        AttaqueAction(
          uidAttaquant: 4,
          indexAttaque: 1,
          uidCible: 2,
          critique: true,
        ),
        FinTourAction(),
      ];
      for (final a in actions) {
        expect(ActionCombat.depuisJson(a.versJson()).versJson(), a.versJson());
      }
      expect(
        () => ActionCombat.depuisJson(const {'z': 1}),
        throwsFormatException,
      );
    });

    test('les deux téléphones voient la même partie, chacun de son côté', () {
      for (var partie = 0; partie < 30; partie++) {
        final r = Random(partie);
        final actions = <Map<String, dynamic>>[];
        // Le joueur A joue toute la partie (les deux camps) depuis son côté.
        var vueA = rejouerDuel(
          moteur,
          catalogue,
          donnees(RoleDuel.a, catalogue, actions, graine: partie * 31 + 1),
        );
        while (!vueA.etat.termine && actions.length < 400) {
          actions.add(actionAuHasard(moteur, vueA.etat, r).versJson());
          vueA = rejouerDuel(
            moteur,
            catalogue,
            donnees(RoleDuel.a, catalogue, actions, graine: partie * 31 + 1),
          );
          expect(vueA.actionsValides, actions.length);
        }
        final vueB = rejouerDuel(
          moteur,
          catalogue,
          donnees(RoleDuel.b, catalogue, actions, graine: partie * 31 + 1),
        );
        expect(vueB.actionsValides, actions.length, reason: 'partie $partie');
        final a = vueA.etat;
        final b = vueB.etat;
        String resume(Cote c) => [
          c.kos,
          c.budget,
          [for (final x in c.terrain) '${x.carte.id}:${x.pv}'],
          [for (final x in c.main) x.id],
          c.pioche.length,
        ].join('|');
        expect(resume(a.joueur), resume(b.ordi), reason: 'partie $partie');
        expect(resume(a.ordi), resume(b.joueur), reason: 'partie $partie');
        expect(a.gagnant?.adverse, b.gagnant, reason: 'partie $partie');
        expect(a.aQui.adverse, b.aQui);
      }
    });

    test('A commence, B reçoit le bonus du second joueur', () {
      final vueB = rejouerDuel(
        moteur,
        catalogue,
        donnees(RoleDuel.b, catalogue, const []),
      );
      expect(vueB.etat.aQui, Camp.ordi);
      expect(vueB.etat.joueur.ajustementBudget, ReglesCombat.bonusSecondJoueur);
    });

    test('un abandon donne la victoire désignée par le serveur', () {
      final d = donnees(RoleDuel.b, catalogue, const []);
      final fini = DonneesDuel(
        id: d.id,
        moi: d.moi,
        adversaire: d.adversaire,
        graine: d.graine,
        deckA: d.deckA,
        deckB: d.deckB,
        actions: d.actions,
        statut: StatutDuel.fini,
        aQui: RoleDuel.a,
        gagnant: RoleDuel.b,
        abandon: true,
      );
      expect(rejouerDuel(moteur, catalogue, fini).etat.gagnant, Camp.joueur);
    });
  });

  group('duel entre deux téléphones', () {
    late FauxDuels serveur;

    Future<ProviderContainer> telephone(RoleDuel role) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final conteneur = ProviderContainer(
        overrides: [
          preferencesProvider.overrideWithValue(prefs),
          aleaProvider.overrideWithValue(Random(role.index + 10)),
          catalogueProvider.overrideWith((ref) async => catalogue),
          duelServiceProvider.overrideWithValue(serveur.pour(role)),
          delaiDuelProvider.overrideWithValue(const Duration(hours: 1)),
        ],
      );
      addTearDown(conteneur.dispose);
      await conteneur.read(catalogueProvider.future);
      return conteneur;
    }

    Future<VueCombat> ouvrir(ProviderContainer c, String id) async {
      final sub = c.listen(partieDuelProvider(id), (_, _) {});
      await c.listen(duelProvider(id).future, (_, _) {}).read();
      return sub.read()!;
    }

    test('A pose une carte et finit son tour ; B la voit et joue', () async {
      serveur = FauxDuels();
      final ids = [for (final c in catalogue.cartes) c.id];
      final a = await telephone(RoleDuel.a);
      final b = await telephone(RoleDuel.b);
      final id = await serveur
          .pour(RoleDuel.a)
          .defier('b', ids.take(20).toList());
      await serveur.pour(RoleDuel.b).repondreDuel(id, ids.skip(40).toList());

      // Côté B : ce n'est pas son tour.
      expect((await ouvrir(b, id)).aMoi, isFalse);

      // Côté A : il pose sa carte la moins chère puis finit son tour.
      var vueA = await ouvrir(a, id);
      expect(vueA.aMoi, isTrue);
      expect(vueA.adversaire, 'Zoé');
      final notifierA = a.read(partieDuelProvider(id).notifier);
      final i = List.generate(
        vueA.jeu.joueur.main.length,
        (i) => i,
      ).firstWhere((i) => notifierA.moteur.peutPoser(vueA.jeu, Camp.joueur, i));
      final posee = vueA.jeu.joueur.main[i];
      notifierA.poser(i);
      vueA = a.read(partieDuelProvider(id))!;
      expect(vueA.jeu.joueur.terrain.single.carte.id, posee.id);
      notifierA.finirTour();
      await pumpEventQueue();
      expect(serveur.duels[id]!['actions'], hasLength(2));
      expect(serveur.duels[id]!['a_qui'], 'b');
      expect(a.read(partieDuelProvider(id))!.aMoi, isFalse);

      // Côté B : après relecture, la carte de A est en face et c'est à lui.
      await b.read(duelProvider(id).notifier).recharger();
      final vueB = b.read(partieDuelProvider(id))!;
      expect(vueB.aMoi, isTrue);
      expect(vueB.jeu.ordi.terrain.single.carte.id, posee.id);
      expect(
        vueB.jeu.joueur.budget,
        ReglesCombat.budgetDuTour(1) + ReglesCombat.bonusSecondJoueur,
      );
    });

    test('sans réseau, le tour attend et peut être renvoyé', () async {
      serveur = FauxDuels();
      final ids = [for (final c in catalogue.cartes) c.id];
      final id = await serveur
          .pour(RoleDuel.a)
          .defier('b', ids.take(20).toList());
      await serveur.pour(RoleDuel.b).repondreDuel(id, ids.skip(40).toList());
      final service = _Coupable(serveur.pour(RoleDuel.a));
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final a = ProviderContainer(
        overrides: [
          preferencesProvider.overrideWithValue(prefs),
          catalogueProvider.overrideWith((ref) async => catalogue),
          duelServiceProvider.overrideWithValue(service),
          delaiDuelProvider.overrideWithValue(const Duration(hours: 1)),
        ],
      );
      addTearDown(a.dispose);
      await a.read(catalogueProvider.future);
      await ouvrir(a, id);
      service.coupe = true;
      a.read(partieDuelProvider(id).notifier).finirTour();
      await pumpEventQueue();
      expect(a.read(partieDuelProvider(id))!.envoiEchoue, isTrue);
      expect(serveur.duels[id]!['actions'], isEmpty);

      service.coupe = false;
      await a.read(partieDuelProvider(id).notifier).reessayer();
      expect(serveur.duels[id]!['actions'], hasLength(1));
      expect(a.read(partieDuelProvider(id))!.envoiEchoue, isFalse);
    });
  });
}

/// Service dont on peut couper le réseau.
final class _Coupable implements DuelService {
  _Coupable(this._vrai);

  final DuelService _vrai;
  bool coupe = false;

  Future<T> _si<T>(Future<T> Function() f) =>
      coupe ? throw const CompteException(ErreurCompte.horsLigne) : f();

  @override
  Future<String> defier(String amiId, List<String> deck) =>
      _si(() => _vrai.defier(amiId, deck));

  @override
  Future<void> repondreDuel(String id, List<String>? deck) =>
      _si(() => _vrai.repondreDuel(id, deck));

  @override
  Future<void> jouerTour(
    String id, {
    required int deja,
    required List<Map<String, Object>> actions,
    RoleDuel? gagnant,
  }) => _si(
    () => _vrai.jouerTour(id, deja: deja, actions: actions, gagnant: gagnant),
  );

  @override
  Future<void> quitterDuel(String id) => _si(() => _vrai.quitterDuel(id));

  @override
  Future<List<ResumeDuel>> duels() => _si(_vrai.duels);

  @override
  Future<DonneesDuel> duel(String id) => _si(() => _vrai.duel(id));
}
