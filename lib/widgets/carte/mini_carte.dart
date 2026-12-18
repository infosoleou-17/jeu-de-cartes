import 'package:jeu_de_cartes/data/modeles/carte.dart';
import 'package:jeu_de_cartes/l10n/l10n.dart';
import 'package:jeu_de_cartes/theme/app_theme.dart';
import 'package:jeu_de_cartes/theme/couleurs.dart';
import 'package:jeu_de_cartes/widgets/carte/effets_carte.dart';
import 'package:jeu_de_cartes/widgets/carte/illustration_carte.dart';
import 'package:jeu_de_cartes/widgets/carte/morceaux_carte.dart';
import 'package:jeu_de_cartes/widgets/fanzine.dart';
import 'package:material_ui/material_ui.dart';

/// Petite carte de l'album : illustration, numéro et nom.
class MiniCarte extends StatelessWidget {
  const MiniCarte({
    required this.carte,
    required this.famille,
    required this.exemplaires,
    required this.onTap,
    super.key,
  });

  final Carte carte;
  final Famille famille;
  final int exemplaires;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final fond = fondBandeau(carte.rarete);
    final libelle = l10n.albumCartePossedee(
      carte.nom,
      carte.numero,
      nomRarete(context, carte.rarete),
      l10n.albumDoubles(exemplaires),
    );

    return Semantics(
      button: true,
      label: libelle,
      excludeSemantics: true,
      child: GestureDetector(
        onTap: onTap,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            DecoratedBox(
              decoration: Fanzine.boite(ombre: 5),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(Fanzine.rayon - 1),
                child: Brillance(
                  active: carte.rarete != Rarete.commune,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Container(
                        color: fond,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        child: Text(
                          numeroCarte(carte, famille),
                          style: TextStyle(
                            fontFamily: policeTitres,
                            fontWeight: FontWeight.w800,
                            fontSize: 13,
                            color: encreSur(fond),
                          ),
                        ),
                      ),
                      IllustrationCarte(
                        carte: carte,
                        famille: famille,
                        avecEtiquettes: false,
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(8, 8, 8, 10),
                        child: Text(
                          carte.nom.toUpperCase(),
                          style: const TextStyle(
                            fontFamily: policeTitres,
                            fontWeight: FontWeight.w800,
                            fontSize: 15,
                            height: 1.05,
                            color: Couleurs.encre,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            if (exemplaires > 1)
              PositionedDirectional(
                top: -8,
                end: -6,
                child: Autocollant(
                  texte: l10n.albumExemplaires(exemplaires),
                  fond: Couleurs.rose,
                  taille: 14,
                  angle: 0.08,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Emplacement vide d'une carte pas encore trouvée.
class SilhouetteCarte extends StatelessWidget {
  const SilhouetteCarte({required this.numero, super.key});

  final int numero;

  @override
  Widget build(BuildContext context) => Semantics(
    label: context.l10n.albumCarteManquante(numero),
    excludeSemantics: true,
    child: DecoratedBox(
      decoration: BoxDecoration(
        color: const Color(0xFFE4DED2),
        borderRadius: BorderRadius.circular(Fanzine.rayon),
        border: Border.all(color: Couleurs.encreDouce, width: 2),
      ),
      child: AspectRatio(
        aspectRatio: 0.9,
        child: Stack(
          fit: StackFit.expand,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(Fanzine.rayon),
              child: const Trame(opacite: 0.08, decalageRose: false),
            ),
            Center(
              child: Text(
                numero.toString().padLeft(2, '0'),
                style: const TextStyle(
                  fontFamily: policeTitres,
                  fontWeight: FontWeight.w800,
                  fontSize: 40,
                  color: Couleurs.encreDouce,
                ),
              ),
            ),
            const PositionedDirectional(
              bottom: 8,
              start: 0,
              end: 0,
              child: Icon(
                Icons.question_mark,
                color: Couleurs.encreDouce,
                size: 24,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
