import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jeu_de_cartes/data/donnees_providers.dart';
import 'package:jeu_de_cartes/data/modeles/carte.dart';
import 'package:jeu_de_cartes/features/booster/booster_notifier.dart';
import 'package:jeu_de_cartes/features/repas/minuteur.dart';
import 'package:jeu_de_cartes/features/repas/repas_notifier.dart';
import 'package:jeu_de_cartes/features/repas/sujet_a_table.dart';
import 'package:shared_preferences/shared_preferences.dart';

Catalogue lireCatalogue() => Catalogue.depuisJson(
  jsonDecode(File('assets/data/cartes.json').readAsStringSync())
      as Map<String, dynamic>,
);

void main() {
  final catalogue = lireCatalogue();
  Carte carte(String id) => catalogue.carte(id)!;

  group('sujet à table', () {
    test('un encadré À table devient un débat, le fait est « en gros »', () {
      final sujet = sujetPour(carte('secu-02'));
      expect(sujet.forme, FormeSujet.debat);
      expect(sujet.invite, carte('secu-02').encadre.texte);
      expect(sujet.fait, carte('secu-02').enGros);
      expect(sujet.bonneReponse, isNull);
    });

    test('cliché vs cliché et question piège sont repris tels quels', () {
      expect(sujetPour(carte('secu-04')).forme, FormeSujet.cliches);
      expect(sujetPour(carte('secu-05')).forme, FormeSujet.piege);
    });

    test('sinon, la question de la carte, avec sa réponse', () {
      final sujet = sujetPour(carte('secu-01'));
      expect(sujet.forme, FormeSujet.vraiFaux);
      expect(sujet.invite, carte('secu-01').question.texte);
      expect(sujet.bonneReponse, isFalse);
      expect(sujet.fait, carte('secu-01').question.explication);
    });

    test('le champ a_table de cartes.json passe en priorité', () {
      final json = jsonDecode(
        File('assets/data/cartes.json').readAsStringSync(),
      ) as Map<String, dynamic>;
      final brute = Map<String, dynamic>.from(
        (json['cartes'] as List<dynamic>).first as Map<String, dynamic>,
      )..['a_table'] = 'Sujet du comité';
      final sujet = sujetPour(Carte.depuisJson(brute));
      expect(sujet.forme, FormeSujet.debat);
      expect(sujet.invite, 'Sujet du comité');
    });

    test('chaque carte du jeu donne un sujet non vide', () {
      for (final c in catalogue.cartes) {
        final sujet = sujetPour(c);
        expect(sujet.invite, isNotEmpty, reason: c.id);
        expect(sujet.fait, isNotEmpty, reason: c.id);
      }
    });
  });

  group('tirage des sujets', () {
    final cartes = catalogue.cartesDe('secu');

    test('toutes les cartes passent avant de revoir la même', () {
      final alea = Random(3);
      final vues = <String>{};
      for (var i = 0; i < cartes.length; i++) {
        final c = tirerSujet(cartes, vues, alea)!;
        expect(vues.add(c.id), isTrue);
      }
      expect(vues, hasLength(cartes.length));
    });

    test('nouveau tour : jamais deux fois la même carte de suite', () {
      final tous = {for (final c in cartes) c.id};
      for (var graine = 0; graine < 100; graine++) {
        final c = tirerSujet(
          cartes,
          tous,
          Random(graine),
          derniere: 'secu-03',
        )!;
        expect(c.id, isNot('secu-03'));
      }
    });
  });

  group('partie', () {
    late ProviderContainer conteneur;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      conteneur = ProviderContainer(
        overrides: [
          preferencesProvider.overrideWithValue(prefs),
          aleaProvider.overrideWithValue(Random(11)),
          catalogueProvider.overrideWith((ref) async => catalogue),
        ],
      );
      addTearDown(conteneur.dispose);
      await conteneur.read(catalogueProvider.future);
      final abonnement = conteneur.listen(repasProvider, (_, _) {});
      addTearDown(abonnement.close);
    });

    test('réglage, sujet, joker, révélation, sujet suivant', () {
      final repas = conteneur.read(repasProvider.notifier);
      expect(conteneur.read(repasProvider).duree, dureeParDefaut);

      repas
        ..choisirDuree(const Duration(seconds: 30))
        ..commencer('secu');
      final premier = conteneur.read(repasProvider);
      expect(premier.carte, isNotNull);
      expect(premier.revele, isFalse);

      repas.joker();
      final apresJoker = conteneur.read(repasProvider);
      expect(apresJoker.carte!.id, isNot(premier.carte!.id));
      expect(apresJoker.tour, premier.tour + 1);

      repas.reveler();
      expect(conteneur.read(repasProvider).revele, isTrue);

      repas.suivant();
      expect(conteneur.read(repasProvider).revele, isFalse);

      repas.changerFamille();
      final reglage = conteneur.read(repasProvider);
      expect(reglage.familleId, isNull);
      expect(reglage.duree, const Duration(seconds: 30));
    });

    test('le choix du minuteur est retenu', () {
      conteneur.read(repasProvider.notifier).choisirDuree(null);
      conteneur.invalidate(repasProvider);
      expect(conteneur.read(repasProvider).duree, isNull);
    });

    test('affichage du minuteur', () {
      expect(formatMinuteur(const Duration(seconds: 65)), '1:05');
      expect(formatMinuteur(const Duration(seconds: 9)), '0:09');
    });
  });
}
