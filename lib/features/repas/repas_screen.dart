import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:jeu_de_cartes/data/donnees_providers.dart';
import 'package:jeu_de_cartes/data/modeles/carte.dart';
import 'package:jeu_de_cartes/features/repas/minuteur.dart';
import 'package:jeu_de_cartes/features/repas/repas_notifier.dart';
import 'package:jeu_de_cartes/features/repas/sujet_a_table.dart';
import 'package:jeu_de_cartes/l10n/l10n.dart';
import 'package:jeu_de_cartes/routing/routes.dart';
import 'package:jeu_de_cartes/theme/app_theme.dart';
import 'package:jeu_de_cartes/theme/couleurs.dart';
import 'package:jeu_de_cartes/widgets/carte/carte_verso.dart';
import 'package:jeu_de_cartes/widgets/carte/illustration_carte.dart';
import 'package:jeu_de_cartes/widgets/carte/morceaux_carte.dart';
import 'package:jeu_de_cartes/widgets/etats.dart';
import 'package:jeu_de_cartes/widgets/fanzine.dart';
import 'package:material_ui/material_ui.dart';

/// Mode Repas de famille : un téléphone sur la table, un sujet à la fois.
class RepasScreen extends ConsumerWidget {
  const RepasScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final catalogue = ref.watch(catalogueProvider);
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.repasTitre.toUpperCase()),
        leading: IconButton(
          tooltip: l10n.retourAccueil,
          icon: const Icon(Icons.close, size: 30),
          onPressed: () =>
              context.canPop() ? context.pop() : context.go(Routes.accueil),
        ),
      ),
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
    final etat = ref.watch(repasProvider);
    final carte = etat.carte;
    if (etat.familleId == null || carte == null) {
      return _Reglage(catalogue: catalogue, etat: etat);
    }
    return _Sujet(
      key: ValueKey(etat.tour),
      etat: etat,
      carte: carte,
      catalogue: catalogue,
    );
  }
}

/// Réglage : minuteur, puis choix de la famille (qui lance la partie).
class _Reglage extends ConsumerWidget {
  const _Reglage({required this.catalogue, required this.etat});

  final Catalogue catalogue;
  final EtatRepas etat;

  String _libelleDuree(BuildContext context, Duration? d) {
    final l10n = context.l10n;
    if (d == null) return l10n.repasSansMinuteur;
    return d.inSeconds < 60
        ? l10n.repasDureeSecondes(d.inSeconds)
        : l10n.repasDureeMinutes(d.inMinutes);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final textes = Theme.of(context).textTheme;
    final notifier = ref.read(repasProvider.notifier);

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
      child: LargeurMobile(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              l10n.repasIntro,
              style: textes.bodyLarge?.copyWith(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 24),
            _Titre(texte: l10n.repasMinuteur),
            const SizedBox(height: 12),
            Wrap(
              spacing: 10,
              runSpacing: 12,
              children: [
                for (final duree in dureesMinuteur)
                  _Pastille(
                    libelle: _libelleDuree(context, duree),
                    choisie: duree == etat.duree,
                    onTap: () => notifier.choisirDuree(duree),
                  ),
              ],
            ),
            const SizedBox(height: 28),
            _Titre(texte: l10n.repasChoisirFamille),
            const SizedBox(height: 14),
            for (final famille in catalogue.familles) ...[
              BoutonFanzine(
                libelle: l10n.repasFamilleBouton(
                  famille.numero.toString().padLeft(2, '0'),
                  famille.nom,
                ),
                fond: Color(famille.couleur),
                icone: Icons.restaurant,
                onPressed: () => notifier.commencer(famille.id),
              ),
              const SizedBox(height: 16),
            ],
          ],
        ),
      ),
    );
  }
}

class _Titre extends StatelessWidget {
  const _Titre({required this.texte});

  final String texte;

  @override
  Widget build(BuildContext context) => Semantics(
    header: true,
    child: Text(
      texte.toUpperCase(),
      style: Theme.of(context).textTheme.titleLarge,
    ),
  );
}

/// Choix d'une option (durée du minuteur), cible tactile de 56 px.
class _Pastille extends StatelessWidget {
  const _Pastille({
    required this.libelle,
    required this.choisie,
    required this.onTap,
  });

  final String libelle;
  final bool choisie;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: choisie,
    label: libelle,
    excludeSemantics: true,
    child: GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 120),
        constraints: const BoxConstraints(
          minWidth: Fanzine.cibleMin + 10,
          minHeight: Fanzine.cibleMin,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 15),
        decoration: Fanzine.boite(
          fond: choisie ? Couleurs.encre : Couleurs.blanc,
          ombre: choisie ? 0 : 4,
        ),
        child: Text(
          libelle.toUpperCase(),
          textAlign: TextAlign.center,
          style: TextStyle(
            fontFamily: policeTitres,
            fontWeight: FontWeight.w800,
            fontSize: 18,
            height: 1.1,
            color: choisie ? Couleurs.jaune : Couleurs.encre,
          ),
        ),
      ),
    ),
  );
}

/// Un sujet : la carte tirée, l'invite en grand, le minuteur, puis le fait.
class _Sujet extends ConsumerStatefulWidget {
  const _Sujet({
    required this.etat,
    required this.carte,
    required this.catalogue,
    super.key,
  });

  final EtatRepas etat;
  final Carte carte;
  final Catalogue catalogue;

  @override
  ConsumerState<_Sujet> createState() => _SujetState();
}

class _SujetState extends ConsumerState<_Sujet> {
  final GlobalKey _cleFait = GlobalKey();

  @override
  void didUpdateWidget(_Sujet ancien) {
    super.didUpdateWidget(ancien);
    if (!ancien.etat.revele && widget.etat.revele) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final contexte = _cleFait.currentContext;
        if (contexte == null || !contexte.mounted) return;
        Scrollable.ensureVisible(
          contexte,
          duration: const Duration(milliseconds: 300),
        ).ignore();
      });
    }
  }

  String _forme(BuildContext context, FormeSujet forme) {
    final l10n = context.l10n;
    return switch (forme) {
      FormeSujet.debat => l10n.repasFormeDebat,
      FormeSujet.cliches => l10n.repasFormeCliches,
      FormeSujet.piege => l10n.repasFormePiege,
      FormeSujet.vraiFaux => l10n.repasFormeVraiFaux,
      FormeSujet.choix => l10n.repasFormeChoix,
    };
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final textes = Theme.of(context).textTheme;
    final etat = widget.etat;
    final carte = widget.carte;
    final famille = widget.catalogue.famille(carte.famille);
    final sujet = sujetPour(carte);
    final notifier = ref.read(repasProvider.notifier);
    final duree = etat.duree;
    if (famille == null) return const SizedBox.shrink();

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 4, 27, 32),
      child: LargeurMobile(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _CarteTiree(carte: carte, famille: famille),
            const SizedBox(height: 20),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: Autocollant(
                texte: _forme(context, sujet.forme),
                fond: Couleurs.rose,
                taille: 20,
              ),
            ),
            const SizedBox(height: 14),
            Semantics(
              header: true,
              child: Text(
                sujet.invite,
                style: textes.headlineSmall?.copyWith(
                  fontFamily: policeTextes,
                  fontSize: 27,
                  height: 1.22,
                ),
              ),
            ),
            if (sujet.choix.isNotEmpty) ...[
              const SizedBox(height: 14),
              for (var i = 0; i < sujet.choix.length; i++)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(
                    '${String.fromCharCode(0x41 + i)}. ${sujet.choix[i]}',
                    style: textes.bodyLarge?.copyWith(
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
            ],
            const SizedBox(height: 10),
            if (!etat.revele) ...[
              Text(
                l10n.repasConsigne,
                style: textes.bodyMedium?.copyWith(
                  color: Couleurs.encreDouce,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 18),
              if (duree != null) ...[
                Minuteur(duree: duree),
                const SizedBox(height: 20),
              ],
              BoutonFanzine(
                libelle: l10n.repasReveler,
                icone: Icons.visibility,
                onPressed: notifier.reveler,
              ),
              const SizedBox(height: 16),
              BoutonFanzine(
                libelle: l10n.repasJoker,
                icone: Icons.shuffle,
                fond: Couleurs.blanc,
                compact: true,
                onPressed: notifier.joker,
              ),
            ] else ...[
              const SizedBox(height: 8),
              KeyedSubtree(
                key: _cleFait,
                child: _Fait(sujet: sujet, carte: carte),
              ),
              const SizedBox(height: 22),
              BoutonFanzine(
                libelle: l10n.repasSuivant,
                icone: Icons.arrow_forward,
                onPressed: notifier.suivant,
              ),
              const SizedBox(height: 16),
              BoutonFanzine(
                libelle: l10n.repasChangerFamille,
                icone: Icons.grid_view,
                fond: Couleurs.blanc,
                compact: true,
                onPressed: notifier.changerFamille,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Rappel de la carte tirée : petite illustration, famille et nom.
class _CarteTiree extends StatelessWidget {
  const _CarteTiree({required this.carte, required this.famille});

  final Carte carte;
  final Famille famille;

  @override
  Widget build(BuildContext context) {
    final fond = fondBandeau(carte.rarete);
    return Semantics(
      label: context.l10n.repasCarteTiree(carte.nom),
      excludeSemantics: true,
      child: DecoratedBox(
        decoration: Fanzine.boite(ombre: 4),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(Fanzine.rayon - 1),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 110,
                foregroundDecoration: const BoxDecoration(
                  border: BorderDirectional(
                    end: BorderSide(
                      color: Couleurs.encre,
                      width: Fanzine.contour,
                    ),
                  ),
                ),
                child: IllustrationCarte(
                  carte: carte,
                  famille: famille,
                  avecEtiquettes: false,
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Container(
                      color: fond,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      child: Text(
                        '${famille.nom.toUpperCase()} · '
                        '${numeroCarte(carte, famille)}',
                        style: TextStyle(
                          fontFamily: policeTitres,
                          fontWeight: FontWeight.w800,
                          fontSize: 12,
                          color: encreSur(fond),
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(10, 6, 10, 8),
                      child: Text(
                        carte.nom.toUpperCase(),
                        style: const TextStyle(
                          fontFamily: policeTitres,
                          fontWeight: FontWeight.w800,
                          fontSize: 17,
                          height: 1.05,
                          color: Couleurs.encre,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Le fait révélé, avec la réponse quand il y en a une, et les sources.
class _Fait extends StatelessWidget {
  const _Fait({required this.sujet, required this.carte});

  final SujetATable sujet;
  final Carte carte;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final textes = Theme.of(context).textTheme;
    final reponse = switch ((sujet.forme, sujet.bonneReponse)) {
      (FormeSujet.vraiFaux, final bool vrai) =>
        vrai ? l10n.boosterVrai : l10n.boosterFaux,
      (FormeSujet.choix, final int index) =>
        '${String.fromCharCode(0x41 + index)}. ${sujet.choix[index]}',
      _ => null,
    };

    return Semantics(
      liveRegion: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: Fanzine.boite(fond: Couleurs.jaune),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.repasLeFait.toUpperCase(),
                  style: textes.headlineMedium,
                ),
                if (reponse != null) ...[
                  const SizedBox(height: 6),
                  Text(
                    l10n.repasReponse(reponse),
                    style: textes.bodyLarge?.copyWith(
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
                const SizedBox(height: 8),
                Text(
                  sujet.fait,
                  style: textes.bodyLarge?.copyWith(
                    fontSize: 20,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          if (sujet.complement case final complement?) ...[
            const SizedBox(height: 18),
            Text(
              l10n.repasPourAllerPlusLoin.toUpperCase(),
              style: textes.titleLarge?.copyWith(fontSize: 18),
            ),
            const SizedBox(height: 4),
            Text(complement, style: textes.bodyLarge),
          ],
          const SizedBox(height: 18),
          Text(
            l10n.versoSources.toUpperCase(),
            style: textes.titleLarge?.copyWith(fontSize: 18),
          ),
          const SizedBox(height: 8),
          for (final source in carte.sources) LienSource(source: source),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: PastilleMaj(date: carte.maj),
          ),
        ],
      ),
    );
  }
}
