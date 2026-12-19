import 'package:go_router/go_router.dart';
import 'package:jeu_de_cartes/l10n/l10n.dart';
import 'package:jeu_de_cartes/routing/routes.dart';
import 'package:jeu_de_cartes/theme/couleurs.dart';
import 'package:jeu_de_cartes/widgets/fanzine.dart';
import 'package:material_ui/material_ui.dart';

/// Mentions légales, droits d'auteur et vie privée (RGPD).
class MentionsScreen extends StatelessWidget {
  const MentionsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final textes = Theme.of(context).textTheme;

    Widget rubrique(String titre, List<String> paragraphes) => Padding(
      padding: const EdgeInsets.only(bottom: 26),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: Text(titre.toUpperCase(), style: textes.titleLarge),
          ),
          for (final p in paragraphes) ...[
            const SizedBox(height: 8),
            Text(p, style: textes.bodyLarge),
          ],
        ],
      ),
    );

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.mentionsTitre.toUpperCase()),
        leading: IconButton(
          tooltip: l10n.retourAccueil,
          icon: const Icon(Icons.arrow_back, size: 30),
          onPressed: () =>
              context.canPop() ? context.pop() : context.go(Routes.accueil),
        ),
      ),
      body: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 8, 27, 40),
          child: LargeurMobile(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                rubrique(l10n.mentionsEditeurTitre, [l10n.mentionsEditeur]),
                rubrique(l10n.mentionsContactTitre, [l10n.mentionsContact]),
                rubrique(l10n.mentionsDroitsTitre, [
                  l10n.mentionsDroits,
                  l10n.mentionsSources,
                ]),
                rubrique(l10n.mentionsVieTitre, [
                  l10n.mentionsVieSansCompte,
                  l10n.mentionsVieAvecCompte,
                  l10n.mentionsVieOu,
                  l10n.mentionsVieDuree,
                  l10n.mentionsVieDroits,
                ]),
                BoutonFanzine(
                  libelle: l10n.mentionsLogiciels,
                  icone: Icons.description_outlined,
                  compact: true,
                  majuscules: false,
                  fond: Couleurs.blanc,
                  onPressed: () => showLicensePage(
                    context: context,
                    applicationName: l10n.nomDuJeu,
                    applicationLegalese: '© 2026 Thomas Dewel',
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
