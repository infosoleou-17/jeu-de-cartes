import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jeu_de_cartes/data/donnees_providers.dart';
import 'package:jeu_de_cartes/data/modeles/carte.dart';
import 'package:jeu_de_cartes/features/booster/booster_notifier.dart';
import 'package:jeu_de_cartes/features/booster/tirage.dart';
import 'package:jeu_de_cartes/features/combat/combat_notifier.dart';
import 'package:jeu_de_cartes/features/combat/moteur/etat_combat.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'combat_test.dart' show lireCatalogue;

/// Hasard truqué : `nextInt` renvoie toujours 0, donc la question rapide
/// apparaît à chaque attaque.
class _HasardQuestion implements Random {
  final Random _vrai = Random(5);

  @override
  int nextInt(int max) => 0;

  @override
  bool nextBool() => _vrai.nextBool();

  @override
  double nextDouble() => _vrai.nextDouble();
}

void main() {
  late ProviderContainer conteneur;

  Future<void> preparer(Random alea) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    conteneur = ProviderContainer(
      overrides: [
        preferencesProvider.overrideWithValue(prefs),
        aleaProvider.overrideWithValue(alea),
        delaiOrdiProvider.overrideWithValue(Duration.zero),
        catalogueProvider.overrideWith((ref) async => lireCatalogue()),
      ],
    );
    addTearDown(conteneur.dispose);
    await conteneur.read(catalogueProvider.future);
    // Garde le combat en vie pendant le test.
    conteneur.listen(combatProvider, (_, _) {});
  }

  VueCombat vue() => conteneur.read(combatProvider)!;
  CombatNotifier notifier() => conteneur.read(combatProvider.notifier);

  /// Pose la carte la moins chère de la main, si possible.
  void poserUneCarte() {
    final jeu = vue().jeu;
    final main = jeu.joueur.main;
    final i = List.generate(main.length, (i) => i).firstWhere(
      (i) => notifier().moteur.peutPoser(jeu, Camp.joueur, i),
      orElse: () => -1,
    );
    if (i >= 0) notifier().poser(i);
  }

  test('une partie démarre avec un deck complété et un message', () async {
    await preparer(Random(1));
    expect(vue().jeu.joueur.main, hasLength(ReglesCombat.mainDeDepart));
    expect(vue().pretees, ReglesCombat.tailleDeck);
    expect(vue().journal, isNotEmpty);
    expect(vue().aMoi, isTrue);
  });

  test('question rapide : bonne réponse = coup critique', () async {
    await preparer(_HasardQuestion());
    // Tour 1 : chacun pose ; l'ordi joue sans délai.
    poserUneCarte();
    notifier().finirTour();
    await pumpEventQueue(times: 50);
    expect(vue().aMoi, isTrue);
    expect(vue().jeu.ordi.terrain, isNotEmpty);

    final attaquant = vue().jeu.joueur.terrain.first;
    notifier()
      ..selectionner(attaquant.uid)
      ..choisirAttaque(0);
    if (vue().question == null) {
      notifier().viser(vue().jeu.ordi.terrain.first.uid);
    }
    final question = vue().question;
    expect(question, isNotNull);
    final bonne = switch (question!.question) {
      QuestionVraiFaux(:final reponse) => ReponseVraiFaux(reponse),
      QuestionChoix(:final reponse) => ReponseChoix(reponse),
    };
    notifier().repondre(bonne);
    expect(vue().question, isNull);
    expect(vue().critiqueReussi, isTrue);
    final attaque = vue().jeu.evenements.whereType<EvAttaque>().single;
    expect(attaque.critique, attaque.issue == Issue.touche);
  });

  test("après la fin du tour, l'ordi joue puis rend la main", () async {
    await preparer(Random(3));
    poserUneCarte();
    notifier().finirTour();
    expect(vue().ordiJoue, isTrue);
    expect(vue().aMoi, isFalse);
    await pumpEventQueue(times: 50);
    expect(vue().ordiJoue, isFalse);
    expect(vue().jeu.aQui, Camp.joueur);
    expect(vue().jeu.joueur.tours, 2);
  });

  test('rejouer relance une nouvelle partie', () async {
    await preparer(Random(4));
    poserUneCarte();
    expect(vue().jeu.joueur.terrain, hasLength(1));
    notifier().rejouer();
    expect(vue().jeu.joueur.terrain, isEmpty);
  });
}
