import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:jeu_de_cartes/data/modeles/collection.dart';

/// Le profil en ligne du joueur : un pseudo et un code ami, rien d'autre.
@immutable
final class Profil {
  const Profil({required this.id, required this.pseudo, required this.codeAmi});

  factory Profil.depuisJson(Map<String, dynamic> json) => Profil(
    id: json['id'] as String,
    pseudo: json['pseudo'] as String,
    codeAmi: json['code_ami'] as String,
  );

  final String id;
  final String pseudo;

  /// Code à donner à ses amis pour qu'ils l'ajoutent, ex. « BAKO-4821 ».
  final String codeAmi;
}

/// Un ami, tel que le serveur le montre : son pseudo et la taille de sa
/// collection, jamais ses autres données.
@immutable
final class Ami {
  const Ami({
    required this.id,
    required this.pseudo,
    required this.codeAmi,
    required this.cartes,
  });

  factory Ami.depuisJson(Map<String, dynamic> json) => Ami(
    id: json['id'] as String,
    pseudo: json['pseudo'] as String,
    codeAmi: json['code_ami'] as String,
    cartes: json['cartes'] as int? ?? 0,
  );

  final String id;
  final String pseudo;
  final String codeAmi;

  /// Nombre de cartes différentes dans sa collection.
  final int cartes;
}

/// État d'un échange.
enum StatutEchange {
  enAttente,
  accepte,
  refuse,
  annule,

  /// Accepté trop tard : un des doubles n'existait plus.
  impossible;

  static StatutEchange depuisJson(String valeur) => switch (valeur) {
    'en_attente' => enAttente,
    'accepte' => accepte,
    'refuse' => refuse,
    'annule' => annule,
    _ => impossible,
  };
}

/// Un échange proposé ou reçu, vu par le joueur connecté.
@immutable
final class Echange {
  const Echange({
    required this.id,
    required this.recu,
    required this.amiId,
    required this.pseudo,
    required this.carteDonnee,
    required this.carteDemandee,
    required this.statut,
  });

  factory Echange.depuisJson(Map<String, dynamic> json) => Echange(
    id: json['id'] as String,
    recu: json['recu'] as bool,
    amiId: json['ami'] as String,
    pseudo: json['pseudo'] as String,
    carteDonnee: json['carte_donnee'] as String,
    carteDemandee: json['carte_demandee'] as String,
    statut: StatutEchange.depuisJson(json['statut'] as String),
  );

  final String id;

  /// Vrai si c'est l'ami qui propose (au joueur de répondre).
  final bool recu;
  final String amiId;

  /// Pseudo de l'ami.
  final String pseudo;

  /// Carte que donne celui qui propose.
  final String carteDonnee;

  /// Carte que demande celui qui propose.
  final String carteDemandee;
  final StatutEchange statut;

  bool get enAttente => statut == StatutEchange.enAttente;
}

/// Ce qui peut mal tourner avec le compte en ligne.
enum ErreurCompte {
  /// Pas d'internet, ou serveur injoignable.
  horsLigne,

  /// Pseudo refusé (longueur ou caractères).
  pseudoInvalide,

  /// Code ami ou code de sauvegarde introuvable.
  codeInconnu,

  /// On a tapé son propre code ami.
  propreCode,

  /// La carte n'est plus en double (ou déjà promise dans un autre échange).
  pasUnDouble,

  /// Trop de propositions d'échange en attente.
  tropDePropositions,

  /// Un profil existe déjà sur cet appareil.
  dejaCree,

  /// Trop de duels ouverts en même temps.
  tropDeDuels,

  /// L'ami a joué entre-temps : il faut recharger la partie.
  pasTonTour,

  /// Duel terminé, annulé ou inconnu.
  duelIntrouvable,

  inconnue,
}

/// Erreur typée renvoyée par [CompteService].
final class CompteException implements Exception {
  const CompteException(this.erreur);

  final ErreurCompte erreur;

  @override
  String toString() => 'CompteException(${erreur.name})';
}

/// Accès au compte en ligne. Toutes les méthodes lèvent [CompteException]
/// en cas de problème.
abstract interface class CompteService {
  /// Profil de cet appareil, ou null s'il n'y en a pas encore.
  Future<Profil?> profilActuel();

  Future<Profil> creer(String pseudo);

  /// Nouveau code de sauvegarde : l'ancien ne marche plus.
  Future<String> genererCodeSauvegarde();

  /// Retrouve un compte sur cet appareil grâce à son code de sauvegarde.
  Future<Profil> restaurer(String code);

  Future<Ami> ajouterAmi(String codeAmi);

  Future<List<Ami>> amis();

  Future<void> retirerAmi(String id);

  /// Supprime le compte et toutes ses données en ligne.
  Future<void> supprimerCompte();

  /// Envoie la collection ; le serveur la fusionne avec la sienne et renvoie
  /// le résultat (avec les échanges acceptés entre-temps).
  Future<Collection?> enregistrerCollection(Collection collection);

  /// Doubles d'un ami : carte → nombre d'exemplaires.
  Future<Map<String, int>> doublesDe(String amiId);

  Future<void> proposerEchange({
    required String amiId,
    required String carteDonnee,
    required String carteDemandee,
  });

  /// Accepte ou refuse un échange reçu. Renvoie son nouvel état.
  Future<StatutEchange> repondreEchange(String id, {required bool accepter});

  Future<void> annulerEchange(String id);

  Future<List<Echange>> echanges();
}

/// Le service du compte. Remplacé au démarrage de l'appli (voir `main.dart`)
/// et dans les tests.
final compteServiceProvider = Provider<CompteService>(
  (ref) => const CompteHorsLigne(),
);

/// Service utilisé quand le serveur n'a pas pu être joint au démarrage : le
/// jeu reste jouable, seul le compte en ligne est indisponible.
final class CompteHorsLigne implements CompteService {
  const CompteHorsLigne();

  Never _horsLigne() => throw const CompteException(ErreurCompte.horsLigne);

  @override
  Future<Profil?> profilActuel() async => null;

  @override
  Future<Profil> creer(String pseudo) async => _horsLigne();

  @override
  Future<String> genererCodeSauvegarde() async => _horsLigne();

  @override
  Future<Profil> restaurer(String code) async => _horsLigne();

  @override
  Future<Ami> ajouterAmi(String codeAmi) async => _horsLigne();

  @override
  Future<List<Ami>> amis() async => const [];

  @override
  Future<void> retirerAmi(String id) async => _horsLigne();

  @override
  Future<void> supprimerCompte() async => _horsLigne();

  @override
  Future<Collection?> enregistrerCollection(Collection collection) async =>
      null;

  @override
  Future<Map<String, int>> doublesDe(String amiId) async => _horsLigne();

  @override
  Future<void> proposerEchange({
    required String amiId,
    required String carteDonnee,
    required String carteDemandee,
  }) async => _horsLigne();

  @override
  Future<StatutEchange> repondreEchange(
    String id, {
    required bool accepter,
  }) async => _horsLigne();

  @override
  Future<void> annulerEchange(String id) async => _horsLigne();

  @override
  Future<List<Echange>> echanges() async => const [];
}

/// Règle du pseudo, la même que sur le serveur : 3 à 16 lettres, chiffres,
/// tirets ou soulignés.
final RegExp reglePseudo = RegExp(
  r'^[A-Za-z0-9ÀÂÄÇÉÈÊËÎÏÔÖÙÛÜàâäçéèêëîïôöùûü_-]{3,16}$',
);
