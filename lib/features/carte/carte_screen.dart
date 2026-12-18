import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:jeu_de_cartes/data/donnees_providers.dart';
import 'package:jeu_de_cartes/data/modeles/carte.dart';
import 'package:jeu_de_cartes/data/modeles/collection.dart';
import 'package:jeu_de_cartes/features/collection/collection_notifier.dart';
import 'package:jeu_de_cartes/l10n/l10n.dart';
import 'package:jeu_de_cartes/routing/routes.dart';
import 'package:jeu_de_cartes/theme/couleurs.dart';
import 'package:jeu_de_cartes/widgets/carte/carte_recto.dart';
import 'package:jeu_de_cartes/widgets/carte/carte_verso.dart';
import 'package:jeu_de_cartes/widgets/carte/effets_carte.dart';
import 'package:jeu_de_cartes/widgets/etats.dart';
import 'package:jeu_de_cartes/widgets/fanzine.dart';
import 'package:material_ui/material_ui.dart';

/// Détail d'une carte : recto, et verso (sources, date) en un tap.
class CarteScreen extends ConsumerWidget {
  const CarteScreen({required this.carteId, this.apercu = false, super.key});

  final String carteId;

  /// Mode relecture : une carte en brouillon s'affiche même si le joueur ne
  /// l'a pas gagnée.
  final bool apercu;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final catalogue = ref.watch(catalogueProvider);
    final possedee = ref.watch(
      collectionProvider.select((c) => c.possede(carteId)),
    );

    Widget message(String texte) => EcranMessage(
      message: texte,
      libelleBouton: l10n.albumTitre,
      onBouton: () => context.go(Routes.album),
    );

    return Scaffold(
      appBar: AppBar(),
      body: SafeArea(
        top: false,
        child: switch (catalogue) {
          AsyncData(:final value) => switch (value.carte(carteId)) {
            null => message(l10n.carteIntrouvable),
            final carte when possedee || (apercu && carte.brouillon) => _Detail(
              carte: carte,
              catalogue: value,
              apercu: !possedee,
            ),
            _ => message(l10n.carteNonPossedee),
          },
          AsyncError() => EcranErreur(
            onReessayer: () => ref.invalidate(catalogueProvider),
          ),
          _ => const EcranChargement(),
        },
      ),
    );
  }
}

class _Detail extends ConsumerStatefulWidget {
  const _Detail({
    required this.carte,
    required this.catalogue,
    required this.apercu,
  });

  final Carte carte;
  final Catalogue catalogue;

  /// Carte vue en aperçu sans être possédée : pas de notification Actu à
  /// effacer.
  final bool apercu;

  @override
  ConsumerState<_Detail> createState() => _DetailState();
}

class _DetailState extends ConsumerState<_Detail> {
  bool _recto = true;

  @override
  void initState() {
    super.initState();
    final carte = widget.carte;
    if (carte.rarete == Rarete.actu && !widget.apercu) {
      // Voir une carte Actu efface sa notification « a changé ».
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final vue = ref.read(collectionProvider).actuVues[carte.id];
        if (vue != cleDeDate(carte.maj)) {
          ref.read(collectionProvider.notifier).marquerActuVue(carte);
        }
      });
    }
  }

  void _retourner() => setState(() => _recto = !_recto);

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final carte = widget.carte;
    final famille = widget.catalogue.famille(carte.famille);
    if (famille == null) {
      return EcranMessage(
        message: l10n.carteIntrouvable,
        libelleBouton: l10n.retourAccueil,
        onBouton: () => context.go(Routes.accueil),
      );
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 4, 27, 32),
      child: LargeurMobile(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(
              onTapHint: l10n.carteRetourner,
              child: GestureDetector(
                onTap: _retourner,
                child: CarteRetournable(
                  montreFace: _recto,
                  face: Brillance(
                    active: carte.rarete != Rarete.commune,
                    child: CarteRecto(carte: carte, famille: famille),
                  ),
                  dos: CarteVerso(
                    carte: carte,
                    famille: famille,
                    catalogue: widget.catalogue,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 24),
            BoutonFanzine(
              libelle: _recto ? l10n.carteVoirVerso : l10n.carteVoirRecto,
              icone: Icons.flip,
              fond: _recto ? Couleurs.jaune : Couleurs.rose,
              onPressed: _retourner,
            ),
          ],
        ),
      ),
    );
  }
}
