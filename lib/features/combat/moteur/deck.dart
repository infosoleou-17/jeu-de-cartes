import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:jeu_de_cartes/data/modeles/carte.dart';
import 'package:jeu_de_cartes/data/modeles/collection.dart';
import 'package:jeu_de_cartes/features/combat/moteur/etat_combat.dart';

/// Un deck de combat et le nombre de cartes prêtées pour le compléter.
@immutable
final class Deck {
  const Deck({required this.cartes, required this.pretees});

  final List<Carte> cartes;

  /// Cartes ajoutées parce que la collection ne suffisait pas.
  final int pretees;
}

/// Au plus deux exemplaires d'une même carte dans un deck.
const int exemplairesMaxParDeck = 2;

/// Deck du joueur : ses cartes d'abord (deux exemplaires au plus), complétées
/// au hasard par des cartes prêtées jusqu'à [ReglesCombat.tailleDeck].
Deck deckDuJoueur(Catalogue catalogue, Collection collection, Random alea) {
  final siennes = <Carte>[
    for (final MapEntry(:key, :value) in collection.exemplaires.entries)
      if (catalogue.carte(key) case final carte?)
        for (var i = 0; i < min(value, exemplairesMaxParDeck); i++) carte,
  ]..shuffle(alea);
  final deck = siennes.take(ReglesCombat.tailleDeck).toList();
  final pretees = _completer(deck, catalogue, alea);
  return Deck(cartes: List.unmodifiable(deck), pretees: pretees);
}

/// Deck de l'ordinateur : 20 cartes différentes tirées au hasard.
Deck deckDeLOrdi(Catalogue catalogue, Random alea) {
  final deck = ([
    ...catalogue.cartes,
  ]..shuffle(alea)).take(ReglesCombat.tailleDeck).toList();
  return Deck(cartes: List.unmodifiable(deck), pretees: 0);
}

int _completer(List<Carte> deck, Catalogue catalogue, Random alea) {
  var ajoutees = 0;
  final candidates = [...catalogue.cartes]..shuffle(alea);
  for (final carte in candidates) {
    if (deck.length >= ReglesCombat.tailleDeck) break;
    if (deck.where((c) => c.id == carte.id).length >= exemplairesMaxParDeck) {
      continue;
    }
    deck.add(carte);
    ajoutees++;
  }
  return ajoutees;
}
