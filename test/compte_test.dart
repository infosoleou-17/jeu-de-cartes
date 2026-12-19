import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jeu_de_cartes/data/donnees_providers.dart';
import 'package:jeu_de_cartes/data/en_ligne/compte_service.dart';
import 'package:jeu_de_cartes/data/modeles/collection.dart';
import 'package:jeu_de_cartes/features/collection/collection_notifier.dart';
import 'package:jeu_de_cartes/features/compte/compte_notifier.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'combat_test.dart' show lireCatalogue;

/// Faux serveur en mémoire, qui suit les mêmes règles que le vrai.
class FauxServeur {
  final Map<String, Profil> profils = {};
  final Map<String, Collection> collections = {};
  final Map<String, String> codesSauvegarde = {};
  final Set<(String, String)> amities = {};
  var _suivant = 0;

  Profil nouveau(String pseudo) {
    _suivant++;
    final p = Profil(
      id: 'p$_suivant',
      pseudo: pseudo,
      codeAmi: 'BAKO-000$_suivant',
    );
    profils[p.id] = p;
    collections[p.id] = const Collection();
    return p;
  }
}

/// Un appareil, connecté au faux serveur.
class FauxCompte implements CompteService {
  FauxCompte(this.serveur);

  final FauxServeur serveur;
  String? moi;
  bool horsLigne = false;

  void _verifier() {
    if (horsLigne) throw const CompteException(ErreurCompte.horsLigne);
  }

  @override
  Future<Profil?> profilActuel() async =>
      moi == null ? null : serveur.profils[moi];

  @override
  Future<Profil> creer(String pseudo) async {
    _verifier();
    if (moi != null) throw const CompteException(ErreurCompte.dejaCree);
    final p = serveur.nouveau(pseudo);
    moi = p.id;
    return p;
  }

  @override
  Future<String> genererCodeSauvegarde() async {
    _verifier();
    final code = 'CODE-${moi!}'.toUpperCase();
    serveur.codesSauvegarde[code] = moi!;
    return code;
  }

  @override
  Future<Profil> restaurer(String code) async {
    _verifier();
    final id = serveur.codesSauvegarde[code.toUpperCase()];
    if (id == null) throw const CompteException(ErreurCompte.codeInconnu);
    moi = id;
    return serveur.profils[id]!;
  }

  @override
  Future<Ami> ajouterAmi(String codeAmi) async {
    _verifier();
    final ami = serveur.profils.values
        .where((p) => p.codeAmi == codeAmi.toUpperCase())
        .firstOrNull;
    if (ami == null) throw const CompteException(ErreurCompte.codeInconnu);
    if (ami.id == moi) throw const CompteException(ErreurCompte.propreCode);
    serveur.amities.add((moi!, ami.id));
    return Ami(id: ami.id, pseudo: ami.pseudo, codeAmi: ami.codeAmi, cartes: 0);
  }

  @override
  Future<List<Ami>> amis() async => [
    for (final (a, b) in serveur.amities)
      if (a == moi || b == moi)
        () {
          final p = serveur.profils[a == moi ? b : a]!;
          return Ami(
            id: p.id,
            pseudo: p.pseudo,
            codeAmi: p.codeAmi,
            cartes: serveur.collections[p.id]!.exemplaires.length,
          );
        }(),
  ];

  @override
  Future<void> retirerAmi(String id) async =>
      serveur.amities.removeWhere((x) => {x.$1, x.$2}.containsAll({moi, id}));

  @override
  Future<void> supprimerCompte() async {
    _verifier();
    serveur.profils.remove(moi);
    serveur.collections.remove(moi);
    serveur.amities.removeWhere((x) => x.$1 == moi || x.$2 == moi);
    moi = null;
  }

  @override
  Future<Collection?> lireCollection() async => serveur.collections[moi];

  @override
  Future<void> ecrireCollection(Collection collection) async {
    _verifier();
    if (moi != null) serveur.collections[moi!] = collection;
  }
}

void main() {
  final catalogue = lireCatalogue();

  group('fusion de collections', () {
    test("on garde le plus grand nombre d'exemplaires de chaque carte", () {
      const ici = Collection(
        exemplaires: {'secu-01': 2, 'sante-01': 1},
        jourBoosters: '2026-12-18',
        boostersOuverts: 2,
        actuVues: {'secu-04': '2026-12-18'},
      );
      const ailleurs = Collection(
        exemplaires: {'secu-01': 1, 'travail-02': 3},
        jourBoosters: '2026-12-17',
        actuVues: {'secu-04': '2026-01-01', 'sante-04': '2026-12-18'},
      );
      final fusion = ici.fusionnee(ailleurs);
      expect(fusion.exemplaires, {
        'secu-01': 2,
        'sante-01': 1,
        'travail-02': 3,
      });
      // Le compteur de boosters du jour reste celui de cet appareil.
      expect(fusion.jourBoosters, '2026-12-18');
      expect(fusion.boostersOuverts, 2);
      expect(fusion.actuVues, {
        'secu-04': '2026-12-18',
        'sante-04': '2026-12-18',
      });
      // Fusionner ne retire jamais rien, dans un sens comme dans l'autre.
      expect(ailleurs.fusionnee(ici).exemplaires, fusion.exemplaires);
    });
  });

  group('compte en ligne', () {
    late FauxServeur serveur;

    Future<ProviderContainer> appareil(FauxCompte compte) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final conteneur = ProviderContainer(
        overrides: [
          preferencesProvider.overrideWithValue(prefs),
          catalogueProvider.overrideWith((ref) async => catalogue),
          compteServiceProvider.overrideWithValue(compte),
          delaiSynchroProvider.overrideWithValue(Duration.zero),
        ],
      );
      addTearDown(conteneur.dispose);
      conteneur.listen(compteProvider, (_, _) {});
      await pumpEventQueue();
      return conteneur;
    }

    setUp(() => serveur = FauxServeur());

    test('sans compte, le jeu marche et rien ne part au serveur', () async {
      final c = await appareil(FauxCompte(serveur));
      expect(c.read(compteProvider).chargement, isFalse);
      expect(c.read(compteProvider).connecte, isFalse);
      c.read(collectionProvider.notifier).ajouter(catalogue.cartes.first);
      await pumpEventQueue();
      expect(serveur.collections, isEmpty);
    });

    test('pseudo invalide refusé sans appeler le serveur', () async {
      final c = await appareil(FauxCompte(serveur));
      final notifier = c.read(compteProvider.notifier);
      for (final mauvais in ['ab', 'avec espace', 'x' * 17, 'é@!']) {
        expect(await notifier.creer(mauvais), ErreurCompte.pseudoInvalide);
      }
      expect(serveur.profils, isEmpty);
      expect(await notifier.creer(' Zoé_42 '), isNull);
      expect(c.read(compteProvider).profil?.pseudo, 'Zoé_42');
    });

    test(
      'créer un compte envoie la collection, puis chaque nouvelle carte',
      () async {
        final c = await appareil(FauxCompte(serveur));
        final collection = c.read(collectionProvider.notifier)
          ..ajouter(catalogue.cartes[0]);
        await c.read(compteProvider.notifier).creer('Zoe');
        final id = c.read(compteProvider).profil!.id;
        expect(serveur.collections[id]!.nombre(catalogue.cartes[0].id), 1);

        collection.ajouter(catalogue.cartes[1]);
        await pumpEventQueue();
        expect(serveur.collections[id]!.nombre(catalogue.cartes[1].id), 1);
      },
    );

    test(
      'nouveau téléphone : le code de sauvegarde ramène compte et cartes',
      () async {
        final ancien = FauxCompte(serveur);
        final a = await appareil(ancien);
        a.read(collectionProvider.notifier).ajouter(catalogue.cartes[0]);
        await a.read(compteProvider.notifier).creer('Zoe');
        await a.read(compteProvider.notifier).genererCodeSauvegarde();
        final code = a.read(compteProvider).codeSauvegarde!;

        // Sur le nouveau téléphone, une carte a déjà été gagnée sans compte.
        final b = await appareil(FauxCompte(serveur));
        b.read(collectionProvider.notifier).ajouter(catalogue.cartes[5]);
        expect(
          await b.read(compteProvider.notifier).restaurer('mauvais'),
          ErreurCompte.codeInconnu,
        );
        expect(
          await b.read(compteProvider.notifier).restaurer(code.toLowerCase()),
          isNull,
        );
        expect(b.read(compteProvider).profil?.pseudo, 'Zoe');
        final cartes = b.read(collectionProvider);
        expect(cartes.possede(catalogue.cartes[0].id), isTrue);
        expect(cartes.possede(catalogue.cartes[5].id), isTrue);
        // Le serveur a reçu les cartes des deux téléphones.
        final id = b.read(compteProvider).profil!.id;
        expect(serveur.collections[id]!.exemplaires, hasLength(2));
      },
    );

    test('amis : ajouter par code, erreurs claires, retirer', () async {
      final zoe = await appareil(FauxCompte(serveur));
      await zoe.read(compteProvider.notifier).creer('Zoe');
      final codeZoe = zoe.read(compteProvider).profil!.codeAmi;

      final max = await appareil(FauxCompte(serveur));
      final notifier = max.read(compteProvider.notifier);
      await notifier.creer('Max');
      expect(await notifier.ajouterAmi('ZZZZ-9999'), ErreurCompte.codeInconnu);
      expect(
        await notifier.ajouterAmi(max.read(compteProvider).profil!.codeAmi),
        ErreurCompte.propreCode,
      );
      expect(await notifier.ajouterAmi(codeZoe.toLowerCase()), isNull);
      expect(max.read(compteProvider).amis.single.pseudo, 'Zoe');

      await zoe.read(compteProvider.notifier).rafraichir();
      expect(zoe.read(compteProvider).amis.single.pseudo, 'Max');

      final idZoe = zoe.read(compteProvider).profil!.id;
      await notifier.retirerAmi(idZoe);
      expect(max.read(compteProvider).amis, isEmpty);
    });

    test('hors ligne : erreur claire, et le jeu continue', () async {
      final compte = FauxCompte(serveur)..horsLigne = true;
      final c = await appareil(compte);
      expect(
        await c.read(compteProvider.notifier).creer('Zoe'),
        ErreurCompte.horsLigne,
      );
      expect(c.read(compteProvider).occupe, isFalse);
      c.read(collectionProvider.notifier).ajouter(catalogue.cartes.first);
      expect(c.read(collectionProvider).exemplaires, hasLength(1));
    });

    test(
      'supprimer le compte efface le serveur mais garde les cartes',
      () async {
        final c = await appareil(FauxCompte(serveur));
        c.read(collectionProvider.notifier).ajouter(catalogue.cartes.first);
        await c.read(compteProvider.notifier).creer('Zoe');
        expect(await c.read(compteProvider.notifier).supprimer(), isNull);
        expect(c.read(compteProvider).connecte, isFalse);
        expect(serveur.profils, isEmpty);
        expect(serveur.collections, isEmpty);
        expect(c.read(collectionProvider).exemplaires, hasLength(1));
      },
    );
  });
}
