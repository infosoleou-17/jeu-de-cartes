/// Modèle des données de jeu, lu depuis `assets/data/cartes.json`.
///
/// Aucun texte de carte n'est écrit dans le code : tout vient du fichier JSON,
/// pour pouvoir corriger un fait sans toucher à l'appli.
library;

import 'package:flutter/foundation.dart';
import 'package:jeu_de_cartes/data/modeles/effet_jeu.dart';

/// Rareté d'une carte, qui fixe sa fréquence dans les boosters et son bandeau.
enum Rarete {
  commune,
  rare,
  actu;

  /// Lit la valeur JSON (`"commune"`, `"rare"`, `"actu"`).
  static Rarete depuisJson(String valeur) => switch (valeur) {
    'commune' => Rarete.commune,
    'rare' => Rarete.rare,
    'actu' => Rarete.actu,
    _ => throw FormatException('Rareté inconnue : $valeur'),
  };
}

@immutable
final class Famille {
  const Famille({
    required this.id,
    required this.numero,
    required this.nom,
    required this.couleur,
    required this.nbCartes,
  });

  factory Famille.depuisJson(Map<String, dynamic> json) => Famille(
    id: json['id'] as String,
    numero: json['numero'] as int,
    nom: json['nom'] as String,
    couleur: _couleurDepuisHex(json['couleur'] as String),
    nbCartes: json['nb_cartes'] as int,
  );

  final String id;
  final int numero;
  final String nom;

  /// Couleur ARGB 32 bits (par exemple `0xFF2D3BFF`).
  final int couleur;

  /// Nombre de cartes prévues dans la famille, pour afficher « 3/6 ».
  final int nbCartes;
}

/// Encadré de jeu affiché sur le recto (Le chiffre, À table, Combo…).
@immutable
final class Encadre {
  const Encadre({required this.type, required this.titre, required this.texte});

  factory Encadre.depuisJson(Map<String, dynamic> json) => Encadre(
    type: json['type'] as String,
    titre: json['titre'] as String,
    texte: json['texte'] as String,
  );

  final String type;
  final String titre;
  final String texte;
}

/// Question à réussir pour garder la carte.
@immutable
sealed class QuestionCarte {
  const QuestionCarte({required this.texte, required this.explication});

  factory QuestionCarte.depuisJson(Map<String, dynamic> json) {
    final texte = json['texte'] as String;
    final explication = json['explication'] as String;
    return switch (json['type']) {
      'vrai_faux' => QuestionVraiFaux(
        texte: texte,
        explication: explication,
        reponse: json['reponse'] as bool,
      ),
      'choix' => QuestionChoix(
        texte: texte,
        explication: explication,
        choix: List.unmodifiable(
          (json['choix'] as List<dynamic>).cast<String>(),
        ),
        reponse: json['reponse'] as int,
      ),
      final type => throw FormatException('Type de question inconnu : $type'),
    };
  }

  final String texte;

  /// Explication affichée après la réponse, bonne ou mauvaise.
  final String explication;
}

final class QuestionVraiFaux extends QuestionCarte {
  const QuestionVraiFaux({
    required super.texte,
    required super.explication,
    required this.reponse,
  });

  final bool reponse;
}

final class QuestionChoix extends QuestionCarte {
  const QuestionChoix({
    required super.texte,
    required super.explication,
    required this.choix,
    required this.reponse,
  });

  final List<String> choix;

  /// Index (à partir de 0) du bon choix dans [choix].
  final int reponse;
}

@immutable
final class Attaque {
  const Attaque({
    required this.nom,
    required this.cout,
    required this.degats,
    this.effet,
    this.jeu,
  });

  factory Attaque.depuisJson(Map<String, dynamic> json) => Attaque(
    nom: json['nom'] as String,
    cout: json['cout'] as int,
    degats: json['degats'] as int,
    effet: json['effet'] as String?,
    jeu: json['jeu'] == null
        ? null
        : EffetJeu.depuisJson(json['jeu'] as Map<String, dynamic>),
  );

  final String nom;

  /// Coût en euros fictifs.
  final int cout;
  final int degats;

  /// Texte de l'effet, affiché au joueur.
  final String? effet;

  /// Ce que le moteur de combat fait de cet effet.
  final EffetJeu? jeu;
}

@immutable
final class Stats {
  const Stats({
    required this.type,
    required this.pv,
    required this.cout,
    required this.attaques,
  });

  factory Stats.depuisJson(Map<String, dynamic> json) => Stats(
    type: json['type'] as String,
    pv: json['pv'] as int,
    cout: json['cout'] as int,
    attaques: List.unmodifiable([
      for (final a in json['attaques'] as List<dynamic>)
        Attaque.depuisJson(a as Map<String, dynamic>),
    ]),
  );

  /// Type de combat (Solidarité, Budget, Institution, Droits).
  final String type;

  /// Points de résistance.
  final int pv;

  /// Coût pour poser la carte, en euros fictifs.
  final int cout;
  final List<Attaque> attaques;
}

@immutable
final class Source {
  const Source({required this.titre, required this.url});

  factory Source.depuisJson(Map<String, dynamic> json) =>
      Source(titre: json['titre'] as String, url: json['url'] as String);

  final String titre;
  final String url;
}

@immutable
final class Combo {
  const Combo({required this.avec, required this.effet});

  factory Combo.depuisJson(Map<String, dynamic> json) =>
      Combo(avec: json['avec'] as String, effet: json['effet'] as String);

  /// Identifiant de la carte partenaire.
  final String avec;
  final String effet;
}

@immutable
final class Carte {
  const Carte({
    required this.id,
    required this.famille,
    required this.numero,
    required this.nom,
    required this.rarete,
    required this.enGros,
    required this.encadre,
    required this.question,
    required this.stats,
    required this.liens,
    required this.sources,
    required this.maj,
    required this.illustration,
    this.effetActu,
    this.combo,
    this.aTable,
    this.brouillon = false,
    this.regleActu,
  });

  factory Carte.depuisJson(Map<String, dynamic> json) => Carte(
    id: json['id'] as String,
    famille: json['famille'] as String,
    numero: json['numero'] as int,
    nom: json['nom'] as String,
    rarete: Rarete.depuisJson(json['rarete'] as String),
    enGros: json['en_gros'] as String,
    encadre: Encadre.depuisJson(json['encadre'] as Map<String, dynamic>),
    question: QuestionCarte.depuisJson(
      json['question'] as Map<String, dynamic>,
    ),
    stats: Stats.depuisJson(json['stats'] as Map<String, dynamic>),
    liens: List.unmodifiable(
      (json['liens'] as List<dynamic>? ?? const []).cast<String>(),
    ),
    sources: List.unmodifiable([
      for (final s in json['sources'] as List<dynamic>)
        Source.depuisJson(s as Map<String, dynamic>),
    ]),
    maj: DateTime.parse(json['maj'] as String),
    illustration: json['illustration'] as String,
    effetActu: json['effet_actu'] as String?,
    combo: json['combo'] == null
        ? null
        : Combo.depuisJson(json['combo'] as Map<String, dynamic>),
    aTable: json['a_table'] as String?,
    brouillon: json['statut'] == 'brouillon',
    regleActu: json['regle_actu'] == null
        ? null
        : RegleActu.depuisJson(json['regle_actu'] as Map<String, dynamic>),
  );

  final String id;

  /// Identifiant de la famille (par exemple `secu`).
  final String famille;

  /// Numéro dans la famille, à partir de 1.
  final int numero;
  final String nom;
  final Rarete rarete;
  final String enGros;
  final Encadre encadre;
  final QuestionCarte question;
  final Stats stats;

  /// Identifiants de cartes (ou de familles) liées.
  final List<String> liens;
  final List<Source> sources;

  /// Date de dernière mise à jour du contenu (jour civil).
  final DateTime maj;

  /// Nom du fichier d'illustration dans `assets/illustrations/`.
  final String illustration;

  /// Règle spéciale d'une carte Actu pendant une partie.
  final String? effetActu;
  final Combo? combo;

  /// Sujet de discussion dédié au mode Repas de famille (facultatif).
  final String? aTable;

  /// Vrai tant que le comité de relecture n'a pas validé la carte
  /// (`"statut": "brouillon"` dans `cartes.json`).
  final bool brouillon;

  /// Règle imposée à la partie quand cette carte Actu est posée en combat.
  final RegleActu? regleActu;
}

/// Lien « fort contre / faible contre » d'un type de combat.
@immutable
final class RelationType {
  const RelationType({required this.fortContre, required this.faibleContre});

  final String fortContre;
  final String faibleContre;
}

/// L'ensemble des données de jeu.
@immutable
final class Catalogue {
  const Catalogue({
    required this.version,
    required this.maj,
    required this.familles,
    required this.cartes,
    required this.types,
  });

  factory Catalogue.depuisJson(Map<String, dynamic> json) {
    final types = <String, RelationType>{
      for (final MapEntry(:key, :value)
          in (json['types'] as Map<String, dynamic>).entries)
        key: RelationType(
          fortContre: (value as Map<String, dynamic>)['fort_contre'] as String,
          faibleContre: value['faible_contre'] as String,
        ),
    };
    return Catalogue(
      version: json['version'] as String,
      maj: DateTime.parse(json['maj'] as String),
      familles: List.unmodifiable([
        for (final f in json['familles'] as List<dynamic>)
          Famille.depuisJson(f as Map<String, dynamic>),
      ]),
      cartes: List.unmodifiable([
        for (final c in json['cartes'] as List<dynamic>)
          Carte.depuisJson(c as Map<String, dynamic>),
      ]),
      types: Map.unmodifiable(types),
    );
  }

  final String version;
  final DateTime maj;
  final List<Famille> familles;
  final List<Carte> cartes;
  final Map<String, RelationType> types;

  Carte? carte(String id) {
    for (final c in cartes) {
      if (c.id == id) return c;
    }
    return null;
  }

  Famille? famille(String id) {
    for (final f in familles) {
      if (f.id == id) return f;
    }
    return null;
  }

  /// Ce catalogue, où chaque carte de [corrections] (format de
  /// `cartes.json`) remplace la carte de même identifiant si sa date `maj`
  /// est plus récente.
  ///
  /// Une correction pour une carte inconnue, d'une autre famille ou mal
  /// formée est ignorée : une erreur sur le serveur ne casse jamais le jeu.
  Catalogue avecCorrections(Iterable<Map<String, dynamic>> corrections) {
    final remplacantes = <String, Carte>{};
    for (final json in corrections) {
      final Carte nouvelle;
      try {
        nouvelle = Carte.depuisJson(json);
      } on Object {
        continue;
      }
      final actuelle = remplacantes[nouvelle.id] ?? carte(nouvelle.id);
      if (actuelle != null &&
          actuelle.famille == nouvelle.famille &&
          actuelle.numero == nouvelle.numero &&
          nouvelle.maj.isAfter(actuelle.maj)) {
        remplacantes[nouvelle.id] = nouvelle;
      }
    }
    if (remplacantes.isEmpty) return this;
    return Catalogue(
      version: version,
      maj: maj,
      familles: familles,
      cartes: List.unmodifiable([
        for (final c in cartes) remplacantes[c.id] ?? c,
      ]),
      types: types,
    );
  }

  /// Cartes d'une famille, triées par numéro.
  List<Carte> cartesDe(String familleId) => [
    for (final c in cartes)
      if (c.famille == familleId) c,
  ]..sort((a, b) => a.numero.compareTo(b.numero));
}

int _couleurDepuisHex(String hex) {
  final propre = hex.replaceFirst('#', '');
  if (propre.length != 6) throw FormatException('Couleur invalide : $hex');
  return 0xFF000000 | int.parse(propre, radix: 16);
}
