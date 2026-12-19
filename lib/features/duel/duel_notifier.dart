import 'dart:async';
import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:jeu_de_cartes/data/donnees_providers.dart';
import 'package:jeu_de_cartes/data/en_ligne/compte_service.dart';
import 'package:jeu_de_cartes/data/en_ligne/duel_service.dart';
import 'package:jeu_de_cartes/features/combat/combat_notifier.dart';
import 'package:jeu_de_cartes/features/combat/moteur/action_combat.dart';
import 'package:jeu_de_cartes/features/combat/moteur/moteur_combat.dart';
import 'package:jeu_de_cartes/features/duel/rejeu_duel.dart';

/// Pause entre deux coups d'œil au serveur pendant le tour de l'ami.
final delaiDuelProvider = Provider<Duration>(
  (ref) => const Duration(seconds: 8),
);

/// Un duel tel que le serveur le connaît, relu régulièrement tant qu'on
/// attend l'ami.
final AsyncNotifierProviderFamily<DuelNotifier, DonneesDuel, String>
duelProvider = AsyncNotifierProvider.autoDispose
    .family<DuelNotifier, DonneesDuel, String>(DuelNotifier.new);

class DuelNotifier extends AsyncNotifier<DonneesDuel> {
  DuelNotifier(this.id);

  final String id;
  Timer? _surveillance;

  DuelService get _service => ref.read(duelServiceProvider);

  @override
  Future<DonneesDuel> build() async {
    _surveillance?.cancel();
    _surveillance = Timer.periodic(ref.read(delaiDuelProvider), (_) {
      final duel = state.value;
      if (duel != null && duel.statut.ouvert && !duel.aMoi) {
        unawaited(recharger());
      }
    });
    ref.onDispose(() => _surveillance?.cancel());
    return await _service.duel(id);
  }

  /// Relit le duel sans effacer l'écran ; ne change rien s'il est identique.
  Future<void> recharger() async {
    try {
      final neuf = await _service.duel(id);
      if (!ref.mounted) return;
      final avant = state.value;
      if (avant == null ||
          neuf.actions.length != avant.actions.length ||
          neuf.statut != avant.statut ||
          neuf.deckB?.length != avant.deckB?.length) {
        state = AsyncData(neuf);
      }
    } on CompteException {
      // Hors ligne : on réessaiera au prochain coup d'œil.
    }
  }

  /// Envoie un tour. Lève [CompteException] en cas d'échec.
  Future<void> envoyer({
    required int deja,
    required List<ActionCombat> actions,
    RoleDuel? gagnant,
  }) async {
    await _service.jouerTour(
      id,
      deja: deja,
      actions: [for (final a in actions) a.versJson()],
      gagnant: gagnant,
    );
    await recharger();
  }
}

/// La partie d'un duel, sur le plateau du combat : le joueur est toujours en
/// bas (`Camp.joueur`), son ami en haut.
final NotifierProviderFamily<PartieDuelNotifier, VueCombat?, String>
partieDuelProvider = NotifierProvider.autoDispose
    .family<PartieDuelNotifier, VueCombat?, String>(PartieDuelNotifier.new);

class PartieDuelNotifier extends CombatNotifier {
  PartieDuelNotifier(this.id);

  final String id;
  DonneesDuel? _duel;

  /// Actions de ce tour, pas encore envoyées.
  final List<ActionCombat> _ceTour = [];

  /// Vrai si la partie n'a pas pu être rejouée jusqu'au bout.
  bool desynchro = false;

  @override
  VueCombat? build() {
    final catalogue = ref.watch(catalogueProvider).value;
    final duel = ref.watch(duelProvider(id)).value;
    _ceTour.clear();
    _duel = duel;
    if (catalogue == null || duel == null || duel.deckB == null) return null;
    moteur = MoteurCombat(catalogue.types);
    final rejeu = rejouerDuel(moteur, catalogue, duel);
    desynchro = rejeu.actionsValides < duel.actions.length;
    return VueCombat(
      jeu: rejeu.etat,
      pretees: 0,
      journal: rejeu.journal,
      adversaire: duel.adversaire,
      sequence: duel.actions.length,
    );
  }

  @override
  Random aleaAction() =>
      aleaDuel(_duel!.graine, _duel!.actions.length + _ceTour.length + 1);

  @override
  void apresAction(ActionCombat action) {
    _ceTour.add(action);
    final vue = state;
    if (action is FinTourAction || (vue != null && vue.jeu.termine)) {
      unawaited(reessayer());
    }
  }

  /// Envoie le tour joué. Sans réseau, le bouton « Réessayer » apparaît.
  @override
  Future<void> reessayer() async {
    final duel = _duel;
    final vue = state;
    if (duel == null || vue == null || _ceTour.isEmpty) return;
    state = vue.copier(ordiJoue: true, envoiEchoue: false);
    final gagnant = vue.jeu.gagnant;
    try {
      await ref
          .read(duelProvider(id).notifier)
          .envoyer(
            deja: duel.actions.length,
            actions: List.of(_ceTour),
            gagnant: gagnant == null ? null : roleDe(gagnant, duel.moi),
          );
    } on CompteException catch (e) {
      if (!ref.mounted) return;
      if (e.erreur == ErreurCompte.horsLigne) {
        if (state case final actuelle?) {
          state = actuelle.copier(ordiJoue: false, envoiEchoue: true);
        }
      } else {
        // L'ami a joué entre-temps, ou le duel est fini : on recharge.
        ref.invalidate(duelProvider(id));
      }
    }
  }

  /// Pas de « Rejouer » en duel.
  @override
  void rejouer() {}
}
