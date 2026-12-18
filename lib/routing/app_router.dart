import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:jeu_de_cartes/features/accueil/accueil_screen.dart';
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
    ],
  );
  ref.onDispose(routeur.dispose);
  return routeur;
});
