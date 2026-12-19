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

  /// Un profil existe déjà sur cet appareil.
  dejaCree,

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

  Future<Collection?> lireCollection();

  Future<void> ecrireCollection(Collection collection);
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
  Future<Collection?> lireCollection() async => null;

  @override
  Future<void> ecrireCollection(Collection collection) async {}
}

/// Règle du pseudo, la même que sur le serveur : 3 à 16 lettres, chiffres,
/// tirets ou soulignés.
final RegExp reglePseudo = RegExp(
  r'^[A-Za-z0-9ÀÂÄÇÉÈÊËÎÏÔÖÙÛÜàâäçéèêëîïôöùûü_-]{3,16}$',
);
