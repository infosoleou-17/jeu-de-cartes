import 'dart:math';

import 'package:flutter/foundation.dart';

/// Nombre de boosters gratuits offerts chaque jour.
const int boostersParJour = 2;

/// La progression du joueur, enregistrée sur le téléphone.
@immutable
final class Collection {
  const Collection({
    this.exemplaires = const {},
    this.jourBoosters,
    this.boostersOuverts = 0,
    this.actuVues = const {},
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
  );

  /// Nombre d'exemplaires possédés, par identifiant de carte.
  final Map<String, int> exemplaires;

  /// Jour civil (`aaaa-mm-jj`, heure locale) du compteur de boosters.
  final String? jourBoosters;

  /// Boosters déjà ouverts pendant [jourBoosters].
  final int boostersOuverts;

  /// Date de mise à jour déjà vue, pour chaque carte Actu possédée.
  final Map<String, String> actuVues;

  bool possede(String id) => (exemplaires[id] ?? 0) > 0;

  int nombre(String id) => exemplaires[id] ?? 0;

  /// Boosters encore disponibles pendant le jour [jour].
  int boostersRestants(String jour) => jour == jourBoosters
      ? boostersParJour - boostersOuverts
      : boostersParJour;

  Collection copyWith({
    Map<String, int>? exemplaires,
    String? jourBoosters,
    int? boostersOuverts,
    Map<String, String>? actuVues,
  }) => Collection(
    exemplaires: exemplaires ?? this.exemplaires,
    jourBoosters: jourBoosters ?? this.jourBoosters,
    boostersOuverts: boostersOuverts ?? this.boostersOuverts,
    actuVues: actuVues ?? this.actuVues,
  );

  /// Fusionne avec une collection venue d'un autre appareil ou du serveur :
  /// on garde, pour chaque carte, le plus grand nombre d'exemplaires. Le
  /// compteur de boosters reste celui de cet appareil.
  Collection fusionnee(Collection autre) => copyWith(
    exemplaires: {
      for (final id in {...exemplaires.keys, ...autre.exemplaires.keys})
        id: max(nombre(id), autre.nombre(id)),
    },
    actuVues: {...autre.actuVues, ...actuVues},
  );

  Map<String, dynamic> versJson() => {
    'exemplaires': exemplaires,
    'jour_boosters': jourBoosters,
    'boosters_ouverts': boostersOuverts,
    'actu_vues': actuVues,
  };

  @override
  bool operator ==(Object other) =>
      other is Collection &&
      mapEquals(other.exemplaires, exemplaires) &&
      other.jourBoosters == jourBoosters &&
      other.boostersOuverts == boostersOuverts &&
      mapEquals(other.actuVues, actuVues);

  @override
  int get hashCode => Object.hash(
    Object.hashAllUnordered(exemplaires.entries.map((e) => (e.key, e.value))),
    jourBoosters,
    boostersOuverts,
    Object.hashAllUnordered(actuVues.entries.map((e) => (e.key, e.value))),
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
