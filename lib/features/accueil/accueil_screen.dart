import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:jeu_de_cartes/data/donnees_providers.dart';
import 'package:jeu_de_cartes/data/modeles/carte.dart';
import 'package:jeu_de_cartes/data/modeles/collection.dart';
import 'package:jeu_de_cartes/features/collection/collection_notifier.dart';
import 'package:jeu_de_cartes/features/compte/compte_notifier.dart';
import 'package:jeu_de_cartes/l10n/l10n.dart';
import 'package:jeu_de_cartes/routing/routes.dart';
import 'package:jeu_de_cartes/theme/app_theme.dart';
import 'package:jeu_de_cartes/theme/couleurs.dart';
import 'package:jeu_de_cartes/widgets/carte/morceaux_carte.dart';
import 'package:jeu_de_cartes/widgets/etats.dart';
import 'package:jeu_de_cartes/widgets/fanzine.dart';
import 'package:material_ui/material_ui.dart';

/// Accueil : boosters du jour, accès à l'album, notifications Actu.
class AccueilScreen extends ConsumerWidget {
  const AccueilScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final catalogue = ref.watch(catalogueProvider);
    return Scaffold(
      body: SafeArea(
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
    final l10n = context.l10n;
    final textes = Theme.of(context).textTheme;
    final collection = ref.watch(collectionProvider);
    final restants = ref.watch(boostersRestantsProvider);
    final possedees = catalogue.cartes
        .where((c) => collection.possede(c.id))
        .length;
    final actus = actusModifiees(catalogue, collection);
    final brouillons = catalogue.cartes.where((c) => c.brouillon).length;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 32),
      child: LargeurMobile(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: Semantics(
                header: true,
                child: Autocollant(
                  texte: l10n.nomDuJeu,
                  taille: 34,
                  angle: -0.05,
                ),
              ),
            ),
            const SizedBox(height: 18),
            Text(
              l10n.accroche,
              style: textes.bodyLarge?.copyWith(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 28),
            _Titre(texte: l10n.accueilBoostersTitre),
            const SizedBox(height: 12),
            Row(
              children: [
                for (var i = 0; i < boostersParJour; i++) ...[
                  if (i > 0) const SizedBox(width: 16),
                  Expanded(child: PaquetBooster(disponible: i < restants)),
                ],
              ],
            ),
            const SizedBox(height: 14),
            Text(
              l10n.accueilBoostersRestants(restants),
              style: textes.bodyLarge?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 16),
            BoutonFanzine(
              libelle: l10n.accueilOuvrir,
              icone: Icons.style,
              onPressed: restants > 0
                  ? () => context.push(Routes.booster)
                  : null,
            ),
            const SizedBox(height: 18),
            BoutonFanzine(
              libelle: l10n.accueilAlbum(possedees, catalogue.cartes.length),
              icone: Icons.collections_bookmark,
              fond: Couleurs.rose,
              onPressed: () => context.push(Routes.album),
            ),
            const SizedBox(height: 18),
            BoutonFanzine(
              libelle: l10n.accueilCombat,
              icone: Icons.flash_on,
              fond: Couleurs.rouge,
              onPressed: () => context.push(Routes.combat),
            ),
            const SizedBox(height: 18),
            BoutonFanzine(
              libelle: l10n.accueilRepas,
              icone: Icons.restaurant,
              fond: Couleurs.bleu,
              onPressed: () => context.push(Routes.repas),
            ),
            const SizedBox(height: 18),
            BoutonFanzine(
              libelle: switch (ref.watch(compteProvider)) {
                EtatCompte(:final aRepondre) when aRepondre > 0 =>
                  l10n.accueilCompteEchanges(aRepondre),
                EtatCompte(:final profil?) => l10n.accueilCompteConnecte(
                  profil.pseudo,
                ),
                _ => l10n.accueilCompte,
              },
              icone: Icons.person,
              compact: true,
              fond: ref.watch(compteProvider).aRepondre > 0
                  ? Couleurs.jaune
                  : Couleurs.blanc,
              majuscules: false,
              onPressed: () => context.push(Routes.compte),
            ),
            const SizedBox(height: 32),
            _Titre(texte: l10n.accueilActuTitre, fond: Couleurs.rouge),
            const SizedBox(height: 12),
            if (actus.isEmpty)
              Text(l10n.accueilActuRien, style: textes.bodyMedium)
            else
              for (final carte in actus) _NotificationActu(carte: carte),
            const SizedBox(height: 36),
            if (brouillons > 0)
              Center(
                child: TextButton.icon(
                  style: TextButton.styleFrom(
                    minimumSize: const Size(Fanzine.cibleMin, Fanzine.cibleMin),
                    foregroundColor: Couleurs.encre,
                  ),
                  icon: const Icon(Icons.visibility),
                  onPressed: () => context.push(Routes.apercu),
                  label: Text(
                    l10n.accueilApercu(brouillons),
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      decoration: TextDecoration.underline,
                    ),
                  ),
                ),
              ),
            Center(
              child: TextButton(
                style: TextButton.styleFrom(
                  minimumSize: const Size(Fanzine.cibleMin, Fanzine.cibleMin),
                  foregroundColor: Couleurs.encreDouce,
                ),
                onPressed: () => context.push(Routes.mentions),
                child: Text(
                  '${l10n.mentionsLien} · © 2026 Thomas Dewel',
                  textAlign: TextAlign.center,
                  style: const TextStyle(decoration: TextDecoration.underline),
                ),
              ),
            ),
            Center(
              child: TextButton(
                style: TextButton.styleFrom(
                  minimumSize: const Size(Fanzine.cibleMin, Fanzine.cibleMin),
                  foregroundColor: Couleurs.encreDouce,
                ),
                onPressed: () {
                  ref.read(collectionProvider.notifier).rechargerBoosters();
                  ScaffoldMessenger.of(
                    context,
                  ).showSnackBar(SnackBar(content: Text(l10n.accueilRecharge)));
                },
                child: Text(
                  l10n.accueilRecharger,
                  style: const TextStyle(decoration: TextDecoration.underline),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Titre extends StatelessWidget {
  const _Titre({required this.texte, this.fond = Couleurs.encre});

  final String texte;
  final Color fond;

  @override
  Widget build(BuildContext context) => Align(
    alignment: AlignmentDirectional.centerStart,
    child: Semantics(
      header: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        color: fond,
        child: Text(
          texte.toUpperCase(),
          style: TextStyle(
            fontFamily: policeTitres,
            fontWeight: FontWeight.w800,
            fontSize: 20,
            color: fond == Couleurs.encre ? Couleurs.jaune : encreSur(fond),
          ),
        ),
      ),
    ),
  );
}

/// Petit paquet de booster : plein s'il est disponible, grisé sinon.
class PaquetBooster extends StatelessWidget {
  const PaquetBooster({required this.disponible, super.key});

  final bool disponible;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Semantics(
      label: disponible ? l10n.paquetBooster : l10n.paquetBoosterUtilise,
      excludeSemantics: true,
      child: AspectRatio(
        aspectRatio: 1.1,
        child: Opacity(
          opacity: disponible ? 1 : 0.35,
          child: DecoratedBox(
            decoration: Fanzine.boite(
              fond: Couleurs.rose,
              ombre: disponible ? Fanzine.ombre : 0,
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(Fanzine.rayon - 1),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  const Trame(opacite: 0.2),
                  const Align(
                    alignment: Alignment.topCenter,
                    child: _Dentelure(),
                  ),
                  Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          disponible ? Icons.campaign : Icons.check,
                          size: 40,
                          color: Couleurs.encre,
                        ),
                        const SizedBox(height: 8),
                        Autocollant(texte: l10n.paquetTroisCartes, taille: 15),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Dentelure extends StatelessWidget {
  const _Dentelure();

  @override
  Widget build(BuildContext context) => const SizedBox(
    height: 14,
    width: double.infinity,
    child: CustomPaint(painter: _DentelurePainter()),
  );
}

class _DentelurePainter extends CustomPainter {
  const _DentelurePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final chemin = Path()..moveTo(0, 0);
    const pas = 10.0;
    for (var x = 0.0; x <= size.width; x += pas) {
      chemin
        ..lineTo(x + pas / 2, size.height)
        ..lineTo(x + pas, 0);
    }
    chemin.close();
    canvas.drawPath(chemin, Paint()..color = Couleurs.encre);
  }

  @override
  bool shouldRepaint(_DentelurePainter old) => false;
}

class _NotificationActu extends ConsumerWidget {
  const _NotificationActu({required this.carte});

  final Carte carte;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: BoutonFanzine(
      compact: true,
      fond: Couleurs.rouge,
      icone: Icons.notifications_active,
      libelle: context.l10n.accueilActuModifiee(
        carte.nom,
        dateLongue(context, carte.maj),
      ),
      onPressed: () {
        ref.read(collectionProvider.notifier).marquerActuVue(carte);
        context.push(Routes.carte(carte.id)).ignore();
      },
    ),
  );
}
