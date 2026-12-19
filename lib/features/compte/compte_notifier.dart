import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:jeu_de_cartes/data/donnees_providers.dart';
import 'package:jeu_de_cartes/data/en_ligne/compte_service.dart';
import 'package:jeu_de_cartes/data/en_ligne/duel_service.dart';
import 'package:jeu_de_cartes/data/modeles/collection.dart';
import 'package:jeu_de_cartes/features/booster/booster_notifier.dart';
import 'package:jeu_de_cartes/features/collection/collection_notifier.dart';
import 'package:jeu_de_cartes/features/combat/moteur/deck.dart';

/// Pause entre un changement de collection et son envoi au serveur, pour
/// regrouper plusieurs changements rapprochés. Zéro dans les tests.
final delaiSynchroProvider = Provider<Duration>(
  (ref) => const Duration(seconds: 2),
);

/// Ce que l'écran « Mon compte » affiche.
@immutable
final class EtatCompte {
  const EtatCompte({
    this.chargement = true,
    this.occupe = false,
    this.profil,
    this.amis = const [],
    this.echanges = const [],
    this.duels = const [],
    this.codeSauvegarde,
  });

  /// Lecture du profil au démarrage en cours.
  final bool chargement;

  /// Une action est en cours (bouton à désactiver).
  final bool occupe;
  final Profil? profil;
  final List<Ami> amis;

  /// Échanges en attente et derniers échanges terminés.
  final List<Echange> echanges;

  /// Duels ouverts et derniers duels terminés.
  final List<ResumeDuel> duels;

  /// Ce qui attend le joueur : échanges reçus, défis reçus, tours à jouer.
  int get aRepondre =>
      echanges.where((e) => e.recu && e.enAttente).length +
      duels.where((d) => d.monTour).length;

  /// Code de sauvegarde tout juste créé, montré une seule fois.
  final String? codeSauvegarde;

  bool get connecte => profil != null;

  EtatCompte copier({
    bool? chargement,
    bool? occupe,
    Profil? profil,
    bool sansProfil = false,
    List<Ami>? amis,
    List<Echange>? echanges,
    List<ResumeDuel>? duels,
    String? codeSauvegarde,
    bool sansCode = false,
  }) => EtatCompte(
    chargement: chargement ?? this.chargement,
    occupe: occupe ?? this.occupe,
    profil: sansProfil ? null : profil ?? this.profil,
    amis: amis ?? this.amis,
    echanges: echanges ?? this.echanges,
    duels: duels ?? this.duels,
    codeSauvegarde: sansCode ? null : codeSauvegarde ?? this.codeSauvegarde,
  );
}

/// Le compte en ligne, facultatif : sans lui, tout le jeu marche quand même.
final compteProvider = NotifierProvider<CompteNotifier, EtatCompte>(
  CompteNotifier.new,
);

class CompteNotifier extends Notifier<EtatCompte> {
  Timer? _envoi;

  CompteService get _service => ref.read(compteServiceProvider);

  DuelService get _duels => ref.read(duelServiceProvider);

  @override
  EtatCompte build() {
    // Chaque changement de collection part au serveur, si on a un compte.
    ref
      ..listen<Collection>(collectionProvider, (_, _) => _programmerEnvoi())
      ..onDispose(() => _envoi?.cancel());
    unawaited(Future.microtask(_charger));
    return const EtatCompte();
  }

  Future<void> _charger() async {
    try {
      final profil = await _service.profilActuel();
      if (!ref.mounted) return;
      if (profil == null) {
        state = state.copier(chargement: false);
        return;
      }
      state = state.copier(chargement: false, profil: profil);
      await _synchroniser();
      await _rafraichirAmis();
      await _rafraichirEchanges();
      await _rafraichirDuels();
    } on CompteException {
      if (ref.mounted) state = state.copier(chargement: false);
    }
  }

  /// Envoie la collection de l'appareil ; le serveur la fusionne avec la
  /// sienne et renvoie le résultat (échanges acceptés compris), qu'on
  /// fusionne à son tour ici.
  Future<void> _synchroniser() async {
    final fusion = await _service.enregistrerCollection(
      ref.read(collectionProvider),
    );
    if (fusion != null && ref.mounted) {
      ref.read(collectionProvider.notifier).fusionnerAvec(fusion);
    }
  }

  Future<void> _rafraichirEchanges() async {
    final echanges = await _service.echanges();
    if (ref.mounted) {
      state = state.copier(echanges: List.unmodifiable(echanges));
    }
  }

  Future<void> _rafraichirDuels() async {
    final duels = await _duels.duels();
    if (ref.mounted) state = state.copier(duels: List.unmodifiable(duels));
  }

  /// Deck de 20 cartes tiré de la collection, pour un duel.
  Future<List<String>> _deck() async {
    final catalogue = await ref.read(catalogueProvider.future);
    final deck = deckDuJoueur(
      catalogue,
      ref.read(collectionProvider),
      ref.read(aleaProvider),
    );
    return [for (final carte in deck.cartes) carte.id];
  }

  Future<void> _rafraichirAmis() async {
    final amis = await _service.amis();
    if (ref.mounted) state = state.copier(amis: List.unmodifiable(amis));
  }

  void _programmerEnvoi() {
    if (!state.connecte) return;
    _envoi?.cancel();
    _envoi = Timer(ref.read(delaiSynchroProvider), () {
      // Hors ligne : on renverra au prochain changement.
      unawaited(_synchroniser().catchError((Object _) {}));
    });
  }

  /// Exécute une action du joueur. Renvoie l'erreur à afficher, ou null.
  Future<ErreurCompte?> _action(Future<void> Function() action) async {
    if (state.occupe) return null;
    state = state.copier(occupe: true);
    try {
      await action();
      return null;
    } on CompteException catch (e) {
      return e.erreur;
    } finally {
      if (ref.mounted) state = state.copier(occupe: false);
    }
  }

  /// Crée un compte avec ce pseudo et y envoie la collection de l'appareil.
  Future<ErreurCompte?> creer(String pseudo) {
    final propre = pseudo.trim();
    if (!reglePseudo.hasMatch(propre)) {
      return Future.syncValue(ErreurCompte.pseudoInvalide);
    }
    return _action(() async {
      final profil = await _service.creer(propre);
      state = state.copier(profil: profil);
      await _synchroniser();
    });
  }

  /// Retrouve un compte grâce au code de sauvegarde : ses cartes s'ajoutent à
  /// celles de l'appareil.
  Future<ErreurCompte?> restaurer(String code) => _action(() async {
    final profil = await _service.restaurer(code.trim());
    state = state.copier(profil: profil);
    await _synchroniser();
    await _rafraichirAmis();
    await _rafraichirEchanges();
  });

  Future<ErreurCompte?> genererCodeSauvegarde() => _action(() async {
    final code = await _service.genererCodeSauvegarde();
    state = state.copier(codeSauvegarde: code);
  });

  /// Le joueur a noté son code : on ne l'affiche plus.
  void masquerCodeSauvegarde() => state = state.copier(sansCode: true);

  Future<ErreurCompte?> ajouterAmi(String codeAmi) => _action(() async {
    await _service.ajouterAmi(codeAmi.trim());
    await _rafraichirAmis();
  });

  Future<ErreurCompte?> retirerAmi(String id) => _action(() async {
    await _service.retirerAmi(id);
    await _rafraichirAmis();
  });

  /// Relit amis, échanges et collection (après un échange accepté par
  /// l'ami, par exemple).
  Future<ErreurCompte?> rafraichir() => _action(() async {
    await _synchroniser();
    await _rafraichirAmis();
    await _rafraichirEchanges();
    await _rafraichirDuels();
  });

  /// Relit seulement la liste des duels (au retour d'un duel).
  Future<void> rafraichirDuels() async {
    if (!state.connecte) return;
    try {
      await _rafraichirDuels();
    } on CompteException {
      // Hors ligne : la liste se mettra à jour plus tard.
    }
  }

  /// Défie un ami avec un deck tiré de la collection.
  Future<ErreurCompte?> defier(String amiId) => _action(() async {
    await _duels.defier(amiId, await _deck());
    await _rafraichirDuels();
  });

  /// Accepte un défi reçu (avec un deck tiré de la collection).
  Future<ErreurCompte?> accepterDuel(String id) => _action(() async {
    await _duels.repondreDuel(id, await _deck());
    await _rafraichirDuels();
  });

  /// Refuse un défi reçu, annule un défi envoyé ou abandonne une partie.
  Future<ErreurCompte?> quitterDuel(String id) => _action(() async {
    await _duels.quitterDuel(id);
    await _rafraichirDuels();
  });

  /// Doubles d'un ami, pour lui proposer un échange.
  Future<Map<String, int>> doublesDe(String amiId) => _service.doublesDe(amiId);

  Future<ErreurCompte?> proposerEchange({
    required String amiId,
    required String carteDonnee,
    required String carteDemandee,
  }) => _action(() async {
    // Le serveur doit connaître nos doubles avant de vérifier la proposition.
    await _synchroniser();
    await _service.proposerEchange(
      amiId: amiId,
      carteDonnee: carteDonnee,
      carteDemandee: carteDemandee,
    );
    await _rafraichirEchanges();
  });

  /// Répond à un échange reçu. Renvoie l'erreur, ou null ; si l'échange
  /// n'était plus possible, l'état « impossible » apparaît dans la liste.
  Future<ErreurCompte?> repondreEchange(String id, {required bool accepter}) =>
      _action(() async {
        await _synchroniser();
        await _service.repondreEchange(id, accepter: accepter);
        await _synchroniser();
        await _rafraichirEchanges();
      });

  Future<ErreurCompte?> annulerEchange(String id) => _action(() async {
    await _service.annulerEchange(id);
    await _rafraichirEchanges();
  });

  /// Supprime le compte en ligne. Les cartes restent sur cet appareil.
  Future<ErreurCompte?> supprimer() => _action(() async {
    await _service.supprimerCompte();
    _envoi?.cancel();
    state = const EtatCompte(chargement: false);
  });
}
