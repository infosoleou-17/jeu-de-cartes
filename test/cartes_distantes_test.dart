import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jeu_de_cartes/data/donnees_providers.dart';
import 'package:jeu_de_cartes/data/en_ligne/cartes_distantes.dart';
import 'package:jeu_de_cartes/data/modeles/carte.dart';
import 'package:jeu_de_cartes/data/modeles/collection.dart';
import 'package:jeu_de_cartes/features/collection/collection_notifier.dart';
import 'package:shared_preferences/shared_preferences.dart';

Map<String, dynamic> lireJson() =>
    jsonDecode(File('assets/data/cartes.json').readAsStringSync())
        as Map<String, dynamic>;

/// La carte [id] de `cartes.json`, modifiée par [modif].
Map<String, dynamic> carteJson(
  String id,
  void Function(Map<String, dynamic>) modif,
) {
  final carte = Map<String, dynamic>.of(
    (lireJson()['cartes'] as List<dynamic>)
        .cast<Map<String, dynamic>>()
        .firstWhere((c) => c['id'] == id),
  );
  modif(carte);
  return carte;
}

final class FausseSource implements SourceCartesDistantes {
  FausseSource(this.reponse);

  List<Map<String, dynamic>> reponse;
  bool horsLigne = false;

  @override
  Future<List<Map<String, dynamic>>> cartes() async {
    if (horsLigne) throw const SocketException('pas de réseau');
    return reponse;
  }
}

void main() {
  final catalogue = Catalogue.depuisJson(lireJson());
  final actu = catalogue.cartes.firstWhere((c) => c.rarete == Rarete.actu);

  group('avecCorrections', () {
    test('remplace une carte par une version plus récente', () {
      final corrige = catalogue.avecCorrections([
        carteJson(actu.id, (c) {
          c['en_gros'] = 'Nouveau texte.';
          c['maj'] = '2030-01-01';
        }),
      ]);
      expect(corrige.carte(actu.id)!.enGros, 'Nouveau texte.');
      expect(corrige.cartes, hasLength(catalogue.cartes.length));
      expect(catalogue.carte(actu.id)!.enGros, isNot('Nouveau texte.'));
    });

    test('ignore les versions plus anciennes, inconnues ou mal formées', () {
      final corrige = catalogue.avecCorrections([
        carteJson(actu.id, (c) {
          c['en_gros'] = 'Vieux.';
          c['maj'] = '2000-01-01';
        }),
        carteJson(actu.id, (c) {
          c['id'] = 'inconnue-01';
          c['maj'] = '2030-01-01';
        }),
        carteJson(actu.id, (c) {
          c['famille'] = 'autre';
          c['maj'] = '2030-01-01';
        }),
        {'id': actu.id, 'maj': '2030-01-01'},
      ]);
      expect(corrige, same(catalogue));
    });
  });

  group('mise à jour au démarrage', () {
    late FausseSource source;
    late ProviderContainer conteneur;

    Future<void> demarrer(Map<String, Object> valeurs) async {
      SharedPreferences.setMockInitialValues(valeurs);
      final preferences = await SharedPreferences.getInstance();
      conteneur = ProviderContainer(
        overrides: [
          preferencesProvider.overrideWithValue(preferences),
          sourceCartesDistantesProvider.overrideWithValue(source),
          catalogueProvider.overrideWith(
            (ref) async =>
                catalogue.avecCorrections(cartesDistantesEnCache(ref)),
          ),
        ],
      );
      addTearDown(conteneur.dispose);
    }

    final nouvelle = carteJson(actu.id, (c) {
      c['en_gros'] = 'La loi a changé.';
      c['maj'] = '2030-01-01';
    });

    test('garde les cartes reçues et prévient le joueur qui les a', () async {
      source = FausseSource([nouvelle]);
      final collection = Collection(
        exemplaires: {actu.id: 1},
        actuVues: {actu.id: cleDeDate(actu.maj)},
      );
      await demarrer({'collection.v1': jsonEncode(collection.versJson())});
      final avant = await conteneur.read(catalogueProvider.future);
      expect(actusModifiees(avant, collection), isEmpty);

      await conteneur.read(majCartesDistantesProvider.future);
      final apres = await conteneur.read(catalogueProvider.future);
      expect(apres.carte(actu.id)!.enGros, 'La loi a changé.');
      expect(actusModifiees(apres, collection).map((c) => c.id), [actu.id]);
    });

    test('sans réseau, la dernière copie sert encore', () async {
      source = FausseSource([])..horsLigne = true;
      await demarrer({
        cleCartesDistantes: jsonEncode([nouvelle]),
      });
      await conteneur.read(majCartesDistantesProvider.future);
      final cat = await conteneur.read(catalogueProvider.future);
      expect(cat.carte(actu.id)!.enGros, 'La loi a changé.');
    });

    test('une carte retirée du serveur redevient celle de l’appli', () async {
      source = FausseSource([]);
      await demarrer({
        cleCartesDistantes: jsonEncode([nouvelle]),
      });
      await conteneur.read(majCartesDistantesProvider.future);
      final cat = await conteneur.read(catalogueProvider.future);
      expect(cat.carte(actu.id)!.enGros, actu.enGros);
    });
  });
}
