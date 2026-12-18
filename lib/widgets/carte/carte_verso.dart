import 'package:jeu_de_cartes/data/modeles/carte.dart';
import 'package:jeu_de_cartes/l10n/l10n.dart';
import 'package:jeu_de_cartes/theme/couleurs.dart';
import 'package:jeu_de_cartes/widgets/carte/morceaux_carte.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

/// Verso d'une carte : explication, règles spéciales, sources et date.
class CarteVerso extends StatelessWidget {
  const CarteVerso({
    required this.carte,
    required this.famille,
    required this.catalogue,
    super.key,
  });

  final Carte carte;
  final Famille famille;
  final Catalogue catalogue;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final textes = Theme.of(context).textTheme;
    final combo = carte.combo;
    final partenaire = combo == null ? null : catalogue.carte(combo.avec);

    return DecoratedBox(
      decoration: Fanzine.boite(fond: Couleurs.papier),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(Fanzine.rayon - 1),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            BandeauCarte(carte: carte, famille: famille),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 14, 14, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(carte.nom.toUpperCase(), style: textes.headlineSmall),
                  const SizedBox(height: 14),
                  _Rubrique(
                    titre: l10n.versoLeFait,
                    child: Text(
                      carte.question.explication,
                      style: textes.bodyLarge,
                    ),
                  ),
                  if (carte.effetActu case final effet?)
                    _Rubrique(
                      titre: l10n.versoEffetActu,
                      fond: Couleurs.rouge,
                      child: Text(
                        effet,
                        style: textes.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  if (combo != null && partenaire != null)
                    _Rubrique(
                      titre: l10n.versoCombo(partenaire.nom),
                      fond: Couleurs.jaune,
                      child: Text(
                        combo.effet,
                        style: textes.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  _Rubrique(
                    titre: l10n.versoSources,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (final source in carte.sources)
                          LienSource(source: source),
                      ],
                    ),
                  ),
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: PastilleMaj(date: carte.maj),
                  ),
                  if (carte.brouillon)
                    _Rubrique(
                      titre: l10n.carteBrouillon,
                      fond: Couleurs.rose,
                      child: Text(
                        l10n.carteBrouillonExplication,
                        style: textes.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Rubrique extends StatelessWidget {
  const _Rubrique({required this.titre, required this.child, this.fond});

  final String titre;
  final Widget child;
  final Color? fond;

  @override
  Widget build(BuildContext context) {
    final textes = Theme.of(context).textTheme;
    final contenu = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          header: true,
          child: Text(
            titre.toUpperCase(),
            style: textes.titleLarge?.copyWith(fontSize: 18),
          ),
        ),
        const SizedBox(height: 6),
        child,
      ],
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: fond == null
          ? contenu
          : Container(
              padding: const EdgeInsets.all(12),
              decoration: Fanzine.boite(fond: fond!, ombre: 4),
              child: contenu,
            ),
    );
  }
}

/// Lien vers une source, qui s'ouvre dans le navigateur.
class LienSource extends StatelessWidget {
  const LienSource({required this.source, super.key});

  final Source source;

  Future<void> _ouvrir(BuildContext context) async {
    final messager = ScaffoldMessenger.of(context);
    final erreur = context.l10n.sourceErreur;
    final ok = await launchUrl(
      Uri.parse(source.url),
      mode: LaunchMode.externalApplication,
    );
    if (!ok) messager.showSnackBar(SnackBar(content: Text(erreur)));
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Semantics(
      link: true,
      label: context.l10n.sourceOuvrir(source.titre),
      excludeSemantics: true,
      child: InkWell(
        onTap: () => _ouvrir(context),
        child: Container(
          constraints: const BoxConstraints(minHeight: Fanzine.cibleMin),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: Fanzine.boite(ombre: 3),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  source.titre,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    decoration: TextDecoration.underline,
                    color: Couleurs.bleu,
                    fontSize: 15,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              const Icon(Icons.open_in_new, color: Couleurs.encre),
            ],
          ),
        ),
      ),
    ),
  );
}
