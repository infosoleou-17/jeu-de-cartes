import 'dart:async';

import 'package:flame/game.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:jeu_de_cartes/data/donnees_providers.dart';
import 'package:jeu_de_cartes/data/modeles/carte.dart';
import 'package:jeu_de_cartes/features/combat/combat_game.dart';
import 'package:jeu_de_cartes/features/combat/combat_notifier.dart';
import 'package:jeu_de_cartes/features/combat/combat_widgets.dart';
import 'package:jeu_de_cartes/features/combat/moteur/etat_combat.dart';
import 'package:jeu_de_cartes/features/combat/texte_evenement.dart';
import 'package:jeu_de_cartes/l10n/l10n.dart';
import 'package:jeu_de_cartes/routing/routes.dart';
import 'package:jeu_de_cartes/theme/couleurs.dart';
import 'package:jeu_de_cartes/widgets/etats.dart';
import 'package:jeu_de_cartes/widgets/fanzine.dart';
import 'package:material_ui/material_ui.dart';

/// « Cliché Battle » : une partie contre l'ordinateur.
class CombatScreen extends ConsumerWidget {
  const CombatScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final catalogue = ref.watch(catalogueProvider);
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.combatTitre.toUpperCase()),
        leading: IconButton(
          tooltip: l10n.combatFermer,
          icon: const Icon(Icons.close, size: 30),
          onPressed: () =>
              context.canPop() ? context.pop() : context.go(Routes.accueil),
        ),
        actions: [
          if (catalogue case AsyncData(:final value))
            IconButton(
              tooltip: l10n.combatRegles,
              icon: const Icon(Icons.help_outline, size: 30),
              onPressed: () => montrerRegles(context, value),
            ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: switch (catalogue) {
          AsyncData(:final value) => PlateauCombat(
            catalogue: value,
            fournisseur: combatProvider,
          ),
          AsyncError() => EcranErreur(
            onReessayer: () => ref.invalidate(catalogueProvider),
          ),
          _ => const EcranChargement(),
        },
      ),
    );
  }
}

/// Les règles du combat, en bas de l'écran. [adversaire] : pseudo de l'ami
/// en duel.
Future<void> montrerRegles(
  BuildContext context,
  Catalogue catalogue, {
  String? adversaire,
}) {
  final l10n = context.l10n;
  final regles = [
    l10n.combatRegleBudget(
      ReglesCombat.budgetDuTour(1),
      ReglesCombat.budgetMax,
    ),
    l10n.combatReglePoser(ReglesCombat.terrainMax),
    l10n.combatRegleAttaquer,
    l10n.combatRegleTypes,
    l10n.combatRegleActu,
    l10n.combatRegleQuestion,
    l10n.combatRegleVictoire(
      ReglesCombat.koPourGagner,
      adversaire ?? l10n.combatLOrdi,
    ),
  ];
  final types = [
    for (final MapEntry(:key, :value) in catalogue.types.entries)
      l10n.combatRegleTypeBat(key, value.fortContre),
  ];
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Couleurs.papier,
    showDragHandle: true,
    builder: (context) {
      final textes = Theme.of(context).textTheme;
      return SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
        child: LargeurMobile(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Semantics(
                header: true,
                child: Text(
                  l10n.combatReglesTitre.toUpperCase(),
                  style: textes.headlineSmall,
                ),
              ),
              const SizedBox(height: 12),
              for (final (i, regle) in regles.indexed) ...[
                Text('${i + 1}. $regle', style: textes.bodyLarge),
                if (i == 3) ...[
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final t in types)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: Fanzine.boite(ombre: 2),
                          child: Text(
                            t,
                            style: const TextStyle(fontWeight: FontWeight.w800),
                          ),
                        ),
                    ],
                  ),
                ],
                const SizedBox(height: 10),
              ],
              const SizedBox(height: 8),
              BoutonFanzine(
                libelle: l10n.combatOk,
                onPressed: () => Navigator.of(context).pop(),
              ),
            ],
          ),
        ),
      );
    },
  );
}

/// Source d'une partie : contre l'ordinateur ou en duel.
typedef FournisseurCombat = NotifierProvider<CombatNotifier, VueCombat?>;

/// Nom de l'adversaire en milieu de phrase : « l'ordi » ou un pseudo.
String nomAdversaire(AppLocalizations l10n, VueCombat vue) =>
    vue.adversaire ?? l10n.combatLOrdi;

/// Le même, en début de phrase.
String nomAdversaireMaj(AppLocalizations l10n, VueCombat vue) {
  final nom = nomAdversaire(l10n, vue);
  return nom.isEmpty ? nom : nom[0].toUpperCase() + nom.substring(1);
}

/// Le plateau de jeu : les deux camps, le journal, les commandes et la main.
class PlateauCombat extends ConsumerStatefulWidget {
  const PlateauCombat({
    required this.catalogue,
    required this.fournisseur,
    this.onQuitter,
    this.texteFin,
    this.libelleQuitter,
    super.key,
  });

  final Catalogue catalogue;
  final FournisseurCombat fournisseur;

  /// Duel : bouton de fin de partie (pas de « Rejouer »).
  final VoidCallback? onQuitter;

  /// Duel : texte et bouton de l'écran de fin.
  final String? texteFin;
  final String? libelleQuitter;

  @override
  ConsumerState<PlateauCombat> createState() => _PlateauState();
}

class _PlateauState extends ConsumerState<PlateauCombat> {
  EffetsCombatGame? _effets;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _effets ??= EffetsCombatGame(
      animationsReduites: MediaQuery.disableAnimationsOf(context),
    );
  }

  /// Anime ce qui vient de se passer : bulle, confettis, vibration.
  void _animer(VueCombat vue) {
    final effets = _effets;
    if (effets == null) return;
    final l10n = context.l10n;
    final evenements = vue.jeu.evenements;
    final ko = evenements.whereType<EvKo>().firstOrNull;
    final attaque = evenements.whereType<EvAttaque>().firstOrNull;
    if (attaque == null && ko == null) return;
    // La bulle apparaît du côté de la carte touchée.
    final hauteur = (attaque?.camp ?? ko!.camp) == Camp.joueur ? 0.3 : 0.62;
    if (ko != null) {
      HapticFeedback.heavyImpact().ignore();
      effets.impact(l10n.combatKoBulle, explosion: true, hauteur: hauteur);
      return;
    }
    final texte = switch (attaque!.issue) {
      Issue.touche =>
        attaque.critique ? l10n.combatCritiqueBulle : l10n.combatBam,
      Issue.rate => l10n.combatRateBulle,
      Issue.bloque => l10n.combatBloqueBulle,
      Issue.renvoye => l10n.combatHopBulle,
    };
    HapticFeedback.mediumImpact().ignore();
    effets.impact(texte, hauteur: hauteur);
  }

  void _fiche(Carte carte) {
    final famille = widget.catalogue.famille(carte.famille);
    if (famille == null) return;
    montrerFiche(context, carte, famille).ignore();
  }

  @override
  Widget build(BuildContext context) {
    final fournisseur = widget.fournisseur;
    ref.listen(fournisseur, (avant, apres) {
      if (apres != null && apres.sequence != (avant?.sequence ?? 0)) {
        _animer(apres);
      }
    });
    final vue = ref.watch(fournisseur);
    if (vue == null) return const EcranChargement();
    final notifier = ref.read(fournisseur.notifier);
    final jeu = vue.jeu;
    final question = vue.question;

    return Stack(
      children: [
        SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 4, 20, 24),
          child: LargeurMobile(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                BandeauScore(
                  jeu: jeu,
                  adversaire: nomAdversaireMaj(context.l10n, vue),
                ),
                if (jeu.actu case final actu?) ...[
                  const SizedBox(height: 10),
                  BandeauActu(actu: actu),
                ],
                const SizedBox(height: 8),
                _CampOrdi(fournisseur: fournisseur, vue: vue, onFiche: _fiche),
                const SizedBox(height: 8),
                _Journal(vue: vue),
                const SizedBox(height: 8),
                _CampJoueur(
                  fournisseur: fournisseur,
                  vue: vue,
                  onFiche: _fiche,
                ),
                const SizedBox(height: 12),
                _Commandes(fournisseur: fournisseur, vue: vue),
                const SizedBox(height: 12),
                _Main(fournisseur: fournisseur, vue: vue, onFiche: _fiche),
              ],
            ),
          ),
        ),
        Positioned.fill(
          child: IgnorePointer(child: GameWidget(game: _effets!)),
        ),
        if (question != null || (jeu.termine && !vue.envoiEchoue))
          Positioned.fill(
            child: ColoredBox(
              color: const Color(0x99111111),
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(20),
                  child: LargeurMobile(
                    child: question != null
                        ? PanneauQuestion(
                            question: question,
                            onRepondre: notifier.repondre,
                          )
                        : FinDePartie(
                            jeu: jeu,
                            adversaire: nomAdversaire(context.l10n, vue),
                            adversaireMaj: nomAdversaireMaj(context.l10n, vue),
                            onRejouer: vue.duel ? null : notifier.rejouer,
                            onAccueil:
                                widget.onQuitter ??
                                () => context.go(Routes.accueil),
                            texte: widget.texteFin,
                            libelleRetour: widget.libelleQuitter,
                          ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// Le camp de l'ordinateur, en haut.
class _CampOrdi extends ConsumerWidget {
  const _CampOrdi({
    required this.fournisseur,
    required this.vue,
    required this.onFiche,
  });

  final FournisseurCombat fournisseur;
  final VueCombat vue;
  final ValueChanged<Carte> onFiche;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final jeu = vue.jeu;
    final cote = jeu.ordi;
    final notifier = ref.read(fournisseur.notifier);
    final moteur = notifier.moteur;
    final enVisee = vue.attaqueChoisie != null && vue.aMoi;
    final attaquant = vue.selection == null
        ? null
        : jeu.joueur.enJeu(vue.selection!);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          '${nomAdversaireMaj(l10n, vue)} · '
          '${l10n.combatMainOrdi(cote.main.length)} · '
          '${l10n.combatPioche(cote.pioche.length)}',
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 6),
        _Rangee(
          cartes: [
            for (final c in cote.terrain)
              CarteCombattante(
                key: ValueKey(c.uid),
                carte: c,
                cible: enVisee,
                prevision: enVisee && attaquant != null
                    ? moteur.degatsPrevus(
                        jeu,
                        Camp.joueur,
                        attaquant,
                        attaquant.carte.stats.attaques[vue.attaqueChoisie!],
                        c,
                      )
                    : null,
                efficacite: attaquant == null
                    ? 0
                    : moteur.efficacite(attaquant.type, c.type),
                onTap: enVisee ? () => notifier.viser(c.uid) : null,
                onLongPress: () => onFiche(c.carte),
              ),
          ],
        ),
      ],
    );
  }
}

/// Ton camp, au milieu.
class _CampJoueur extends ConsumerWidget {
  const _CampJoueur({
    required this.fournisseur,
    required this.vue,
    required this.onFiche,
  });

  final FournisseurCombat fournisseur;
  final VueCombat vue;
  final ValueChanged<Carte> onFiche;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notifier = ref.read(fournisseur.notifier);
    return _Rangee(
      cartes: [
        for (final c in vue.jeu.joueur.terrain)
          CarteCombattante(
            key: ValueKey(c.uid),
            carte: c,
            selectionnee: vue.selection == c.uid,
            endormie: c.aAttaque,
            onTap: vue.aMoi && !c.aAttaque
                ? () {
                    HapticFeedback.selectionClick().ignore();
                    notifier.selectionner(c.uid);
                  }
                : null,
            onLongPress: () => onFiche(c.carte),
          ),
      ],
    );
  }
}

/// Trois emplacements côte à côte, remplis ou vides.
class _Rangee extends StatelessWidget {
  const _Rangee({required this.cartes});

  final List<Widget> cartes;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      for (var i = 0; i < ReglesCombat.terrainMax; i++) ...[
        if (i > 0) const SizedBox(width: 10),
        Expanded(
          child: i < cartes.length ? cartes[i] : const EmplacementVide(),
        ),
      ],
    ],
  );
}

/// Les dernières actions, en toutes lettres.
class _Journal extends StatelessWidget {
  const _Journal({required this.vue});

  final VueCombat vue;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final lignes = [
      if (vue.critiqueReussi == true)
        l10n.combatCritiqueOui
      else if (vue.critiqueReussi == false)
        l10n.combatCritiqueNon,
      for (final ev in vue.journal)
        ?texteEvenement(l10n, ev, nomAdversaire(l10n, vue)),
    ].take(2).toList();
    return Semantics(
      liveRegion: true,
      child: Container(
        constraints: const BoxConstraints(minHeight: 52),
        padding: const EdgeInsets.fromLTRB(10, 6, 10, 6),
        decoration: Fanzine.boite(ombre: 0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final (i, ligne) in lignes.indexed)
              Padding(
                padding: const EdgeInsets.only(bottom: 2),
                child: Text(
                  ligne,
                  style: TextStyle(
                    fontWeight: i == 0 ? FontWeight.w800 : FontWeight.w500,
                    fontSize: i == 0 ? 15 : 13,
                    color: i == 0 ? Couleurs.encre : Couleurs.encreDouce,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Budget, attaques de la carte choisie et fin du tour.
class _Commandes extends ConsumerWidget {
  const _Commandes({required this.fournisseur, required this.vue});

  final FournisseurCombat fournisseur;
  final VueCombat vue;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final notifier = ref.read(fournisseur.notifier);
    final jeu = vue.jeu;
    final selection = vue.selection == null
        ? null
        : jeu.joueur.enJeu(vue.selection!);

    if (vue.aMoi && selection != null && vue.attaqueChoisie != null) {
      return Row(
        children: [
          Expanded(
            child: Text(
              l10n.combatChoisisCible(nomAdversaire(l10n, vue)),
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ),
          TextButton(
            style: TextButton.styleFrom(
              minimumSize: const Size(Fanzine.cibleMin, Fanzine.cibleMin),
              foregroundColor: Couleurs.encre,
            ),
            onPressed: notifier.annulerChoix,
            child: Text(
              l10n.combatAnnuler,
              style: const TextStyle(
                fontWeight: FontWeight.w700,
                decoration: TextDecoration.underline,
              ),
            ),
          ),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (vue.aMoi && selection != null) ...[
          PanneauAttaques(
            carte: selection,
            peutAttaquer: (i) => notifier.moteur.peutAttaquer(
              jeu,
              Camp.joueur,
              selection.uid,
              i,
            ),
            onChoisir: notifier.choisirAttaque,
            onAnnuler: notifier.annulerChoix,
          ),
          const SizedBox(height: 14),
        ],
        Row(
          children: [
            Semantics(
              label: l10n.combatBudgetLong(jeu.joueur.budget),
              excludeSemantics: true,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                decoration: Fanzine.boite(fond: Couleurs.jaune, ombre: 3),
                child: Row(
                  children: [
                    const Icon(Icons.euro, size: 22),
                    const SizedBox(width: 4),
                    Text(
                      '${jeu.joueur.budget}',
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: vue.envoiEchoue
                  ? BoutonFanzine(
                      libelle: l10n.duelRenvoyer,
                      compact: true,
                      icone: Icons.refresh,
                      onPressed: () => unawaited(notifier.reessayer()),
                    )
                  : BoutonFanzine(
                      libelle: switch (vue) {
                        VueCombat(ordiJoue: true, duel: true) => l10n.duelEnvoi,
                        VueCombat(ordiJoue: true) => l10n.combatTourOrdi(
                          nomAdversaireMaj(l10n, vue),
                        ),
                        VueCombat(duel: true, aMoi: false) when !jeu.termine =>
                          l10n.combatTourOrdi(nomAdversaireMaj(l10n, vue)),
                        _ => l10n.combatFinTour,
                      },
                      compact: true,
                      fond: Couleurs.bleu,
                      icone: vue.aMoi ? Icons.skip_next : Icons.hourglass_top,
                      onPressed: vue.aMoi ? notifier.finirTour : null,
                    ),
            ),
          ],
        ),
        if (vue.aMoi && selection == null && jeu.joueur.terrain.isEmpty) ...[
          const SizedBox(height: 8),
          Text(
            l10n.combatAide,
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
        ],
      ],
    );
  }
}

/// Ta main, en bas : touche une carte pour la poser.
class _Main extends ConsumerWidget {
  const _Main({
    required this.fournisseur,
    required this.vue,
    required this.onFiche,
  });

  final FournisseurCombat fournisseur;
  final VueCombat vue;
  final ValueChanged<Carte> onFiche;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final notifier = ref.read(fournisseur.notifier);
    final jeu = vue.jeu;
    final main = jeu.joueur.main;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          '${l10n.combatTaMain} · '
          '${l10n.combatPioche(jeu.joueur.pioche.length)}',
          style: const TextStyle(fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 8),
        if (main.isEmpty)
          Text(l10n.combatMainVide)
        else
          SizedBox(
            height: 112,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              clipBehavior: Clip.none,
              itemCount: main.length,
              separatorBuilder: (_, _) => const SizedBox(width: 12),
              itemBuilder: (context, i) => CarteEnMain(
                carte: main[i],
                cout: notifier.moteur.coutPose(jeu, main[i]),
                jouable:
                    vue.aMoi && notifier.moteur.peutPoser(jeu, Camp.joueur, i),
                onTap: () {
                  HapticFeedback.selectionClick().ignore();
                  notifier.poser(i);
                },
                onLongPress: () => onFiche(main[i]),
              ),
            ),
          ),
        if (vue.pretees > 0 && jeu.tour <= 2) ...[
          const SizedBox(height: 10),
          Text(
            l10n.combatPretees(vue.pretees),
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
          ),
        ],
      ],
    );
  }
}
