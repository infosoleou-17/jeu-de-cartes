import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:jeu_de_cartes/data/donnees_providers.dart';
import 'package:jeu_de_cartes/data/en_ligne/compte_service.dart';
import 'package:jeu_de_cartes/data/en_ligne/duel_service.dart';
import 'package:jeu_de_cartes/data/modeles/carte.dart';
import 'package:jeu_de_cartes/features/combat/combat_screen.dart';
import 'package:jeu_de_cartes/features/compte/compte_notifier.dart';
import 'package:jeu_de_cartes/features/compte/compte_screen.dart';
import 'package:jeu_de_cartes/features/duel/duel_notifier.dart';
import 'package:jeu_de_cartes/l10n/l10n.dart';
import 'package:jeu_de_cartes/routing/routes.dart';
import 'package:jeu_de_cartes/theme/couleurs.dart';
import 'package:jeu_de_cartes/widgets/etats.dart';
import 'package:material_ui/material_ui.dart';

/// Un duel contre un ami : chacun joue son tour quand il veut.
class DuelScreen extends ConsumerWidget {
  const DuelScreen({required this.id, super.key});

  final String id;

  void _retour(BuildContext context) =>
      context.canPop() ? context.pop() : context.go(Routes.compte);

  Future<void> _abandonner(
    BuildContext context,
    WidgetRef ref,
    DonneesDuel duel,
  ) async {
    final l10n = context.l10n;
    final oui = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: Couleurs.papier,
        shape: const RoundedRectangleBorder(
          side: BorderSide(width: 3),
          borderRadius: BorderRadius.all(Radius.circular(Fanzine.rayon)),
        ),
        content: Text(
          l10n.duelAbandonnerQuestion(duel.adversaire),
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
        ),
        actions: [
          TextButton(
            style: TextButton.styleFrom(foregroundColor: Couleurs.encre),
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.duelContinuer),
          ),
          TextButton(
            style: TextButton.styleFrom(foregroundColor: Couleurs.rouge),
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(
              l10n.duelAbandonner,
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
          ),
        ],
      ),
    );
    if (oui != true) return;
    final erreur = await ref.read(compteProvider.notifier).quitterDuel(id);
    if (!context.mounted) return;
    if (erreur != null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(texteErreur(l10n, erreur))));
    }
    await ref.read(duelProvider(id).notifier).recharger();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final catalogue = ref.watch(catalogueProvider).value;
    final duel = ref.watch(duelProvider(id));
    final donnees = duel.value;
    final enCours = donnees?.statut == StatutDuel.enCours;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          donnees == null
              ? l10n.duelsTitre.toUpperCase()
              : l10n.duelTitre(donnees.adversaire).toUpperCase(),
        ),
        leading: IconButton(
          tooltip: l10n.combatFermer,
          icon: const Icon(Icons.close, size: 30),
          onPressed: () => _retour(context),
        ),
        actions: [
          if (catalogue != null && donnees != null)
            IconButton(
              tooltip: l10n.combatRegles,
              icon: const Icon(Icons.help_outline, size: 30),
              onPressed: () => montrerRegles(
                context,
                catalogue,
                adversaire: donnees.adversaire,
              ),
            ),
          if (donnees != null && enCours)
            IconButton(
              tooltip: l10n.duelAbandonner,
              icon: const Icon(Icons.flag_outlined, size: 28),
              onPressed: () => _abandonner(context, ref, donnees),
            ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: switch ((duel, catalogue)) {
          (AsyncData(value: final d), final Catalogue c) => _Contenu(
            duel: d,
            catalogue: c,
            onRetour: () => _retour(context),
          ),
          (AsyncError(:final error), _) => EcranMessage(
            message: error is CompteException
                ? texteErreur(l10n, error.erreur)
                : l10n.erreurChargement,
            libelleBouton: l10n.reessayer,
            onBouton: () => ref.invalidate(duelProvider(id)),
          ),
          _ => const EcranChargement(),
        },
      ),
    );
  }
}

class _Contenu extends ConsumerWidget {
  const _Contenu({
    required this.duel,
    required this.catalogue,
    required this.onRetour,
  });

  final DonneesDuel duel;
  final Catalogue catalogue;
  final VoidCallback onRetour;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final d = duel;
    switch (d.statut) {
      case StatutDuel.propose:
        return EcranMessage(
          message: d.moi == RoleDuel.a
              ? l10n.duelAttenteAccord(d.adversaire)
              : l10n.duelDefiRecu(d.adversaire),
          libelleBouton: l10n.duelRetour,
          onBouton: onRetour,
        );
      case StatutDuel.refuse || StatutDuel.annule:
        return EcranMessage(
          message: l10n.duelFerme,
          libelleBouton: l10n.duelRetour,
          onBouton: onRetour,
        );
      case StatutDuel.enCours || StatutDuel.fini:
        final fournisseur = partieDuelProvider(d.id);
        ref.watch(fournisseur);
        if (ref.read(fournisseur.notifier).desynchro) {
          return EcranMessage(
            message: l10n.duelDesynchro,
            libelleBouton: l10n.duelRetour,
            onBouton: onRetour,
          );
        }
        return PlateauCombat(
          catalogue: catalogue,
          fournisseur: fournisseur,
          onQuitter: onRetour,
          libelleQuitter: l10n.duelRetour,
          texteFin: d.abandon
              ? l10n.duelAbandonFin(
                  d.gagnant == d.moi ? 'oui' : 'non',
                  d.adversaire,
                )
              : null,
        );
    }
  }
}
