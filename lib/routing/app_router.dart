import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:jeu_de_cartes/features/accueil/accueil_screen.dart';
import 'package:jeu_de_cartes/features/album/album_screen.dart';
import 'package:jeu_de_cartes/features/apercu/apercu_screen.dart';
import 'package:jeu_de_cartes/features/booster/booster_screen.dart';
import 'package:jeu_de_cartes/features/carte/carte_screen.dart';
import 'package:jeu_de_cartes/features/combat/combat_screen.dart';
import 'package:jeu_de_cartes/features/compte/compte_screen.dart';
import 'package:jeu_de_cartes/features/compte/echange_screen.dart';
import 'package:jeu_de_cartes/features/duel/duel_screen.dart';
import 'package:jeu_de_cartes/features/mentions/mentions_screen.dart';
import 'package:jeu_de_cartes/features/repas/repas_screen.dart';
import 'package:jeu_de_cartes/l10n/l10n.dart';
import 'package:jeu_de_cartes/routing/routes.dart';
import 'package:jeu_de_cartes/widgets/etats.dart';
import 'package:material_ui/material_ui.dart';

/// Le routeur unique de l'appli.
final routerProvider = Provider<GoRouter>((ref) {
  final routeur = GoRouter(
    errorBuilder: (context, state) => Scaffold(
      body: SafeArea(
        child: EcranMessage(
          message: context.l10n.pageIntrouvable,
          libelleBouton: context.l10n.retourAccueil,
          onBouton: () => context.go(Routes.accueil),
        ),
      ),
    ),
    routes: [
      GoRoute(
        path: Routes.accueil,
        builder: (context, state) => const AccueilScreen(),
      ),
      GoRoute(
        path: Routes.booster,
        builder: (context, state) => const BoosterScreen(),
      ),
      GoRoute(
        path: Routes.echangeModele,
        builder: (context, state) =>
            EchangeScreen(amiId: state.pathParameters['ami']!),
      ),
      GoRoute(
        path: Routes.duelModele,
        builder: (context, state) =>
            DuelScreen(id: state.pathParameters['id']!),
      ),
      GoRoute(
        path: Routes.mentions,
        builder: (context, state) => const MentionsScreen(),
      ),
      GoRoute(
        path: Routes.compte,
        builder: (context, state) => const CompteScreen(),
      ),
      GoRoute(
        path: Routes.combat,
        builder: (context, state) => const CombatScreen(),
      ),
      GoRoute(
        path: Routes.repas,
        builder: (context, state) => const RepasScreen(),
      ),
      GoRoute(
        path: Routes.album,
        builder: (context, state) => const AlbumScreen(),
      ),
      GoRoute(
        path: Routes.carteModele,
        builder: (context, state) =>
            CarteScreen(carteId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: Routes.apercu,
        builder: (context, state) => const ApercuScreen(),
      ),
      GoRoute(
        path: Routes.apercuCarteModele,
        builder: (context, state) =>
            CarteScreen(carteId: state.pathParameters['id']!, apercu: true),
      ),
    ],
  );
  ref.onDispose(routeur.dispose);
  return routeur;
});
