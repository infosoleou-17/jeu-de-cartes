import 'package:flame/game.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:jeu_de_cartes/data/donnees_providers.dart';
import 'package:jeu_de_cartes/data/modeles/carte.dart';
import 'package:jeu_de_cartes/features/booster/booster_game.dart';
import 'package:jeu_de_cartes/features/booster/booster_notifier.dart';
import 'package:jeu_de_cartes/features/booster/tirage.dart';
import 'package:jeu_de_cartes/features/collection/collection_notifier.dart';
import 'package:jeu_de_cartes/l10n/l10n.dart';
import 'package:jeu_de_cartes/routing/routes.dart';
import 'package:jeu_de_cartes/theme/couleurs.dart';
import 'package:jeu_de_cartes/widgets/carte/dos_de_carte.dart';
import 'package:jeu_de_cartes/widgets/carte/effets_carte.dart';
import 'package:jeu_de_cartes/widgets/carte/illustration_carte.dart';
import 'package:jeu_de_cartes/widgets/carte/mini_carte.dart';
import 'package:jeu_de_cartes/widgets/carte/morceaux_carte.dart';
import 'package:jeu_de_cartes/widgets/etats.dart';
import 'package:jeu_de_cartes/widgets/fanzine.dart';
import 'package:material_ui/material_ui.dart';

/// Ouverture d'un booster : paquet animé, puis une question par carte.
class BoosterScreen extends ConsumerWidget {
  const BoosterScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final catalogue = ref.watch(catalogueProvider);
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.boosterTitre.toUpperCase()),
        leading: IconButton(
          tooltip: l10n.boosterFermer,
          icon: const Icon(Icons.close, size: 30),
          onPressed: () =>
              context.canPop() ? context.pop() : context.go(Routes.accueil),
        ),
      ),
      body: SafeArea(
        top: false,
        child: switch (catalogue) {
          AsyncData(:final value) => _Deroulement(catalogue: value),
          AsyncError() => EcranErreur(
            onReessayer: () => ref.invalidate(catalogueProvider),
          ),
          _ => const EcranChargement(),
        },
      ),
    );
  }
}

class _Deroulement extends ConsumerWidget {
  const _Deroulement({required this.catalogue});

  final Catalogue catalogue;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final etat = ref.watch(boosterProvider);
    return switch (etat.phase) {
      PhaseBooster.aucun => EcranMessage(
        message: context.l10n.boosterAucun,
        libelleBouton: context.l10n.retourAccueil,
        onBouton: () => context.go(Routes.accueil),
      ),
      PhaseBooster.paquet || PhaseBooster.ouverture => const _Paquet(),
      PhaseBooster.question || PhaseBooster.resultat => _VueCarte(
        key: ValueKey(etat.index),
        etat: etat,
        catalogue: catalogue,
      ),
      PhaseBooster.bilan => _Bilan(etat: etat, catalogue: catalogue),
    };
  }
}

/// Le paquet fermé, animé par Flame.
class _Paquet extends ConsumerStatefulWidget {
  const _Paquet();

  @override
  ConsumerState<_Paquet> createState() => _PaquetState();
}

class _PaquetState extends ConsumerState<_Paquet> {
  BoosterGame? _jeu;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final notifier = ref.read(boosterProvider.notifier);
    _jeu ??= BoosterGame(
      texteSticker: context.l10n.boosterSticker,
      onomatopee: context.l10n.boosterOnomatopee,
      animationsReduites: MediaQuery.disableAnimationsOf(context),
      onTouche: () {
        HapticFeedback.mediumImpact().ignore();
        notifier.ouvrir();
      },
      onOuvert: () {
        if (mounted) notifier.finOuverture();
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final jeu = _jeu!;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 0),
          child: Text(
            l10n.boosterToucher,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleLarge,
          ),
        ),
        Expanded(
          child: Semantics(
            button: true,
            label: l10n.boosterPaquetLabel,
            onTap: jeu.ouvrir,
            excludeSemantics: true,
            child: GameWidget(game: jeu),
          ),
        ),
      ],
    );
  }
}

/// Une carte retournée, sa question, puis le résultat.
class _VueCarte extends ConsumerStatefulWidget {
  const _VueCarte({required this.etat, required this.catalogue, super.key});

  final EtatBooster etat;
  final Catalogue catalogue;

  @override
  ConsumerState<_VueCarte> createState() => _VueCarteState();
}

class _VueCarteState extends ConsumerState<_VueCarte> {
  bool _retournee = false;
  final GlobalKey _cleResultat = GlobalKey();

  @override
  void initState() {
    super.initState();
    // La carte arrive face cachée, puis se retourne.
    Future<void>.delayed(const Duration(milliseconds: 350), () {
      if (mounted) setState(() => _retournee = true);
    }).ignore();
  }

  @override
  void didUpdateWidget(_VueCarte ancien) {
    super.didUpdateWidget(ancien);
    if (ancien.etat.phase != PhaseBooster.resultat &&
        widget.etat.phase == PhaseBooster.resultat) {
      final bonne = widget.etat.resultats.last;
      (bonne ? HapticFeedback.mediumImpact() : HapticFeedback.heavyImpact())
          .ignore();
      // Fait défiler jusqu'au résultat une fois affiché.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final contexte = _cleResultat.currentContext;
        if (contexte == null || !contexte.mounted) return;
        Scrollable.ensureVisible(
          contexte,
          duration: const Duration(milliseconds: 300),
          alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
        ).ignore();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final etat = widget.etat;
    final carte = etat.carteEnCours;
    final famille = widget.catalogue.famille(carte.famille);
    if (famille == null) return const SizedBox.shrink();

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 4, 27, 32),
      child: LargeurMobile(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _Progression(etat: etat),
            const SizedBox(height: 14),
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 240),
                child: CarteRetournable(
                  montreFace: _retournee,
                  face: _ApercuCarte(carte: carte, famille: famille),
                  dos: const AspectRatio(aspectRatio: 0.8, child: DosDeCarte()),
                ),
              ),
            ),
            const SizedBox(height: 18),
            AnimatedOpacity(
              opacity: _retournee ? 1 : 0,
              duration: const Duration(milliseconds: 250),
              child: _retournee
                  ? (etat.phase == PhaseBooster.question
                        ? _Question(etat: etat)
                        : KeyedSubtree(
                            key: _cleResultat,
                            child: _Resultat(etat: etat),
                          ))
                  : const SizedBox.shrink(),
            ),
          ],
        ),
      ),
    );
  }
}

/// Les 3 emplacements du booster : à venir, en cours, gagnée ou repartie.
class _Progression extends StatelessWidget {
  const _Progression({required this.etat});

  final EtatBooster etat;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Semantics(
      label: l10n.boosterCarteEnCours(etat.index + 1, etat.cartes.length),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          for (var i = 0; i < etat.cartes.length; i++) ...[
            if (i > 0) const SizedBox(width: 10),
            _Emplacement(
              numero: i + 1,
              resultat: i < etat.resultats.length ? etat.resultats[i] : null,
              enCours: i == etat.index,
            ),
          ],
        ],
      ),
    );
  }
}

class _Emplacement extends StatelessWidget {
  const _Emplacement({
    required this.numero,
    required this.resultat,
    required this.enCours,
  });

  final int numero;
  final bool? resultat;
  final bool enCours;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final (fond, icone, label) = switch (resultat) {
      true => (
        Couleurs.jaune,
        Icons.check,
        l10n.boosterEmplacementGagne(numero),
      ),
      false => (
        Couleurs.rouge,
        Icons.close,
        l10n.boosterEmplacementPerdu(numero),
      ),
      null => (
        enCours ? Couleurs.rose : Couleurs.encre,
        null,
        l10n.boosterEmplacementAVenir(numero),
      ),
    };
    return Semantics(
      label: label,
      excludeSemantics: true,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        width: 30,
        height: 38,
        decoration: Fanzine.boite(fond: fond, ombre: enCours ? 4 : 2),
        child: icone == null
            ? null
            : Icon(icone, color: Couleurs.encre, size: 20),
      ),
    );
  }
}

/// Face compacte : bandeau, illustration, nom et « en gros ».
class _ApercuCarte extends StatelessWidget {
  const _ApercuCarte({required this.carte, required this.famille});

  final Carte carte;
  final Famille famille;

  @override
  Widget build(BuildContext context) {
    final textes = Theme.of(context).textTheme;
    final surprise = switch (carte.rarete) {
      Rarete.commune => null,
      Rarete.rare => context.l10n.boosterRareSurprise,
      Rarete.actu => context.l10n.boosterActuSurprise,
    };
    return Stack(
      clipBehavior: Clip.none,
      children: [
        DecoratedBox(
          decoration: Fanzine.boite(),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(Fanzine.rayon - 1),
            child: Brillance(
              active: carte.rarete != Rarete.commune,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  BandeauCarte(carte: carte, famille: famille),
                  IllustrationCarte(
                    carte: carte,
                    famille: famille,
                    avecEtiquettes: false,
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(carte.nom.toUpperCase(), style: textes.titleLarge),
                        const SizedBox(height: 6),
                        Text(carte.enGros, style: textes.bodyMedium),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        if (surprise != null)
          PositionedDirectional(
            top: -14,
            end: -10,
            child: Autocollant(
              texte: surprise,
              fond: carte.rarete == Rarete.actu
                  ? Couleurs.rouge
                  : Couleurs.jaune,
              angle: 0.1,
              taille: 22,
            ),
          ),
      ],
    );
  }
}

class _Question extends ConsumerWidget {
  const _Question({required this.etat});

  final EtatBooster etat;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final textes = Theme.of(context).textTheme;
    final question = etat.carteEnCours.question;
    final notifier = ref.read(boosterProvider.notifier);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
          decoration: Fanzine.boite(ombre: 5),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l10n
                    .boosterQuestionNumero(etat.index + 1, etat.cartes.length)
                    .toUpperCase(),
                style: textes.bodySmall?.copyWith(
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1,
                ),
              ),
              const SizedBox(height: 6),
              Semantics(
                header: true,
                child: Text(
                  question.texte,
                  style: textes.bodyLarge?.copyWith(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    height: 1.25,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        ...switch (question) {
          QuestionVraiFaux() => [
            Row(
              children: [
                Expanded(
                  child: BoutonFanzine(
                    libelle: l10n.boosterVrai,
                    onPressed: () =>
                        notifier.repondre(const ReponseVraiFaux(true)),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: BoutonFanzine(
                    libelle: l10n.boosterFaux,
                    fond: Couleurs.rose,
                    onPressed: () =>
                        notifier.repondre(const ReponseVraiFaux(false)),
                  ),
                ),
              ],
            ),
          ],
          QuestionChoix(:final choix) => [
            for (var i = 0; i < choix.length; i++) ...[
              if (i > 0) const SizedBox(height: 14),
              BoutonFanzine(
                libelle: choix[i],
                majuscules: false,
                compact: true,
                fond: Couleurs.blanc,
                onPressed: () => notifier.repondre(ReponseChoix(i)),
              ),
            ],
          ],
        },
      ],
    );
  }
}

class _Resultat extends ConsumerWidget {
  const _Resultat({required this.etat});

  final EtatBooster etat;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final textes = Theme.of(context).textTheme;
    final bonne = etat.resultats.last;
    final question = etat.carteEnCours.question;
    final bonneReponse = switch (question) {
      QuestionVraiFaux(:final reponse) =>
        reponse ? l10n.boosterVrai : l10n.boosterFaux,
      QuestionChoix(:final choix, :final reponse) => choix[reponse],
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          liveRegion: true,
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: Fanzine.boite(
              fond: bonne ? Couleurs.jaune : Couleurs.rouge,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  (bonne ? l10n.boosterBravo : l10n.boosterRate).toUpperCase(),
                  style: textes.headlineMedium,
                ),
                const SizedBox(height: 4),
                Text(
                  bonne ? l10n.boosterGagnee : l10n.boosterPerdue,
                  style: textes.bodyLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                if (!bonne) ...[
                  const SizedBox(height: 8),
                  Text(
                    l10n.boosterBonneReponse(bonneReponse),
                    style: textes.bodyLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
                const SizedBox(height: 10),
                Text(question.explication, style: textes.bodyMedium),
              ],
            ),
          ),
        ),
        const SizedBox(height: 20),
        BoutonFanzine(
          libelle: etat.derniereCarte
              ? l10n.boosterTerminer
              : l10n.boosterSuivante,
          icone: Icons.arrow_forward,
          onPressed: ref.read(boosterProvider.notifier).suivante,
        ),
      ],
    );
  }
}

class _Bilan extends ConsumerWidget {
  const _Bilan({required this.etat, required this.catalogue});

  final EtatBooster etat;
  final Catalogue catalogue;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final textes = Theme.of(context).textTheme;
    final collection = ref.watch(collectionProvider);
    final restants = ref.watch(boostersRestantsProvider);
    final gagnees = [
      for (var i = 0; i < etat.cartes.length; i++)
        if (etat.resultats[i]) etat.cartes[i],
    ];

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
      child: LargeurMobile(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: Semantics(
                header: true,
                liveRegion: true,
                child: Autocollant(
                  texte: l10n.boosterBilan(gagnees.length),
                  taille: 28,
                  fond: gagnees.isEmpty ? Couleurs.rose : Couleurs.jaune,
                ),
              ),
            ),
            if (gagnees.length < etat.cartes.length) ...[
              const SizedBox(height: 16),
              Text(l10n.boosterBilanAide, style: textes.bodyLarge),
            ],
            const SizedBox(height: 24),
            if (gagnees.isNotEmpty)
              LayoutBuilder(
                builder: (context, contraintes) {
                  const espace = 14.0;
                  final largeur = (contraintes.maxWidth - espace) / 2;
                  return Wrap(
                    spacing: espace,
                    runSpacing: espace + 4,
                    children: [
                      for (final carte in gagnees)
                        SizedBox(
                          width: largeur,
                          child: MiniCarte(
                            carte: carte,
                            famille: catalogue.famille(carte.famille)!,
                            exemplaires: collection.nombre(carte.id),
                            onTap: () => context.push(Routes.carte(carte.id)),
                          ),
                        ),
                    ],
                  );
                },
              ),
            const SizedBox(height: 32),
            if (restants > 0) ...[
              BoutonFanzine(
                libelle: l10n.boosterEncore,
                icone: Icons.style,
                onPressed: () => ref.invalidate(boosterProvider),
              ),
              const SizedBox(height: 18),
            ],
            BoutonFanzine(
              libelle: l10n.boosterVoirAlbum,
              icone: Icons.collections_bookmark,
              fond: Couleurs.rose,
              onPressed: () => context.go(Routes.album),
            ),
            const SizedBox(height: 18),
            BoutonFanzine(
              libelle: l10n.retourAccueil,
              icone: Icons.home,
              fond: Couleurs.blanc,
              compact: true,
              onPressed: () => context.go(Routes.accueil),
            ),
          ],
        ),
      ),
    );
  }
}
