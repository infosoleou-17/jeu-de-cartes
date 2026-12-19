import 'dart:math';

import 'package:flutter/foundation.dart';

/// Nombre de boosters gratuits offerts chaque jour.
const int boostersParJour = 2;

/// Un échange accepté : la carte donnée et la carte reçue.
@immutable
final class EchangeFait {
  const EchangeFait({required this.donnee, required this.recue});

  factory EchangeFait.depuisJson(Map<String, dynamic> json) => EchangeFait(
    donnee: json['donnee'] as String,
    recue: json['recue'] as String,
  );

  final String donnee;
  final String recue;

  Map<String, dynamic> versJson() => {'donnee': donnee, 'recue': recue};

  @override
  bool operator ==(Object other) =>
      other is EchangeFait && other.donnee == donnee && other.recue == recue;

  @override
  int get hashCode => Object.hash(donnee, recue);
}

/// La progression du joueur, enregistrée sur le téléphone.
///
/// Le nombre réel d'une carte = exemplaires gagnés + reçus par échange −
/// donnés par échange. Les gains ne font qu'augmenter et les échanges forment
/// un registre : on peut ainsi fusionner deux téléphones sans perdre ni
/// dupliquer de carte.
@immutable
final class Collection {
  const Collection({
    this.exemplaires = const {},
    this.jourBoosters,
    this.boostersOuverts = 0,
    this.actuVues = const {},
    this.echanges = const {},
  });

  factory Collection.depuisJson(Map<String, dynamic> json) => Collection(
    exemplaires: Map.unmodifiable(
      (json['exemplaires'] as Map<String, dynamic>? ?? const {}).map(
        (id, n) => MapEntry(id, n as int),
      ),
    ),
    jourBoosters: json['jour_boosters'] as String?,
    boostersOuverts: json['boosters_ouverts'] as int? ?? 0,
    actuVues: Map.unmodifiable(
      (json['actu_vues'] as Map<String, dynamic>? ?? const {}).map(
        (id, maj) => MapEntry(id, maj as String),
      ),
    ),
    echanges: Map.unmodifiable(
      (json['echanges'] as Map<String, dynamic>? ?? const {}).map(
        (id, e) =>
            MapEntry(id, EchangeFait.depuisJson(e as Map<String, dynamic>)),
      ),
    ),
  );

  /// Exemplaires gagnés (boosters), par identifiant de carte.
  final Map<String, int> exemplaires;

  /// Jour civil (`aaaa-mm-jj`, heure locale) du compteur de boosters.
  final String? jourBoosters;

  /// Boosters déjà ouverts pendant [jourBoosters].
  final int boostersOuverts;

  /// Date de mise à jour déjà vue, pour chaque carte Actu possédée.
  final Map<String, String> actuVues;

  /// Registre des échanges acceptés, par identifiant d'échange.
  final Map<String, EchangeFait> echanges;

  /// Nombre réel d'exemplaires d'une carte, échanges compris.
  int nombre(String id) {
    var n = exemplaires[id] ?? 0;
    for (final e in echanges.values) {
      if (e.recue == id) n++;
      if (e.donnee == id) n--;
    }
    return max(0, n);
  }

  bool possede(String id) => nombre(id) > 0;

  /// Toutes les cartes possédées avec leur nombre réel.
  Map<String, int> get cartes => {
    for (final id in {
      ...exemplaires.keys,
      for (final e in echanges.values) e.recue,
    })
      if (nombre(id) > 0) id: nombre(id),
  };

  /// Cartes en double ou plus : celles qu'on peut échanger.
  Map<String, int> get doubles => {
    for (final MapEntry(:key, :value) in cartes.entries)
      if (value >= 2) key: value,
  };

  /// Boosters encore disponibles pendant le jour [jour].
  int boostersRestants(String jour) => jour == jourBoosters
      ? boostersParJour - boostersOuverts
      : boostersParJour;

  Collection copyWith({
    Map<String, int>? exemplaires,
    String? jourBoosters,
    int? boostersOuverts,
    Map<String, String>? actuVues,
    Map<String, EchangeFait>? echanges,
  }) => Collection(
    exemplaires: exemplaires ?? this.exemplaires,
    jourBoosters: jourBoosters ?? this.jourBoosters,
    boostersOuverts: boostersOuverts ?? this.boostersOuverts,
    actuVues: actuVues ?? this.actuVues,
    echanges: echanges ?? this.echanges,
  );

  /// Fusionne avec une collection venue d'un autre appareil ou du serveur :
  /// pour les gains, on garde le plus grand nombre ; pour les échanges, on
  /// réunit les deux registres. Le compteur de boosters reste celui de cet
  /// appareil.
  Collection fusionnee(Collection autre) => copyWith(
    exemplaires: {
      for (final id in {...exemplaires.keys, ...autre.exemplaires.keys})
        id: max(exemplaires[id] ?? 0, autre.exemplaires[id] ?? 0),
    },
    actuVues: {...autre.actuVues, ...actuVues},
    echanges: {...autre.echanges, ...echanges},
  );

  Map<String, dynamic> versJson() => {
    'exemplaires': exemplaires,
    'jour_boosters': jourBoosters,
    'boosters_ouverts': boostersOuverts,
    'actu_vues': actuVues,
    'echanges': {
      for (final MapEntry(:key, :value) in echanges.entries)
        key: value.versJson(),
    },
  };

  @override
  bool operator ==(Object other) =>
      other is Collection &&
      mapEquals(other.exemplaires, exemplaires) &&
      other.jourBoosters == jourBoosters &&
      other.boostersOuverts == boostersOuverts &&
      mapEquals(other.actuVues, actuVues) &&
      mapEquals(other.echanges, echanges);

  @override
  int get hashCode => Object.hash(
    Object.hashAllUnordered(exemplaires.entries.map((e) => (e.key, e.value))),
    jourBoosters,
    boostersOuverts,
    Object.hashAllUnordered(actuVues.entries.map((e) => (e.key, e.value))),
    Object.hashAllUnordered(echanges.entries.map((e) => (e.key, e.value))),
  );
}

/// Clé du jour civil local au format `aaaa-mm-jj`.
String cleDuJour(DateTime maintenant) {
  final local = maintenant.toLocal();
  String deux(int n) => n.toString().padLeft(2, '0');
  return '${local.year}-${deux(local.month)}-${deux(local.day)}';
}

/// Clé `aaaa-mm-jj` d'une date de mise à jour de carte.
String cleDeDate(DateTime date) {
  String deux(int n) => n.toString().padLeft(2, '0');
  return '${date.year}-${deux(date.month)}-${deux(date.day)}';
}
