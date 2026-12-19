/// Adresses des écrans. L'identité d'une carte est dans l'adresse, pour qu'un
/// lien vers une carte fonctionne même après un rechargement de la page.
abstract final class Routes {
  static const String accueil = '/';
  static const String booster = '/booster';
  static const String album = '/album';
  static const String repas = '/repas';
  static const String combat = '/combat';
  static const String compte = '/compte';
  static const String mentions = '/mentions';
  static const String echangeModele = '/echange/:ami';
  static const String duelModele = '/duel/:id';
  static const String carteModele = '/carte/:id';

  /// Cartes en brouillon, visibles sans les avoir gagnées (relecture).
  static const String apercu = '/apercu';
  static const String apercuCarteModele = '/apercu/:id';

  static String carte(String id) => '/carte/${Uri.encodeComponent(id)}';

  static String echange(String ami) => '/echange/${Uri.encodeComponent(ami)}';

  static String duel(String id) => '/duel/${Uri.encodeComponent(id)}';

  static String apercuCarte(String id) => '/apercu/${Uri.encodeComponent(id)}';
}
