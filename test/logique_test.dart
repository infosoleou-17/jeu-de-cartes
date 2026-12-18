import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jeu_de_cartes/data/donnees_providers.dart';
import 'package:jeu_de_cartes/data/modeles/carte.dart';
import 'package:jeu_de_cartes/data/modeles/collection.dart';
import 'package:jeu_de_cartes/features/booster/booster_notifier.dart';
import 'package:jeu_de_cartes/features/booster/tirage.dart';
import 'package:jeu_de_cartes/features/collection/collection_notifier.dart';
import 'package:shared_preferences/shared_preferences.dart';

Catalogue lireCatalogue() => Catalogue.depuisJson(
  jsonDecode(File('assets/data/cartes.json').readAsStringSync())
      as Map<String, dynamic>,
);

void main() {
  group('cartes.json', () {
    final catalogue = lireCatalogue();

    test('se lit entièrement, Sécurité sociale en première famille', () {
      expect(catalogue.familles.first.id, 'secu');
      expect(catalogue.cartesDe('secu'), hasLength(6));
    });

    test('chaque famille a toutes ses cartes, numérotées de 1 à n', () {
      for (final famille in catalogue.familles) {
        expect(catalogue.cartesDe(famille.id).map((c) => c.numero), [
          for (var n = 1; n <= famille.nbCartes; n++) n,
        ], reason: famille.id);
      }
      for (final carte in catalogue.cartes) {
        expect(catalogue.famille(carte.famille), isNotNull, reason: carte.id);
        expect(carte.id, startsWith('${carte.famille}-'), reason: carte.id);
      }
    });

    test('identifiants uniques et liens vers une carte ou une famille', () {
      final ids = catalogue.cartes.map((c) => c.id).toList();
      expect(ids.toSet(), hasLength(ids.length));
      // Une famille pas encore rédigée peut être visée : on vérifie la forme.
      final familles = {
        ...catalogue.familles.map((f) => f.id),
        'pensions',
        'institutions',
        'democratie',
        'justice',
        'impots',
        'education',
        'defense',
        'travail',
        'europe',
        'droits',
      };
      for (final carte in catalogue.cartes) {
        for (final lien in carte.liens) {
          expect(
            catalogue.carte(lien) != null || familles.contains(lien),
            isTrue,
            reason: '${carte.id} → $lien',
          );
        }
      }
    });

    test('les montants ne se coupent pas en fin de ligne', () {
      // Espace insécable entre les milliers, devant € % ! ? : ; » et après «.
      final coupe = RegExp(r'\d (\d{3}(?!\d)|[€%])| [!?:;»]|« ');
      for (final carte in catalogue.cartes) {
        final textes = [
          carte.enGros,
          carte.encadre.texte,
          carte.question.texte,
          carte.question.explication,
        ];
        for (final texte in textes) {
          expect(
            coupe.hasMatch(texte),
            isFalse,
            reason: '${carte.id} : $texte',
          );
        }
      }
    });

    test('« En gros » tient en deux phrases', () {
      for (final carte in catalogue.cartes) {
        final phrases = RegExp(r'[.!?…](\s|$)').allMatches(carte.enGros);
        expect(phrases.length, lessThanOrEqualTo(2), reason: carte.id);
      }
    });

    test('chaque carte a une illustration présente et au moins une source', () {
      for (final carte in catalogue.cartes) {
        expect(
          File('assets/illustrations/${carte.illustration}').existsSync(),
          isTrue,
          reason: carte.id,
        );
        expect(carte.sources, isNotEmpty, reason: carte.id);
        expect(carte.stats.attaques, hasLength(2), reason: carte.id);
      }
    });

    test('chaque question à choix a une bonne réponse valide', () {
      for (final carte in catalogue.cartes) {
        if (carte.question case QuestionChoix(:final choix, :final reponse)) {
          expect(reponse, inInclusiveRange(0, choix.length - 1));
        }
      }
    });

    test('les combos visent des cartes existantes', () {
      for (final carte in catalogue.cartes) {
        if (carte.combo case final combo?) {
          expect(catalogue.carte(combo.avec), isNotNull, reason: carte.id);
        }
      }
    });
  });

  group('tirage', () {
    final cartes = lireCatalogue().cartes;

    test('3 cartes différentes par booster', () {
      for (var graine = 0; graine < 200; graine++) {
        final tirage = tirerBooster(cartes, Random(graine));
        expect(tirage, hasLength(3));
        expect(tirage.map((c) => c.id).toSet(), hasLength(3));
      }
    });

    test('les communes sortent plus souvent que les Actu', () {
      final alea = Random(42);
      final compte = <Rarete, int>{};
      for (var i = 0; i < 3000; i++) {
        final premiere = tirerBooster(cartes, alea, taille: 1).single;
        compte[premiere.rarete] = (compte[premiere.rarete] ?? 0) + 1;
      }
      // 3 communes (poids 6), 2 rares (3), 1 Actu (1) : 18/25, 6/25, 1/25.
      expect(compte[Rarete.commune]! / 3000, closeTo(18 / 25, 0.04));
      expect(compte[Rarete.actu]! / 3000, closeTo(1 / 25, 0.02));
    });

    test('pioche plus petite que le booster', () {
      expect(tirerBooster(cartes.take(2).toList(), Random(1)), hasLength(2));
      expect(tirerBooster(const [], Random(1)), isEmpty);
    });

    test('vérification des réponses', () {
      const vf = QuestionVraiFaux(texte: 'q', explication: 'e', reponse: false);
      expect(estCorrecte(vf, const ReponseVraiFaux(false)), isTrue);
      expect(estCorrecte(vf, const ReponseVraiFaux(true)), isFalse);
      expect(estCorrecte(vf, const ReponseChoix(0)), isFalse);
      const qc = QuestionChoix(
        texte: 'q',
        explication: 'e',
        choix: ['a', 'b', 'c'],
        reponse: 2,
      );
      expect(estCorrecte(qc, const ReponseChoix(2)), isTrue);
      expect(estCorrecte(qc, const ReponseChoix(0)), isFalse);
    });
  });

  group('collection et booster', () {
    late ProviderContainer conteneur;
    late DateTime maintenant;

    Future<void> preparer([Map<String, Object> valeurs = const {}]) async {
      SharedPreferences.setMockInitialValues(valeurs);
      final prefs = await SharedPreferences.getInstance();
      maintenant = DateTime(2026, 12, 18, 10);
      conteneur = ProviderContainer(
        overrides: [
          preferencesProvider.overrideWithValue(prefs),
          horlogeProvider.overrideWithValue(() => maintenant),
          aleaProvider.overrideWithValue(Random(7)),
          catalogueProvider.overrideWith((ref) async => lireCatalogue()),
        ],
      );
      addTearDown(conteneur.dispose);
      await conteneur.read(catalogueProvider.future);
    }

    test('2 boosters par jour, rendus le lendemain', () async {
      await preparer();
      final notifier = conteneur.read(collectionProvider.notifier);
      expect(conteneur.read(boostersRestantsProvider), 2);
      expect(notifier.consommerBooster(), isTrue);
      expect(notifier.consommerBooster(), isTrue);
      expect(notifier.consommerBooster(), isFalse);
      expect(conteneur.read(boostersRestantsProvider), 0);

      maintenant = DateTime(2026, 12, 19, 8);
      conteneur.invalidate(boostersRestantsProvider);
      expect(conteneur.read(boostersRestantsProvider), 2);
    });

    test('bonne réponse : la carte rejoint l’album ; mauvaise : non', () async {
      await preparer();
      final booster = conteneur.read(boosterProvider.notifier);
      // Garde le booster en vie pendant le test (il est autoDispose).
      final abonnement = conteneur.listen(boosterProvider, (_, _) {});
      addTearDown(abonnement.close);

      booster.ouvrir();
      expect(conteneur.read(boosterProvider).phase, PhaseBooster.ouverture);
      booster.finOuverture();

      final etat = conteneur.read(boosterProvider);
      final premiere = etat.carteEnCours;
      booster
        ..repondre(_bonneReponse(premiere.question))
        ..suivante();
      final deuxieme = conteneur.read(boosterProvider).carteEnCours;
      booster
        ..repondre(_mauvaiseReponse(deuxieme.question))
        ..suivante()
        ..repondre(
          _bonneReponse(conteneur.read(boosterProvider).carteEnCours.question),
        )
        ..suivante();

      final fin = conteneur.read(boosterProvider);
      expect(fin.phase, PhaseBooster.bilan);
      expect(fin.resultats, [true, false, true]);
      final collection = conteneur.read(collectionProvider);
      expect(collection.possede(premiere.id), isTrue);
      expect(collection.possede(deuxieme.id), isFalse);
      expect(conteneur.read(boostersRestantsProvider), 1);
    });

    test('la collection est sauvegardée et relue', () async {
      await preparer();
      final carte = lireCatalogue().cartes.first;
      conteneur.read(collectionProvider.notifier)
        ..ajouter(carte)
        ..ajouter(carte);
      final prefs = conteneur.read(preferencesProvider);
      final relue = Collection.depuisJson(
        jsonDecode(prefs.getString('collection.v1')!) as Map<String, dynamic>,
      );
      expect(relue.nombre(carte.id), 2);
    });

    test('une sauvegarde abîmée ne bloque pas l’appli', () async {
      await preparer({'flutter.collection.v1': '{"exemplaires": "oups"}'});
      expect(conteneur.read(collectionProvider), const Collection());
    });

    test('notification quand une carte Actu possédée change', () async {
      await preparer();
      final catalogue = lireCatalogue();
      final actu = catalogue.cartes.firstWhere((c) => c.rarete == Rarete.actu);
      final notifier = conteneur.read(collectionProvider.notifier)
        ..ajouter(actu);
      expect(
        actusModifiees(catalogue, conteneur.read(collectionProvider)),
        isEmpty,
      );

      // Le contenu de la carte est mis à jour plus tard dans cartes.json.
      final ancienne = conteneur.read(collectionProvider);
      final vieillie = ancienne.copyWith(actuVues: {actu.id: '2026-01-01'});
      expect(actusModifiees(catalogue, vieillie).single.id, actu.id);

      notifier.marquerActuVue(actu);
      expect(
        actusModifiees(catalogue, conteneur.read(collectionProvider)),
        isEmpty,
      );
    });
  });
}

ReponseJoueur _bonneReponse(QuestionCarte question) => switch (question) {
  QuestionVraiFaux(:final reponse) => ReponseVraiFaux(reponse),
  QuestionChoix(:final reponse) => ReponseChoix(reponse),
};

ReponseJoueur _mauvaiseReponse(QuestionCarte question) => switch (question) {
  QuestionVraiFaux(:final reponse) => ReponseVraiFaux(!reponse),
  QuestionChoix(:final reponse, :final choix) => ReponseChoix(
    (reponse + 1) % choix.length,
  ),
};
