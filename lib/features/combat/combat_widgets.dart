import 'package:flutter/services.dart';
import 'package:jeu_de_cartes/data/modeles/carte.dart';
import 'package:jeu_de_cartes/features/booster/tirage.dart';
import 'package:jeu_de_cartes/features/combat/combat_notifier.dart';
import 'package:jeu_de_cartes/features/combat/moteur/etat_combat.dart';
import 'package:jeu_de_cartes/features/combat/texte_evenement.dart';
import 'package:jeu_de_cartes/l10n/l10n.dart';
import 'package:jeu_de_cartes/theme/app_theme.dart';
import 'package:jeu_de_cartes/theme/couleurs.dart';
import 'package:jeu_de_cartes/widgets/carte/carte_recto.dart';
import 'package:jeu_de_cartes/widgets/carte/morceaux_carte.dart';
import 'package:jeu_de_cartes/widgets/fanzine.dart';
import 'package:material_ui/material_ui.dart';

/// Taille du nom : plus petite si un mot est trop long pour la largeur,
/// pour ne pas le couper au milieu (« Mousquetaires »).
double tailleNom(String nom, double normale) =>
    nom.split(RegExp(r'\s')).any((mot) => mot.length > 11)
    ? normale - 2
    : normale;

/// Hauteur d'une carte sur le terrain.
const double hauteurCombattante = 106;

/// Petit bandeau de type en haut d'une carte de combat.
class _BandeauType extends StatelessWidget {
  const _BandeauType({required this.type});

  final String type;

  @override
  Widget build(BuildContext context) {
    final couleurs = couleursDuType(type);
    final style = TextStyle(
      fontWeight: FontWeight.w800,
      fontSize: 11,
      letterSpacing: 0.5,
      color: couleurs.texte,
    );
    return ColoredBox(
      color: couleurs.fond,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
        child: Text(
          type.toUpperCase(),
          style: style,
          maxLines: 1,
          overflow: TextOverflow.fade,
          softWrap: false,
        ),
      ),
    );
  }
}

/// Barre de points de résistance.
class BarrePv extends StatelessWidget {
  const BarrePv({required this.pv, required this.max, super.key});

  final int pv;
  final int max;

  @override
  Widget build(BuildContext context) {
    final part = max == 0 ? 0.0 : (pv / max).clamp(0.0, 1.0);
    final couleur = part > 0.5
        ? Couleurs.jaune
        : (part > 0.25 ? Couleurs.rose : Couleurs.rouge);
    return Container(
      height: 10,
      decoration: BoxDecoration(
        color: Couleurs.blanc,
        border: Border.all(width: 2),
        borderRadius: BorderRadius.circular(2),
      ),
      child: Align(
        alignment: AlignmentDirectional.centerStart,
        child: AnimatedFractionallySizedBox(
          duration: const Duration(milliseconds: 400),
          curve: Curves.easeOut,
          widthFactor: part,
          heightFactor: 1,
          child: ColoredBox(color: couleur),
        ),
      ),
    );
  }
}

/// Une carte posée sur le terrain.
class CarteCombattante extends StatelessWidget {
  const CarteCombattante({
    required this.carte,
    this.selectionnee = false,
    this.cible = false,
    this.prevision,
    this.efficacite = 0,
    this.endormie = false,
    this.onTap,
    this.onLongPress,
    super.key,
  });

  final CarteEnJeu carte;
  final bool selectionnee;

  /// Mode visée : la carte peut être attaquée.
  final bool cible;

  /// Dégâts prévus si on attaque cette carte.
  final int? prevision;
  final int efficacite;

  /// A déjà attaqué ce tour-ci.
  final bool endormie;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final fond = selectionnee
        ? Couleurs.jaune
        : (cible ? Couleurs.blanc : Couleurs.papier);
    final prevu = prevision;
    final label = [
      l10n.combatPvLong(carte.carte.nom, carte.pv, carte.pvMax, carte.type),
      if (endormie) l10n.combatDejaAttaque,
      if (prevu != null) l10n.combatPrevisionLong(prevu),
    ].join('. ');

    return Semantics(
      button: onTap != null,
      selected: selectionnee,
      label: label,
      excludeSemantics: true,
      onTap: onTap,
      onLongPress: onLongPress,
      child: GestureDetector(
        onTap: onTap,
        onLongPress: onLongPress,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            AnimatedOpacity(
              duration: const Duration(milliseconds: 200),
              opacity: endormie ? 0.55 : 1,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 150),
                height: hauteurCombattante,
                decoration: Fanzine.boite(
                  fond: fond,
                  ombre: selectionnee ? 6 : (cible ? 5 : 3),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(Fanzine.rayon - 1),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _BandeauType(type: carte.type),
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(6, 4, 6, 0),
                          child: Text(
                            carte.carte.nom,
                            style: TextStyle(
                              fontFamily: policeTitres,
                              fontWeight: FontWeight.w800,
                              fontSize: tailleNom(carte.carte.nom, 13.5),
                              height: 1.05,
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(6, 0, 6, 6),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              endormie
                                  ? l10n.combatDejaAttaque
                                  : l10n.combatPv(carte.pv, carte.pvMax),
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 12,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.fade,
                              softWrap: false,
                            ),
                            const SizedBox(height: 3),
                            BarrePv(pv: carte.pv, max: carte.pvMax),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            if (prevu != null)
              PositionedDirectional(
                bottom: -14,
                end: -8,
                child: ExcludeSemantics(
                  child: _PastillePrevision(
                    degats: prevu,
                    efficacite: efficacite,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _PastillePrevision extends StatelessWidget {
  const _PastillePrevision({required this.degats, required this.efficacite});

  final int degats;
  final int efficacite;

  @override
  Widget build(BuildContext context) => Transform.rotate(
    angle: 0.08,
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: Fanzine.boite(
        fond: efficacite > 0
            ? Couleurs.rouge
            : (efficacite < 0 ? Couleurs.blanc : Couleurs.rose),
        ombre: 3,
      ),
      child: Text(
        '${context.l10n.combatPrevision(degats)}'
        '${efficacite > 0 ? ' ▲' : (efficacite < 0 ? ' ▼' : '')}',
        style: const TextStyle(
          fontFamily: policeTitres,
          fontWeight: FontWeight.w800,
          fontSize: 16,
        ),
      ),
    ),
  );
}

/// Emplacement libre sur le terrain.
class EmplacementVide extends StatelessWidget {
  const EmplacementVide({super.key});

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Container(
      height: hauteurCombattante,
      decoration: BoxDecoration(
        border: Border.all(color: Couleurs.encreDouce, width: 2),
        borderRadius: BorderRadius.circular(Fanzine.rayon),
      ),
      child: const Trame(couleur: Color(0x22111111)),
    ),
  );
}

/// Une carte de la main du joueur.
class CarteEnMain extends StatelessWidget {
  const CarteEnMain({
    required this.carte,
    required this.cout,
    required this.jouable,
    required this.onTap,
    required this.onLongPress,
    super.key,
  });

  final Carte carte;
  final int cout;
  final bool jouable;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  @override
  Widget build(BuildContext context) {
    final stats = carte.stats;
    return Semantics(
      button: true,
      enabled: jouable,
      label: context.l10n.combatPoserCout(
        carte.nom,
        cout,
        stats.pv,
        stats.type,
      ),
      excludeSemantics: true,
      onTap: jouable ? onTap : null,
      onLongPress: onLongPress,
      child: GestureDetector(
        onTap: jouable ? onTap : null,
        onLongPress: onLongPress,
        child: AnimatedOpacity(
          duration: const Duration(milliseconds: 200),
          opacity: jouable ? 1 : 0.45,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              _corpsEnMain(context),
              if (carte.rarete == Rarete.actu)
                PositionedDirectional(
                  top: -10,
                  end: -6,
                  child: Autocollant(
                    texte: nomRarete(context, Rarete.actu),
                    fond: Couleurs.rouge,
                    angle: 0.08,
                    taille: 12,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _corpsEnMain(BuildContext context) {
    final stats = carte.stats;
    return Container(
      width: 104,
      height: 106,
      decoration: Fanzine.boite(ombre: jouable ? 4 : 2),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(Fanzine.rayon - 1),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _BandeauType(type: stats.type),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(6, 4, 6, 0),
                child: Text(
                  carte.nom,
                  style: TextStyle(
                    fontFamily: policeTitres,
                    fontWeight: FontWeight.w800,
                    fontSize: tailleNom(carte.nom, 13),
                    height: 1.05,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(6, 0, 6, 6),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2,
                    ),
                    decoration: Fanzine.boite(fond: Couleurs.jaune, ombre: 0),
                    child: Text(
                      context.l10n.combatBudget(cout),
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 13,
                      ),
                    ),
                  ),
                  const Spacer(),
                  Text(
                    '${stats.pv} PV',
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Score des deux camps.
class BandeauScore extends StatelessWidget {
  const BandeauScore({required this.jeu, required this.adversaire, super.key});

  final EtatCombat jeu;

  /// « L'ordi » ou le pseudo de l'ami.
  final String adversaire;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    Widget score(String qui, int kos, Color fond) => Semantics(
      label: l10n.combatKoLong(qui, kos, ReglesCombat.koPourGagner),
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: Fanzine.boite(fond: fond, ombre: 3),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: Text(
                qui.toUpperCase(),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: policeTitres,
                  fontWeight: FontWeight.w800,
                  fontSize: 15,
                  color: encreSur(fond),
                ),
              ),
            ),
            const SizedBox(width: 8),
            for (var i = 0; i < ReglesCombat.koPourGagner; i++)
              Padding(
                padding: const EdgeInsetsDirectional.only(start: 3),
                child: Icon(
                  i < kos ? Icons.star : Icons.star_border,
                  size: 20,
                  color: encreSur(fond),
                ),
              ),
          ],
        ),
      ),
    );
    return Row(
      children: [
        score(l10n.combatToi, jeu.joueur.kos, Couleurs.jaune),
        const SizedBox(width: 10),
        Expanded(
          child: Align(
            alignment: AlignmentDirectional.centerEnd,
            child: score(adversaire, jeu.ordi.kos, Couleurs.encre),
          ),
        ),
      ],
    );
  }
}

/// Règle Actu en cours.
class BandeauActu extends StatelessWidget {
  const BandeauActu({required this.actu, super.key});

  final ActuActive actu;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Semantics(
      liveRegion: true,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(10, 6, 10, 8),
        decoration: Fanzine.boite(fond: Couleurs.rouge, ombre: 3),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              l10n.combatRegleActuTitre(actu.carte.nom).toUpperCase(),
              style: const TextStyle(
                fontFamily: policeTitres,
                fontWeight: FontWeight.w800,
                fontSize: 13,
              ),
            ),
            Text(
              texteRegle(l10n, actu.regle),
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ],
        ),
      ),
    );
  }
}

/// Les deux attaques de la carte sélectionnée.
class PanneauAttaques extends StatelessWidget {
  const PanneauAttaques({
    required this.carte,
    required this.peutAttaquer,
    required this.onChoisir,
    required this.onAnnuler,
    super.key,
  });

  final CarteEnJeu carte;
  final bool Function(int index) peutAttaquer;
  final ValueChanged<int> onChoisir;
  final VoidCallback onAnnuler;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final attaques = carte.carte.stats.attaques;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                l10n.combatChoisisAttaque,
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
            TextButton(
              style: TextButton.styleFrom(
                minimumSize: const Size(Fanzine.cibleMin, Fanzine.cibleMin),
                foregroundColor: Couleurs.encre,
              ),
              onPressed: onAnnuler,
              child: Text(
                l10n.combatAnnuler,
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  decoration: TextDecoration.underline,
                ),
              ),
            ),
          ],
        ),
        for (var i = 0; i < attaques.length; i++) ...[
          if (i > 0) const SizedBox(height: 10),
          _BoutonAttaque(
            attaque: attaques[i],
            onPressed: peutAttaquer(i) ? () => onChoisir(i) : null,
          ),
        ],
      ],
    );
  }
}

class _BoutonAttaque extends StatelessWidget {
  const _BoutonAttaque({required this.attaque, required this.onPressed});

  final Attaque attaque;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final actif = onPressed != null;
    final effet = attaque.effet;
    final info = l10n.combatAttaqueInfo(attaque.cout, attaque.degats);
    return Semantics(
      button: true,
      enabled: actif,
      label: [attaque.nom, info, ?effet].join('. '),
      excludeSemantics: true,
      onTap: onPressed,
      child: GestureDetector(
        onTap: onPressed,
        child: Opacity(
          opacity: actif ? 1 : 0.45,
          child: Container(
            constraints: const BoxConstraints(minHeight: Fanzine.cibleMin),
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
            decoration: Fanzine.boite(
              fond: actif ? Couleurs.rose : Couleurs.papier,
              ombre: actif ? 4 : 0,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        attaque.nom.toUpperCase(),
                        style: const TextStyle(
                          fontFamily: policeTitres,
                          fontWeight: FontWeight.w800,
                          fontSize: 16,
                        ),
                      ),
                    ),
                    Text(
                      info,
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                  ],
                ),
                if (effet != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    effet,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// La question rapide : bonne réponse = coup critique.
class PanneauQuestion extends StatelessWidget {
  const PanneauQuestion({
    required this.question,
    required this.onRepondre,
    super.key,
  });

  final QuestionRapide question;
  final ValueChanged<ReponseJoueur> onRepondre;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final textes = Theme.of(context).textTheme;
    final q = question.question;
    void repondre(ReponseJoueur r) {
      HapticFeedback.selectionClick().ignore();
      onRepondre(r);
    }

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 18),
      decoration: Fanzine.boite(fond: Couleurs.papier),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: Text(
              l10n.combatQuestionTitre.toUpperCase(),
              style: textes.headlineSmall,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            l10n.combatQuestionAide,
            style: textes.bodyMedium?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 10),
          Text(
            q.texte,
            style: textes.bodyLarge?.copyWith(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              height: 1.25,
            ),
          ),
          const SizedBox(height: 14),
          ...switch (q) {
            QuestionVraiFaux() => [
              Row(
                children: [
                  Expanded(
                    child: BoutonFanzine(
                      libelle: l10n.boosterVrai,
                      onPressed: () => repondre(const ReponseVraiFaux(true)),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: BoutonFanzine(
                      libelle: l10n.boosterFaux,
                      fond: Couleurs.rose,
                      onPressed: () => repondre(const ReponseVraiFaux(false)),
                    ),
                  ),
                ],
              ),
            ],
            QuestionChoix(:final choix) => [
              for (var i = 0; i < choix.length; i++) ...[
                if (i > 0) const SizedBox(height: 10),
                BoutonFanzine(
                  libelle: choix[i],
                  majuscules: false,
                  compact: true,
                  fond: Couleurs.blanc,
                  onPressed: () => repondre(ReponseChoix(i)),
                ),
              ],
            ],
          },
        ],
      ),
    );
  }
}

/// Écran de fin : victoire ou défaite.
class FinDePartie extends StatelessWidget {
  const FinDePartie({
    required this.jeu,
    required this.adversaire,
    required this.adversaireMaj,
    required this.onRejouer,
    required this.onAccueil,
    this.texte,
    this.libelleRetour,
    super.key,
  });

  final EtatCombat jeu;

  /// L'adversaire en milieu et en début de phrase.
  final String adversaire;
  final String adversaireMaj;

  /// Null : pas de bouton « Rejouer » (duel).
  final VoidCallback? onRejouer;
  final VoidCallback onAccueil;

  /// Remplace le texte habituel (par exemple après un abandon).
  final String? texte;
  final String? libelleRetour;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final textes = Theme.of(context).textTheme;
    final victoire = jeu.gagnant == Camp.joueur;
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 20),
      decoration: Fanzine.boite(
        fond: victoire ? Couleurs.jaune : Couleurs.rose,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            liveRegion: true,
            child: Text(
              (victoire ? l10n.combatVictoire : l10n.combatDefaite)
                  .toUpperCase(),
              style: textes.displaySmall,
              textAlign: TextAlign.center,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            texte ??
                (victoire
                    ? l10n.combatVictoireTexte(jeu.joueur.kos, adversaire)
                    : l10n.combatDefaiteTexte(jeu.ordi.kos, adversaireMaj)),
            style: textes.bodyLarge?.copyWith(fontWeight: FontWeight.w700),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 18),
          if (onRejouer case final rejouer?) ...[
            BoutonFanzine(
              libelle: l10n.combatRejouer,
              icone: Icons.replay,
              fond: Couleurs.blanc,
              onPressed: rejouer,
            ),
            const SizedBox(height: 14),
          ],
          BoutonFanzine(
            libelle: libelleRetour ?? l10n.retourAccueil,
            compact: true,
            fond: Couleurs.papier,
            onPressed: onAccueil,
          ),
        ],
      ),
    );
  }
}

/// Fiche complète d'une carte, pour la lire pendant la partie.
Future<void> montrerFiche(BuildContext context, Carte carte, Famille famille) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Couleurs.papier,
      showDragHandle: true,
      builder: (context) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.85,
        maxChildSize: 0.95,
        builder: (context, controleur) => SingleChildScrollView(
          controller: controleur,
          padding: const EdgeInsets.fromLTRB(20, 0, 27, 32),
          child: LargeurMobile(
            child: CarteRecto(carte: carte, famille: famille),
          ),
        ),
      ),
    );
