import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:jeu_de_cartes/data/en_ligne/compte_service.dart';
import 'package:jeu_de_cartes/data/modeles/collection.dart';
import 'package:jeu_de_cartes/features/collection/collection_notifier.dart';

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
    this.codeSauvegarde,
  });

  /// Lecture du profil au démarrage en cours.
  final bool chargement;

  /// Une action est en cours (bouton à désactiver).
  final bool occupe;
  final Profil? profil;
  final List<Ami> amis;

  /// Code de sauvegarde tout juste créé, montré une seule fois.
  final String? codeSauvegarde;

  bool get connecte => profil != null;

  EtatCompte copier({
    bool? chargement,
    bool? occupe,
    Profil? profil,
    bool sansProfil = false,
    List<Ami>? amis,
    String? codeSauvegarde,
    bool sansCode = false,
  }) => EtatCompte(
    chargement: chargement ?? this.chargement,
    occupe: occupe ?? this.occupe,
    profil: sansProfil ? null : profil ?? this.profil,
    amis: amis ?? this.amis,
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
    } on CompteException {
      if (ref.mounted) state = state.copier(chargement: false);
    }
  }

  /// Fusionne la collection du serveur dans celle de l'appareil, puis renvoie
  /// le résultat au serveur.
  Future<void> _synchroniser() async {
    final distante = await _service.lireCollection();
    if (!ref.mounted) return;
    if (distante != null) {
      ref.read(collectionProvider.notifier).fusionnerAvec(distante);
    }
    await _service.ecrireCollection(ref.read(collectionProvider));
  }

  Future<void> _rafraichirAmis() async {
    final amis = await _service.amis();
    if (ref.mounted) state = state.copier(amis: List.unmodifiable(amis));
  }

  void _programmerEnvoi() {
    if (!state.connecte) return;
    _envoi?.cancel();
    _envoi = Timer(ref.read(delaiSynchroProvider), () {
      unawaited(
        _service
            .ecrireCollection(ref.read(collectionProvider))
            // Hors ligne : on renverra au prochain changement.
            .catchError((Object _) {}),
      );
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

  Future<ErreurCompte?> rafraichir() => _action(_rafraichirAmis);

  /// Supprime le compte en ligne. Les cartes restent sur cet appareil.
  Future<ErreurCompte?> supprimer() => _action(() async {
    await _service.supprimerCompte();
    _envoi?.cancel();
    state = const EtatCompte(chargement: false);
  });
}
