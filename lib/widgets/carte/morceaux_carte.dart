import 'package:intl/intl.dart';
import 'package:jeu_de_cartes/data/modeles/carte.dart';
import 'package:jeu_de_cartes/l10n/l10n.dart';
import 'package:jeu_de_cartes/theme/app_theme.dart';
import 'package:jeu_de_cartes/theme/couleurs.dart';
import 'package:material_ui/material_ui.dart';

/// Couleur du bandeau selon la rareté : noir, jaune acide ou rouge Actu.
Color fondBandeau(Rarete rarete) => switch (rarete) {
  Rarete.commune => Couleurs.encre,
  Rarete.rare => Couleurs.jaune,
  Rarete.actu => Couleurs.rouge,
};

String nomRarete(BuildContext context, Rarete rarete) {
  final l10n = context.l10n;
  return switch (rarete) {
    Rarete.commune => l10n.rareteCommune,
    Rarete.rare => l10n.rareteRare,
    Rarete.actu => l10n.rareteActu,
  };
}

/// Date longue en français, par exemple « 18 décembre 2026 ».
String dateLongue(BuildContext context, DateTime date) =>
    DateFormat.yMMMMd(Localizations.localeOf(context).toLanguageTag())
        .format(date);

/// Numéro sur deux chiffres, par exemple « 01/06 ».
String numeroCarte(Carte carte, Famille famille) {
  String deux(int n) => n.toString().padLeft(2, '0');
  return '${deux(carte.numero)}/${deux(famille.nbCartes)}';
}

/// Bandeau du haut : famille et numéro, couleur selon la rareté.
class BandeauCarte extends StatelessWidget {
  const BandeauCarte({required this.carte, required this.famille, super.key});

  final Carte carte;
  final Famille famille;

  @override
  Widget build(BuildContext context) {
    final fond = fondBandeau(carte.rarete);
    final encre = encreSur(fond);
    final style = TextStyle(
      fontFamily: policeTitres,
      fontWeight: FontWeight.w800,
      fontSize: 15,
      color: encre,
      letterSpacing: 0.5,
      height: 1.1,
    );
    final gauche = carte.rarete == Rarete.actu
        ? '${context.l10n.bandeauActu} · ${famille.nom.toUpperCase()}'
        : famille.nom.toUpperCase();

    return Semantics(
      label: context.l10n.bandeauLong(
        famille.nom,
        carte.numero,
        famille.nbCartes,
        nomRarete(context, carte.rarete),
      ),
      excludeSemantics: true,
      child: Container(
        color: fond,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Row(
          children: [
            Expanded(child: Text(gauche, style: style)),
            const SizedBox(width: 8),
            Text(numeroCarte(carte, famille), style: style),
          ],
        ),
      ),
    );
  }
}

/// Étiquette du type de combat, à sa couleur.
class PastilleType extends StatelessWidget {
  const PastilleType({required this.type, super.key});

  final String type;

  @override
  Widget build(BuildContext context) {
    final couleurs = couleursDuType(type);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: couleurs.fond,
        border: Border.all(color: Couleurs.encre, width: 2),
        borderRadius: BorderRadius.circular(Fanzine.rayon),
      ),
      child: Text(
        type.toUpperCase(),
        style: TextStyle(
          fontFamily: policeTitres,
          fontWeight: FontWeight.w800,
          fontSize: 14,
          color: couleurs.texte,
        ),
      ),
    );
  }
}

/// Étiquette de rareté (Commune, Rare, Actu).
class PastilleRarete extends StatelessWidget {
  const PastilleRarete({required this.rarete, super.key});

  final Rarete rarete;

  @override
  Widget build(BuildContext context) {
    final fond = switch (rarete) {
      Rarete.commune => Couleurs.blanc,
      Rarete.rare => Couleurs.jaune,
      Rarete.actu => Couleurs.rouge,
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: fond,
        border: Border.all(color: Couleurs.encre, width: 2),
        borderRadius: BorderRadius.circular(Fanzine.rayon),
      ),
      child: Text(
        nomRarete(context, rarete).toUpperCase(),
        style: TextStyle(
          fontFamily: policeTitres,
          fontWeight: FontWeight.w800,
          fontSize: 13,
          color: encreSur(fond),
        ),
      ),
    );
  }
}

/// « Mis à jour le … », visible sur les cartes Actu.
class PastilleMaj extends StatelessWidget {
  const PastilleMaj({required this.date, super.key});

  final DateTime date;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
    decoration: BoxDecoration(
      color: Couleurs.encre,
      borderRadius: BorderRadius.circular(Fanzine.rayon),
    ),
    child: Text(
      context.l10n.misAJourLe(dateLongue(context, date)),
      style: const TextStyle(
        color: Couleurs.jaune,
        fontWeight: FontWeight.w800,
        fontSize: 13,
      ),
    ),
  );
}

/// Étiquette des cartes pas encore validées par le comité de relecture.
class PastilleBrouillon extends StatelessWidget {
  const PastilleBrouillon({super.key});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
    decoration: BoxDecoration(
      color: Couleurs.rose,
      border: Border.all(width: 2),
      borderRadius: BorderRadius.circular(Fanzine.rayon),
    ),
    child: Text(
      context.l10n.carteBrouillon.toUpperCase(),
      style: const TextStyle(
        color: Couleurs.encre,
        fontWeight: FontWeight.w800,
        fontSize: 13,
        letterSpacing: 0.5,
      ),
    ),
  );
}
