import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:jeu_de_cartes/data/donnees_providers.dart';
import 'package:jeu_de_cartes/data/modeles/carte.dart';
import 'package:jeu_de_cartes/features/booster/booster_notifier.dart';
import 'package:jeu_de_cartes/features/booster/tirage.dart';
import 'package:jeu_de_cartes/features/collection/collection_notifier.dart';
import 'package:jeu_de_cartes/features/combat/moteur/action_combat.dart';
import 'package:jeu_de_cartes/features/combat/moteur/deck.dart';
import 'package:jeu_de_cartes/features/combat/moteur/etat_combat.dart';
import 'package:jeu_de_cartes/features/combat/moteur/ia.dart';
import 'package:jeu_de_cartes/features/combat/moteur/moteur_combat.dart';

/// Pause entre deux actions de l'ordinateur, pour qu'on puisse les suivre.
/// Remplacée par zéro dans les tests.
final delaiOrdiProvider = Provider<Duration>(
  (ref) => const Duration(milliseconds: 1100),
);

/// Une question rapide apparaît en moyenne une attaque sur [unSurQuestion].
const int unSurQuestion = 3;

/// L'ordinateur répond juste à la question rapide 6 fois sur 10.
const double reussiteOrdi = 0.6;

/// Attaque en attente de la réponse à la question rapide.
@immutable
final class QuestionRapide {
  const QuestionRapide({
    required this.attaquant,
    required this.indexAttaque,
    required this.uidCible,
  });

  final CarteEnJeu attaquant;
  final int indexAttaque;
  final int uidCible;

  QuestionCarte get question => attaquant.carte.question;
}

/// Ce que l'écran affiche : la partie, et ce que le joueur est en train de
/// choisir.
@immutable
final class VueCombat {
  const VueCombat({
    required this.jeu,
    required this.pretees,
    this.selection,
    this.attaqueChoisie,
    this.question,
    this.critiqueReussi,
    this.ordiJoue = false,
    this.journal = const [],
    this.sequence = 0,
    this.adversaire,
    this.envoiEchoue = false,
  });

  final EtatCombat jeu;

  /// Cartes prêtées pour compléter le deck du joueur.
  final int pretees;

  /// Carte du joueur sélectionnée pour attaquer.
  final int? selection;

  /// Attaque choisie : on attend une cible.
  final int? attaqueChoisie;
  final QuestionRapide? question;

  /// Réponse à la dernière question rapide (null s'il n'y en a pas eu).
  final bool? critiqueReussi;
  final bool ordiJoue;

  /// Derniers événements, le plus récent en premier.
  final List<Evenement> journal;

  /// Augmente à chaque action : l'écran sait qu'il y a du neuf à animer.
  final int sequence;

  /// Pseudo de l'ami en duel ; null contre l'ordinateur.
  final String? adversaire;

  /// Duel : le tour joué n'a pas pu être envoyé (pas de réseau).
  final bool envoiEchoue;

  bool get duel => adversaire != null;

  bool get aMoi =>
      !jeu.termine && jeu.aQui == Camp.joueur && !ordiJoue && question == null;

  VueCombat copier({
    EtatCombat? jeu,
    int? selection,
    int? attaqueChoisie,
    QuestionRapide? question,
    bool? critiqueReussi,
    bool? ordiJoue,
    bool garderChoix = false,
    List<Evenement>? journal,
    int? sequence,
    bool? envoiEchoue,
  }) => VueCombat(
    jeu: jeu ?? this.jeu,
    pretees: pretees,
    selection: garderChoix ? (selection ?? this.selection) : selection,
    attaqueChoisie: garderChoix
        ? (attaqueChoisie ?? this.attaqueChoisie)
        : attaqueChoisie,
    question: question,
    critiqueReussi: critiqueReussi,
    ordiJoue: ordiJoue ?? this.ordiJoue,
    journal: journal ?? this.journal,
    sequence: sequence ?? this.sequence,
    adversaire: adversaire,
    envoiEchoue: envoiEchoue ?? this.envoiEchoue,
  );
}

/// Une partie de « Cliché Battle » contre l'ordinateur.
final NotifierProvider<CombatNotifier, VueCombat?> combatProvider =
    NotifierProvider.autoDispose<CombatNotifier, VueCombat?>(
      CombatNotifier.new,
    );

class CombatNotifier extends Notifier<VueCombat?> {
  late MoteurCombat _moteur;

  MoteurCombat get moteur => _moteur;

  @protected
  set moteur(MoteurCombat moteur) => _moteur = moteur;

  @override
  VueCombat? build() {
    final catalogue = ref.watch(catalogueProvider).value;
    if (catalogue == null) return null;
    _moteur = MoteurCombat(catalogue.types);
    final alea = ref.read(aleaProvider);
    final deckJoueur = deckDuJoueur(
      catalogue,
      ref.read(collectionProvider),
      alea,
    );
    final jeu = _moteur.demarrer(
      deckJoueur: deckJoueur.cartes,
      deckOrdi: deckDeLOrdi(catalogue, alea).cartes,
      alea: alea,
    );
    return VueCombat(
      jeu: jeu,
      pretees: deckJoueur.pretees,
      journal: jeu.evenements,
    );
  }

  /// Le hasard de la prochaine action.
  @protected
  Random aleaAction() => ref.read(aleaProvider);

  /// Joue [action] pour le camp dont c'est le tour.
  @protected
  void jouer(ActionCombat action, {bool? critiqueReussi, bool? ordiJoue}) {
    final vue = state;
    if (vue == null) return;
    _avancer(
      appliquerAction(_moteur, vue.jeu, action, aleaAction()),
      critiqueReussi: critiqueReussi,
      ordiJoue: ordiJoue,
    );
    apresAction(action);
  }

  /// Appelé après chaque action. Ici : l'ordinateur joue après le joueur.
  @protected
  void apresAction(ActionCombat action) {
    final suite = state;
    if (action is FinTourAction &&
        suite != null &&
        !suite.jeu.termine &&
        suite.jeu.aQui == Camp.ordi &&
        !suite.ordiJoue) {
      unawaited(_tourOrdi());
    }
  }

  /// Applique un nouvel état de jeu et garde ses événements au journal.
  void _avancer(EtatCombat jeu, {bool? critiqueReussi, bool? ordiJoue}) {
    final vue = state;
    if (vue == null) return;
    state = vue.copier(
      jeu: jeu,
      critiqueReussi: critiqueReussi,
      ordiJoue: ordiJoue,
      journal: List.unmodifiable(
        [...jeu.evenements.reversed, ...vue.journal].take(8),
      ),
      sequence: vue.sequence + 1,
    );
  }

  // ----------------------------------------------------------- le joueur

  void poser(int indexMain) {
    final vue = state;
    if (vue == null || !vue.aMoi) return;
    if (!_moteur.peutPoser(vue.jeu, Camp.joueur, indexMain)) return;
    jouer(PoserAction(indexMain));
  }

  /// Touche une de ses cartes : la sélectionne (ou la désélectionne).
  void selectionner(int uid) {
    final vue = state;
    if (vue == null || !vue.aMoi) return;
    state = vue.copier(
      selection: vue.selection == uid ? null : uid,
      journal: vue.journal,
    );
  }

  void annulerChoix() {
    final vue = state;
    if (vue == null) return;
    state = vue.copier();
  }

  void choisirAttaque(int index) {
    final vue = state;
    final uid = vue?.selection;
    if (vue == null || uid == null || !vue.aMoi) return;
    if (!_moteur.peutAttaquer(vue.jeu, Camp.joueur, uid, index)) return;
    final cibles = vue.jeu.ordi.terrain;
    state = vue.copier(selection: uid, attaqueChoisie: index);
    // Une seule cible possible : pas besoin de la choisir.
    if (cibles.length == 1) viser(cibles.single.uid);
  }

  void viser(int uidCible) {
    final vue = state;
    final uid = vue?.selection;
    final index = vue?.attaqueChoisie;
    if (vue == null || uid == null || index == null || !vue.aMoi) return;
    final attaquant = vue.jeu.joueur.enJeu(uid);
    if (attaquant == null) return;
    if (ref.read(aleaProvider).nextInt(unSurQuestion) == 0) {
      state = vue.copier(
        question: QuestionRapide(
          attaquant: attaquant,
          indexAttaque: index,
          uidCible: uidCible,
        ),
      );
      return;
    }
    _attaquer(vue, uid, index, uidCible);
  }

  void repondre(ReponseJoueur reponse) {
    final vue = state;
    final question = vue?.question;
    if (vue == null || question == null) return;
    final bonne = estCorrecte(question.question, reponse);
    _attaquer(
      vue,
      question.attaquant.uid,
      question.indexAttaque,
      question.uidCible,
      reponseJuste: bonne,
    );
  }

  /// [reponseJuste] : réponse à la question rapide, s'il y en a eu une.
  void _attaquer(
    VueCombat vue,
    int uid,
    int index,
    int uidCible, {
    bool? reponseJuste,
  }) {
    if (!_moteur.peutAttaquer(vue.jeu, Camp.joueur, uid, index)) return;
    jouer(
      AttaqueAction(
        uidAttaquant: uid,
        indexAttaque: index,
        uidCible: uidCible,
        critique: reponseJuste ?? false,
      ),
      critiqueReussi: reponseJuste,
    );
  }

  /// Fin du tour du joueur : l'ordinateur joue ensuite.
  void finirTour() {
    final vue = state;
    if (vue == null || !vue.aMoi) return;
    jouer(const FinTourAction());
  }

  /// Nouvelle partie, avec de nouveaux decks.
  void rejouer() => ref.invalidateSelf();

  /// Duel : renvoie le tour qui n'a pas pu partir. Rien à faire ici.
  Future<void> reessayer() async {}

  // --------------------------------------------------------- l'ordinateur

  Future<void> _tourOrdi() async {
    final delai = ref.read(delaiOrdiProvider);
    final alea = ref.read(aleaProvider);
    if (state case final vue?) state = vue.copier(ordiJoue: true);
    while (true) {
      await Future<void>.delayed(delai);
      if (!ref.mounted) return;
      final vue = state;
      if (vue == null || vue.jeu.termine) break;
      final jeu = vue.jeu;
      final action = choisirActionIa(_moteur, jeu);
      switch (action) {
        case PoserIa(:final indexMain):
          _avancer(_moteur.poser(jeu, Camp.ordi, indexMain));
        case AttaquerIa(
          :final uidAttaquant,
          :final indexAttaque,
          :final uidCible,
        ):
          final question = alea.nextInt(unSurQuestion) == 0;
          final critique = question && alea.nextDouble() < reussiteOrdi;
          _avancer(
            _moteur.attaquer(
              jeu,
              Camp.ordi,
              uidAttaquant: uidAttaquant,
              indexAttaque: indexAttaque,
              uidCible: uidCible,
              alea: alea,
              critique: critique,
            ),
          );
        case FinirIa():
          _avancer(_moteur.finirTour(jeu), ordiJoue: false);
          return;
      }
    }
    if (state case final vue?) state = vue.copier(ordiJoue: false);
  }
}
