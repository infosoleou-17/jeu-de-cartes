import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:jeu_de_cartes/data/donnees_providers.dart';
import 'package:jeu_de_cartes/data/modeles/carte.dart';
import 'package:jeu_de_cartes/data/modeles/collection.dart';
import 'package:jeu_de_cartes/features/collection/collection_notifier.dart';
import 'package:jeu_de_cartes/l10n/l10n.dart';
import 'package:jeu_de_cartes/routing/routes.dart';
import 'package:jeu_de_cartes/theme/app_theme.dart';
import 'package:jeu_de_cartes/theme/couleurs.dart';
import 'package:jeu_de_cartes/widgets/carte/mini_carte.dart';
import 'package:jeu_de_cartes/widgets/etats.dart';
import 'package:jeu_de_cartes/widgets/fanzine.dart';
import 'package:material_ui/material_ui.dart';

/// Album : les familles, les cartes possédées et la silhouette des manquantes.
class AlbumScreen extends ConsumerWidget {
  const AlbumScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final catalogue = ref.watch(catalogueProvider);
    return Scaffold(
      appBar: AppBar(title: Text(context.l10n.albumTitre.toUpperCase())),
      body: SafeArea(
        top: false,
        child: switch (catalogue) {
          AsyncData(:final value) => _Contenu(catalogue: value),
          AsyncError() => EcranErreur(
            onReessayer: () => ref.invalidate(catalogueProvider),
          ),
          _ => const EcranChargement(),
        },
      ),
    );
  }
}

class _Contenu extends ConsumerWidget {
  const _Contenu({required this.catalogue});

  final Catalogue catalogue;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final collection = ref.watch(collectionProvider);
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
      children: [
        for (final famille in catalogue.familles)
          LargeurMobile(
            child: _SectionFamille(
              famille: famille,
              cartes: catalogue.cartesDe(famille.id),
              collection: collection,
            ),
          ),
      ],
    );
  }
}

class _SectionFamille extends StatelessWidget {
  const _SectionFamille({
    required this.famille,
    required this.cartes,
    required this.collection,
  });

  final Famille famille;
  final List<Carte> cartes;
  final Collection collection;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final textes = Theme.of(context).textTheme;
    final teinte = Color(famille.couleur);
    final possedees = cartes.where((c) => collection.possede(c.id)).length;
    final complete = possedees >= famille.nbCartes;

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
              child: Row(
                children: [
                  Expanded(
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
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 10,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                l10n.albumProgression(possedees, famille.nbCartes),
                style: textes.bodyLarge?.copyWith(fontWeight: FontWeight.w700),
              ),
              if (complete)
                Autocollant(texte: l10n.albumFamilleComplete, taille: 14),
            ],
          ),
          const SizedBox(height: 8),
          _BarreProgression(valeur: possedees / famille.nbCartes),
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
                  for (var numero = 1; numero <= famille.nbCartes; numero++)
                    SizedBox(
                      width: largeur,
                      child: _Emplacement(
                        famille: famille,
                        carte: _carteNumero(numero),
                        numero: numero,
                        collection: collection,
                      ),
                    ),
                ],
              );
            },
          ),
          if (possedees == 0) ...[
            const SizedBox(height: 16),
            Text(l10n.albumCarteManquanteAide, style: textes.bodyMedium),
          ],
        ],
      ),
    );
  }

  Carte? _carteNumero(int numero) {
    for (final c in cartes) {
      if (c.numero == numero) return c;
    }
    return null;
  }
}

class _Emplacement extends StatelessWidget {
  const _Emplacement({
    required this.famille,
    required this.carte,
    required this.numero,
    required this.collection,
  });

  final Famille famille;
  final Carte? carte;
  final int numero;
  final Collection collection;

  @override
  Widget build(BuildContext context) {
    final c = carte;
    if (c == null || !collection.possede(c.id)) {
      return SilhouetteCarte(numero: numero);
    }
    return MiniCarte(
      carte: c,
      famille: famille,
      exemplaires: collection.nombre(c.id),
      onTap: () => context.push(Routes.carte(c.id)),
    );
  }
}

class _BarreProgression extends StatelessWidget {
  const _BarreProgression({required this.valeur});

  final double valeur;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Container(
      height: 18,
      decoration: Fanzine.boite(ombre: 3),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(Fanzine.rayon - 1),
        child: Align(
          alignment: AlignmentDirectional.centerStart,
          child: FractionallySizedBox(
            widthFactor: valeur.clamp(0, 1),
            heightFactor: 1,
            child: const ColoredBox(color: Couleurs.rose),
          ),
        ),
      ),
    ),
  );
}
