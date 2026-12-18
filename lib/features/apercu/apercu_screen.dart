import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:jeu_de_cartes/data/donnees_providers.dart';
import 'package:jeu_de_cartes/data/modeles/carte.dart';
import 'package:jeu_de_cartes/l10n/l10n.dart';
import 'package:jeu_de_cartes/routing/routes.dart';
import 'package:jeu_de_cartes/theme/app_theme.dart';
import 'package:jeu_de_cartes/theme/couleurs.dart';
import 'package:jeu_de_cartes/widgets/carte/mini_carte.dart';
import 'package:jeu_de_cartes/widgets/etats.dart';
import 'package:jeu_de_cartes/widgets/fanzine.dart';
import 'package:material_ui/material_ui.dart';

/// Toutes les cartes encore en brouillon, consultables sans les avoir
/// gagnées : pour la relecture par le comité.
class ApercuScreen extends ConsumerWidget {
  const ApercuScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final catalogue = ref.watch(catalogueProvider);
    return Scaffold(
      appBar: AppBar(title: Text(context.l10n.apercuTitre.toUpperCase())),
      body: SafeArea(
        top: false,
        child: switch (catalogue) {
          AsyncData(:final value) => _Liste(catalogue: value),
          AsyncError() => EcranErreur(
            onReessayer: () => ref.invalidate(catalogueProvider),
          ),
          _ => const EcranChargement(),
        },
      ),
    );
  }
}

class _Liste extends StatelessWidget {
  const _Liste({required this.catalogue});

  final Catalogue catalogue;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final familles = [
      for (final famille in catalogue.familles)
        if (catalogue.cartesDe(famille.id).any((c) => c.brouillon)) famille,
    ];
    if (familles.isEmpty) {
      return EcranMessage(
        message: l10n.apercuVide,
        libelleBouton: l10n.retourAccueil,
        onBouton: () => context.go(Routes.accueil),
      );
    }
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
      child: LargeurMobile(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              l10n.apercuIntro,
              style: Theme.of(context).textTheme.bodyLarge,
            ),
            const SizedBox(height: 24),
            for (final famille in familles)
              _Famille(
                famille: famille,
                cartes: [
                  for (final c in catalogue.cartesDe(famille.id))
                    if (c.brouillon) c,
                ],
              ),
          ],
        ),
      ),
    );
  }
}

class _Famille extends StatelessWidget {
  const _Famille({required this.famille, required this.cartes});

  final Famille famille;
  final List<Carte> cartes;

  @override
  Widget build(BuildContext context) {
    final teinte = Color(famille.couleur);
    return Padding(
      padding: const EdgeInsets.only(bottom: 32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: Fanzine.boite(fond: teinte, ombre: 5),
              child: Text(
                '${famille.numero.toString().padLeft(2, '0')} · '
                '${famille.nom.toUpperCase()}',
                style: TextStyle(
                  fontFamily: policeTitres,
                  fontWeight: FontWeight.w800,
                  fontSize: 22,
                  color: encreSur(teinte),
                  height: 1.1,
                ),
              ),
            ),
          ),
          const SizedBox(height: 20),
          LayoutBuilder(
            builder: (context, contraintes) {
              const espace = 14.0;
              final colonnes = contraintes.maxWidth >= 440 ? 3 : 2;
              final largeur =
                  (contraintes.maxWidth - espace * (colonnes - 1)) / colonnes;
              return Wrap(
                spacing: espace,
                runSpacing: espace + 4,
                children: [
                  for (final carte in cartes)
                    SizedBox(
                      width: largeur,
                      child: MiniCarte(
                        carte: carte,
                        famille: famille,
                        exemplaires: 1,
                        onTap: () => context.push(Routes.apercuCarte(carte.id)),
                      ),
                    ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}
