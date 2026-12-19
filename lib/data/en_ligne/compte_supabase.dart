import 'package:jeu_de_cartes/data/en_ligne/compte_service.dart';
import 'package:jeu_de_cartes/data/en_ligne/duel_service.dart';
import 'package:jeu_de_cartes/data/modeles/collection.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Adresse du projet Supabase du jeu.
const String urlSupabase = 'https://cqnijlqgdpytglmgeiap.supabase.co';

/// Clé « publishable » de Supabase. Elle est publique par nature (elle est
/// livrée dans l'appli) : la sécurité vient des règles de la base, qui ne
/// laissent chacun lire et modifier que ses propres données.
const String clePubliqueSupabase =
    'sb_publishable_v00y1-zoy7YAgRwGKOHKGA_1QZ69Q6-';

/// [CompteService] relié au vrai serveur Supabase.
final class CompteSupabase implements CompteService, DuelService {
  const CompteSupabase(this._client);

  final SupabaseClient _client;

  /// Exécute [action] et traduit les erreurs en [CompteException].
  /// [duel] : les codes d'erreur se lisent dans le sens des duels.
  Future<T> _appel<T>(Future<T> Function() action, {bool duel = false}) async {
    try {
      return await action();
    } on CompteException {
      rethrow;
    } on PostgrestException catch (e) {
      throw CompteException(switch (e.code) {
        'P0002' when duel => ErreurCompte.duelIntrouvable,
        '54000' when duel => ErreurCompte.tropDeDuels,
        '40001' => ErreurCompte.pasTonTour,
        '23514' => ErreurCompte.pseudoInvalide,
        'P0002' => ErreurCompte.codeInconnu,
        '22023' when e.message.contains('double') => ErreurCompte.pasUnDouble,
        '22023' => ErreurCompte.propreCode,
        '54000' => ErreurCompte.tropDePropositions,
        '42501' => ErreurCompte.codeInconnu,
        '23505' => ErreurCompte.dejaCree,
        _ => ErreurCompte.inconnue,
      });
    } on AuthException {
      throw const CompteException(ErreurCompte.horsLigne);
    } on Exception {
      // Réseau coupé, serveur injoignable…
      throw const CompteException(ErreurCompte.horsLigne);
    }
  }

  /// Ouvre une session anonyme si l'appareil n'en a pas encore.
  Future<void> _session() async {
    if (_client.auth.currentSession == null) {
      await _client.auth.signInAnonymously();
    }
  }

  Profil _premier(Object? reponse) => Profil.depuisJson(
    (reponse! as List<dynamic>).first as Map<String, dynamic>,
  );

  @override
  Future<Profil?> profilActuel() => _appel(() async {
    if (_client.auth.currentSession == null) return null;
    final lignes = await _client.from('profils').select('id, pseudo, code_ami');
    return lignes.isEmpty ? null : Profil.depuisJson(lignes.first);
  });

  @override
  Future<Profil> creer(String pseudo) => _appel(() async {
    await _session();
    return _premier(
      await _client.rpc<Object?>('creer_profil', params: {'p_pseudo': pseudo}),
    );
  });

  @override
  Future<String> genererCodeSauvegarde() => _appel(() async {
    final code = await _client.rpc<Object?>('generer_code_sauvegarde');
    return code! as String;
  });

  @override
  Future<Profil> restaurer(String code) => _appel(() async {
    await _session();
    return _premier(
      await _client.rpc<Object?>('restaurer_compte', params: {'p_code': code}),
    );
  });

  @override
  Future<Ami> ajouterAmi(String codeAmi) => _appel(() async {
    final reponse = await _client.rpc<Object?>(
      'ajouter_ami',
      params: {'p_code': codeAmi},
    );
    final ligne = (reponse! as List<dynamic>).first as Map<String, dynamic>;
    return Ami.depuisJson({...ligne, 'cartes': 0});
  });

  @override
  Future<List<Ami>> amis() => _appel(() async {
    final reponse = await _client.rpc<Object?>('mes_amis');
    return [
      for (final ligne in reponse! as List<dynamic>)
        Ami.depuisJson(ligne as Map<String, dynamic>),
    ];
  });

  @override
  Future<void> retirerAmi(String id) => _appel(() async {
    await _client.rpc<Object?>('retirer_ami', params: {'p_id': id});
  });

  @override
  Future<void> supprimerCompte() => _appel(() async {
    await _client.rpc<Object?>('supprimer_mon_compte');
    // Le compte n'existe plus sur le serveur : on oublie juste la session ici.
    await _client.auth.signOut();
  });

  @override
  Future<Collection?> enregistrerCollection(Collection collection) =>
      _appel(() async {
        if (_client.auth.currentSession == null) return null;
        final fusion = await _client.rpc<Object?>(
          'enregistrer_collection',
          params: {'p_donnees': collection.versJson()},
        );
        return fusion == null
            ? null
            : Collection.depuisJson(fusion as Map<String, dynamic>);
      });

  @override
  Future<Map<String, int>> doublesDe(String amiId) => _appel(() async {
    final reponse = await _client.rpc<Object?>(
      'doubles_de',
      params: {'p_ami': amiId},
    );
    return {
      for (final ligne in reponse! as List<dynamic>)
        (ligne as Map<String, dynamic>)['carte'] as String:
            ligne['nombre'] as int,
    };
  });

  @override
  Future<void> proposerEchange({
    required String amiId,
    required String carteDonnee,
    required String carteDemandee,
  }) => _appel(() async {
    await _client.rpc<Object?>(
      'proposer_echange',
      params: {
        'p_ami': amiId,
        'p_donnee': carteDonnee,
        'p_demandee': carteDemandee,
      },
    );
  });

  @override
  Future<StatutEchange> repondreEchange(String id, {required bool accepter}) =>
      _appel(() async {
        final statut = await _client.rpc<Object?>(
          'repondre_echange',
          params: {'p_id': id, 'p_accepter': accepter},
        );
        return StatutEchange.depuisJson(statut! as String);
      });

  @override
  Future<void> annulerEchange(String id) => _appel(() async {
    await _client.rpc<Object?>('annuler_echange', params: {'p_id': id});
  });

  @override
  Future<List<Echange>> echanges() => _appel(() async {
    final reponse = await _client.rpc<Object?>('mes_echanges');
    return [
      for (final ligne in reponse! as List<dynamic>)
        Echange.depuisJson(ligne as Map<String, dynamic>),
    ];
  });

  // ---------------------------------------------------------------- duels

  @override
  Future<String> defier(String amiId, List<String> deck) => _appel(() async {
    final id = await _client.rpc<Object?>(
      'defier',
      params: {'p_ami': amiId, 'p_deck': deck},
    );
    return id! as String;
  }, duel: true);

  @override
  Future<void> repondreDuel(String id, List<String>? deck) => _appel(() async {
    await _client.rpc<Object?>(
      'repondre_duel',
      params: {'p_id': id, 'p_deck': deck},
    );
  }, duel: true);

  @override
  Future<void> jouerTour(
    String id, {
    required int deja,
    required List<Map<String, Object>> actions,
    RoleDuel? gagnant,
  }) => _appel(() async {
    await _client.rpc<Object?>(
      'jouer_tour',
      params: {
        'p_id': id,
        'p_deja': deja,
        'p_actions': actions,
        'p_gagnant': gagnant?.name,
      },
    );
  }, duel: true);

  @override
  Future<void> quitterDuel(String id) => _appel(() async {
    await _client.rpc<Object?>('quitter_duel', params: {'p_id': id});
  }, duel: true);

  @override
  Future<List<ResumeDuel>> duels() => _appel(() async {
    if (_client.auth.currentSession == null) return const <ResumeDuel>[];
    final reponse = await _client.rpc<Object?>('mes_duels');
    return [
      for (final ligne in reponse! as List<dynamic>)
        ResumeDuel.depuisJson(ligne as Map<String, dynamic>),
    ];
  }, duel: true);

  @override
  Future<DonneesDuel> duel(String id) => _appel(() async {
    final reponse = await _client.rpc<Object?>('duel', params: {'p_id': id});
    final lignes = reponse! as List<dynamic>;
    if (lignes.isEmpty) {
      throw const CompteException(ErreurCompte.duelIntrouvable);
    }
    return DonneesDuel.depuisJson(id, lignes.first as Map<String, dynamic>);
  }, duel: true);
}
