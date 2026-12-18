import 'package:jeu_de_cartes/data/modeles/carte.dart';
import 'package:jeu_de_cartes/l10n/l10n.dart';
import 'package:jeu_de_cartes/theme/app_theme.dart';
import 'package:jeu_de_cartes/theme/couleurs.dart';
import 'package:jeu_de_cartes/widgets/carte/illustration_carte.dart';
import 'package:jeu_de_cartes/widgets/carte/morceaux_carte.dart';
import 'package:material_ui/material_ui.dart';

/// Recto complet d'une carte. Sa hauteur suit son contenu, pour rester lisible
/// quelle que soit la taille de texte choisie sur le téléphone.
class CarteRecto extends StatelessWidget {
  const CarteRecto({required this.carte, required this.famille, super.key});

  final Carte carte;
  final Famille famille;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final textes = Theme.of(context).textTheme;
    final estActu = carte.rarete == Rarete.actu;

    return DecoratedBox(
      decoration: Fanzine.boite(),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(Fanzine.rayon - 1),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            BandeauCarte(carte: carte, famille: famille),
            IllustrationCarte(carte: carte, famille: famille),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(carte.nom.toUpperCase(), style: textes.headlineSmall),
                  if (carte.brouillon) ...[
                    const SizedBox(height: 6),
                    const Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: PastilleBrouillon(),
                    ),
                  ],
                  if (estActu) ...[
                    const SizedBox(height: 6),
                    Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: PastilleMaj(date: carte.maj),
                    ),
                  ],
                  const SizedBox(height: 10),
                  Text(
                    l10n.carteEnGros.toUpperCase(),
                    style: textes.bodySmall?.copyWith(
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(carte.enGros, style: textes.bodyLarge),
                  const SizedBox(height: 14),
                  EncadreCarte(encadre: carte.encadre),
                  const SizedBox(height: 14),
                  StatsCarte(carte: carte),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Encadré de jeu (Le chiffre, Vrai ou faux, À table…).
class EncadreCarte extends StatelessWidget {
  const EncadreCarte({required this.encadre, super.key});

  final Encadre encadre;

  Color get _fond => switch (encadre.type) {
    'chiffre' => Couleurs.jaune,
    'a_table' => Couleurs.rose,
    'cliche_vs_cliche' => Couleurs.rose,
    'combo' => Couleurs.jaune,
    _ => Couleurs.papier,
  };

  @override
  Widget build(BuildContext context) {
    final textes = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
      decoration: Fanzine.boite(fond: _fond, ombre: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            encadre.titre.toUpperCase(),
            style: textes.titleLarge?.copyWith(fontSize: 18),
          ),
          const SizedBox(height: 4),
          Text(
            encadre.texte,
            style: textes.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }
}

/// Stats de combat : type, points de résistance, coût et deux attaques.
class StatsCarte extends StatelessWidget {
  const StatsCarte({required this.carte, super.key});

  final Carte carte;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final textes = Theme.of(context).textTheme;
    final stats = carte.stats;

    return Container(
      decoration: Fanzine.boite(fond: Couleurs.papier, ombre: 0),
      padding: const EdgeInsets.all(10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              PastilleType(type: stats.type),
              Semantics(
                label: l10n.statsPvLong(stats.pv),
                excludeSemantics: true,
                child: Text(l10n.statsPv(stats.pv), style: textes.titleMedium),
              ),
              Semantics(
                label: l10n.statsCoutLong(stats.cout),
                excludeSemantics: true,
                child: Text(
                  l10n.statsCout(stats.cout),
                  style: textes.titleMedium,
                ),
              ),
            ],
          ),
          for (final attaque in stats.attaques) ...[
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 8),
              child: Divider(height: 1, thickness: 2, color: Couleurs.encre),
            ),
            LigneAttaque(attaque: attaque),
          ],
        ],
      ),
    );
  }
}

class LigneAttaque extends StatelessWidget {
  const LigneAttaque({required this.attaque, super.key});

  final Attaque attaque;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final textes = Theme.of(context).textTheme;
    return Semantics(
      label: l10n.attaqueLong(attaque.nom, attaque.cout, attaque.degats),
      excludeSemantics: attaque.effet == null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ExcludeSemantics(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: Couleurs.encre,
                    borderRadius: BorderRadius.circular(Fanzine.rayon),
                  ),
                  child: Text(
                    l10n.statsCout(attaque.cout),
                    style: const TextStyle(
                      color: Couleurs.jaune,
                      fontWeight: FontWeight.w800,
                      fontSize: 14,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: ExcludeSemantics(
                  child: Text(
                    attaque.nom,
                    style: textes.bodyLarge?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              ExcludeSemantics(
                child: Text(
                  '${attaque.degats}',
                  style: textes.headlineSmall?.copyWith(
                    fontFamily: policeTitres,
                  ),
                ),
              ),
            ],
          ),
          if (attaque.effet case final effet?) ...[
            const SizedBox(height: 2),
            Text(effet, style: textes.bodySmall),
          ],
        ],
      ),
    );
  }
}
