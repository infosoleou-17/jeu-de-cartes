import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:jeu_de_cartes/data/en_ligne/compte_service.dart';

/// Rôle dans un duel : [a] lance le défi et joue en premier, [b] est défié.
enum RoleDuel {
  a,
  b;

  RoleDuel get autre => this == a ? b : a;

  static RoleDuel depuisJson(String valeur) => valeur == 'a' ? a : b;
}

/// Où en est un duel.
enum StatutDuel {
  /// Défi envoyé, pas encore accepté.
  propose,
  enCours,
  fini,
  refuse,
  annule;

  bool get ouvert => this == propose || this == enCours;

  static StatutDuel depuisJson(String valeur) => switch (valeur) {
    'propose' => propose,
    'en_cours' => enCours,
    'fini' => fini,
    'refuse' => refuse,
    _ => annule,
  };
}

/// Un duel dans la liste de « Mon compte ».
@immutable
final class ResumeDuel {
  const ResumeDuel({
    required this.id,
    required this.amiId,
    required this.pseudo,
    required this.role,
    required this.statut,
    required this.monTour,
    this.gagne,
    this.abandon = false,
  });

  factory ResumeDuel.depuisJson(Map<String, dynamic> json) => ResumeDuel(
    id: json['id'] as String,
    amiId: json['ami'] as String,
    pseudo: json['pseudo'] as String,
    role: RoleDuel.depuisJson(json['role'] as String),
    statut: StatutDuel.depuisJson(json['statut'] as String),
    monTour: json['mon_tour'] as bool? ?? false,
    gagne: json['gagne'] as bool?,
    abandon: json['abandon'] as bool? ?? false,
  );

  final String id;
  final String amiId;
  final String pseudo;
  final RoleDuel role;
  final StatutDuel statut;

  /// Au joueur d'agir : accepter le défi ou jouer son tour.
  final bool monTour;

  /// Pour un duel fini : gagné ou perdu.
  final bool? gagne;

  /// Le duel s'est fini par un abandon.
  final bool abandon;
}

/// Tout ce qu'il faut pour rejouer un duel sur le téléphone.
@immutable
final class DonneesDuel {
  const DonneesDuel({
    required this.id,
    required this.moi,
    required this.adversaire,
    required this.graine,
    required this.deckA,
    required this.deckB,
    required this.actions,
    required this.statut,
    required this.aQui,
    this.gagnant,
    this.abandon = false,
  });

  factory DonneesDuel.depuisJson(
    String id,
    Map<String, dynamic> json,
  ) => DonneesDuel(
    id: id,
    moi: RoleDuel.depuisJson(json['role'] as String),
    adversaire: json['pseudo'] as String,
    graine: json['graine'] as int,
    deckA: List.unmodifiable((json['deck_a'] as List<dynamic>).cast<String>()),
    deckB: json['deck_b'] == null
        ? null
        : List.unmodifiable((json['deck_b'] as List<dynamic>).cast<String>()),
    actions: List.unmodifiable(
      (json['actions'] as List<dynamic>).cast<Map<String, dynamic>>(),
    ),
    statut: StatutDuel.depuisJson(json['statut'] as String),
    aQui: RoleDuel.depuisJson(json['a_qui'] as String),
    gagnant: json['gagnant'] == null
        ? null
        : RoleDuel.depuisJson(json['gagnant'] as String),
    abandon: json['abandon'] as bool? ?? false,
  );

  final String id;
  final RoleDuel moi;

  /// Pseudo de l'ami.
  final String adversaire;

  /// Le hasard de la partie : même graine, même partie sur les deux
  /// téléphones.
  final int graine;
  final List<String> deckA;

  /// Null tant que le défi n'est pas accepté.
  final List<String>? deckB;

  /// Actions jouées depuis le début, au format de `ActionCombat`.
  final List<Map<String, dynamic>> actions;
  final StatutDuel statut;
  final RoleDuel aQui;
  final RoleDuel? gagnant;
  final bool abandon;

  bool get aMoi => statut == StatutDuel.enCours && aQui == moi;
}

/// Duels entre amis. Toutes les méthodes lèvent [CompteException].
abstract interface class DuelService {
  /// Défie un ami avec ce deck (20 identifiants de cartes). Renvoie l'id.
  Future<String> defier(String amiId, List<String> deck);

  /// Accepte un défi avec ce deck, ou le refuse si [deck] est null.
  Future<void> repondreDuel(String id, List<String>? deck);

  /// Envoie les actions d'un tour ; [deja] = nombre d'actions déjà connues.
  /// [gagnant] : la partie est finie, avec ce gagnant.
  Future<void> jouerTour(
    String id, {
    required int deja,
    required List<Map<String, Object>> actions,
    RoleDuel? gagnant,
  });

  /// Annule un défi pas encore accepté, ou abandonne la partie.
  Future<void> quitterDuel(String id);

  Future<List<ResumeDuel>> duels();

  Future<DonneesDuel> duel(String id);
}

/// Le service des duels, remplacé au démarrage (voir `main.dart`).
final duelServiceProvider = Provider<DuelService>(
  (ref) => const DuelHorsLigne(),
);

/// Pas de serveur : pas de duels.
final class DuelHorsLigne implements DuelService {
  const DuelHorsLigne();

  Never _horsLigne() => throw const CompteException(ErreurCompte.horsLigne);

  @override
  Future<String> defier(String amiId, List<String> deck) async => _horsLigne();

  @override
  Future<void> repondreDuel(String id, List<String>? deck) async =>
      _horsLigne();

  @override
  Future<void> jouerTour(
    String id, {
    required int deja,
    required List<Map<String, Object>> actions,
    RoleDuel? gagnant,
  }) async => _horsLigne();

  @override
  Future<void> quitterDuel(String id) async => _horsLigne();

  @override
  Future<List<ResumeDuel>> duels() async => const [];

  @override
  Future<DonneesDuel> duel(String id) async => _horsLigne();
}
