import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:puls/core/routes/app_router.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/user_model.dart';

// ── Accès rapide au client Supabase ──────────────────────────────────────────
final supabaseClientProvider = Provider<SupabaseClient>(
      (_) => Supabase.instance.client,
);

// ── État de l'auth ────────────────────────────────────────────────────────────
enum AuthStatus {
  initial,
  loading,
  authenticated,
  unauthenticated,
  needsEmailConfirmation,
  wrongPassword, // ← mdp incorrect mais email valide
  error,
}

class AuthState {
  final AuthStatus status;
  final UserModel? user;
  final String? errorMessage;
  final bool isInvitedUser; // ← true si première connexion via invitation

  const AuthState({
    this.status = AuthStatus.initial,
    this.user,
    this.errorMessage,
    this.isInvitedUser = false,
  });

  AuthState copyWith({
    AuthStatus? status,
    UserModel? user,
    String? errorMessage,
    bool? isInvitedUser,
  }) {
    return AuthState(
      status: status ?? this.status,
      user: user ?? this.user,
      errorMessage: errorMessage ?? this.errorMessage,
      isInvitedUser: isInvitedUser ?? this.isInvitedUser,
    );
  }
}

// ── Notifier ──────────────────────────────────────────────────────────────────
class AuthNotifier extends StateNotifier<AuthState> {
  final SupabaseClient _supabase;

  AuthNotifier(this._supabase) : super(const AuthState()) {
    _init();
  }

  void _init() {
    print('🔵 _init() — currentSession: ${_supabase.auth.currentSession?.user.id}');
    final session = _supabase.auth.currentSession;
    if (session != null) {
      print('🔵 _init() → appel _loadUserFromDb depuis currentSession');
      _loadUserFromDb(session.user.id);
    } else {
      state = state.copyWith(status: AuthStatus.unauthenticated);
    }

    _supabase.auth.onAuthStateChange.listen((data) {
      final event = data.event;
      print('🔵 onAuthStateChange — event: $event | session: ${data.session?.user.id}');
      if (event == AuthChangeEvent.signedOut) {
        state = const AuthState(status: AuthStatus.unauthenticated);
      }
      // Quand l'utilisateur clique sur le lien de confirmation email,
      // Supabase émet un signedIn — on charge alors le profil
      if (event == AuthChangeEvent.signedIn && data.session != null) {
        print('🔵 onAuthStateChange → appel _loadUserFromDb depuis listener');
        _loadUserFromDb(data.session!.user.id);
      }
    });
  }

  Future<void> _loadUserFromDb(String uid) async {
    final callId = DateTime.now().millisecondsSinceEpoch;
    print('🟢 [$callId] _loadUserFromDb START — uid: $uid');

    try {
      final data = await _supabase
          .from('users')
          .select('*, hospitals(name)')
          .eq('id', uid)
          .maybeSingle();

      print('🟢 [$callId] _loadUserFromDb RESULT — data is null: ${data == null}');

      // ── Détecter si l'invité doit définir son mot de passe ──────────────
      final needsPasswordSetup = data?['needs_password_setup'] as bool? ?? false;
      print('🟣 [$callId] needs_password_setup: $needsPasswordSetup | data: ${data?['needs_password_setup']}');
      if (data != null) {
        state = state.copyWith(
          status: AuthStatus.authenticated,
          user: UserModel.fromMap(data),
          isInvitedUser: needsPasswordSetup,
        );
        print('🟢 [$callId] state mis à jour → authenticated + user chargé + isInvitedUser=$needsPasswordSetup');
      } else {
        state = state.copyWith(status: AuthStatus.authenticated);
        print('🟢 [$callId] state mis à jour → authenticated SANS user (data null) + isInvitedUser inchangé=${state.isInvitedUser}');
      }
    } catch (e) {
      print('🔴 [$callId] _loadUserFromDb ERROR: $e');
      state = state.copyWith(
        status: AuthStatus.error,
        errorMessage: e.toString(),
      );
    }
  }

  // ── Login ──────────────────────────────────────────────────────────────────
  Future<void> signIn({required String email, required String password}) async {
    state = state.copyWith(status: AuthStatus.loading);
    try {
      // Nettoyage de l'email (évite les majuscules automatiques des claviers mobiles)
      final cleanEmail = email.trim().toLowerCase();

      // On tente directement la connexion sans requêter la table 'users' avant
      final res = await _supabase.auth.signInWithPassword(
        email: cleanEmail,
        password: password,
      );

      if (res.user != null) {
        await _loadUserFromDb(res.user!.id);
      }
    } on AuthException catch (e) {
      final msg = e.message.toLowerCase();

      // Si l'identifiant ou le mot de passe est faux, GoTrue renvoie 'invalid login credentials'
      if (msg.contains('invalid login credentials') ||
          msg.contains('invalid credentials')) {
        state = state.copyWith(
          status: AuthStatus.error, // Ou AuthStatus.wrongPassword selon ta logique UI
          errorMessage: 'Email ou mot de passe incorrect.',
        );
      } else {
        state = state.copyWith(
          status: AuthStatus.error,
          errorMessage: _translateAuthError(e.message),
        );
      }
    } catch (e) {
      state = state.copyWith(
        status: AuthStatus.error,
        errorMessage: 'Une erreur inattendue est survenue.',
      );
    }
  }
  // ── Inscription owner ──────────────────────────────────────────────────────
  Future<void> signUp({
    required String email,
    required String password,
    required String name,
    required String fonction,
  }) async {
    state = state.copyWith(status: AuthStatus.loading);
    try {
      final res = await _supabase.auth.signUp(
        email: email,
        password: password,
        data: {'name': name, 'fonction': fonction},
      );

      if (res.user != null && res.session == null) {
        // Confirmation email activée → utilisateur créé mais pas encore connecté
        state = state.copyWith(
          status: AuthStatus.needsEmailConfirmation,
        );
      } else if (res.user != null && res.session != null) {
        // Confirmation désactivée → connecté directement
        state = state.copyWith(status: AuthStatus.authenticated);
      } else {
        state = state.copyWith(
          status: AuthStatus.error,
          errorMessage: 'Inscription échouée. Veuillez réessayer.',
        );
      }
    } on AuthException catch (e) {
      state = state.copyWith(
        status: AuthStatus.error,
        errorMessage: _translateAuthError(e.message),
      );
    } catch (e) {
      state = state.copyWith(
        status: AuthStatus.error,
        errorMessage: 'Une erreur inattendue est survenue.',
      );
    }
  }

  // ── Mot de passe oublié ────────────────────────────────────────────────────
  Future<void> resetPassword({required String email}) async {
    state = state.copyWith(status: AuthStatus.loading);
    try {
      await _supabase.auth.resetPasswordForEmail(
        email,
        // Remplace par ton domaine réel (configuré dans Supabase → URL Configuration)
        redirectTo: 'https://TON_DOMAINE/auth?type=recovery',
      );
      // On repasse unauthenticated pour débloquer l'UI
      state = state.copyWith(status: AuthStatus.unauthenticated);
    } on AuthException catch (e) {
      state = state.copyWith(
        status: AuthStatus.error,
        errorMessage: _translateAuthError(e.message),
      );
    } catch (e) {
      state = state.copyWith(
        status: AuthStatus.error,
        errorMessage: 'Une erreur inattendue est survenue.',
      );
    }
  }

  // ── Définir mot de passe (post-invitation) ───────────────────────────────
  Future<void> updatePassword(String newPassword) async {
    state = state.copyWith(status: AuthStatus.loading);
    try {
      await _supabase.auth.updateUser(UserAttributes(password: newPassword));
      // Marquer le mot de passe comme défini en BDD
      final uid = _supabase.auth.currentUser?.id;
      if (uid != null) {
        await _supabase
            .from('users')
            .update({'needs_password_setup': false})
            .eq('id', uid);
        await _loadUserFromDb(uid);
      }
      state = state.copyWith(isInvitedUser: false);
    } on AuthException catch (e) {
      state = state.copyWith(
        status: AuthStatus.error,
        errorMessage: _translateAuthError(e.message),
      );
    } catch (e) {
      state = state.copyWith(
        status: AuthStatus.error,
        errorMessage: 'Erreur inattendue : $e',
      );
    }
  }

  // ── Logout ─────────────────────────────────────────────────────────────────
  Future<void> signOut() async {
    await _supabase.auth.signOut();
    state = const AuthState(status: AuthStatus.unauthenticated);
  }

  // Appelé après création hôpital + user en BDD
  void setUser(UserModel user) {
    state = state.copyWith(
      status: AuthStatus.authenticated,
      user: user,
    );
  }

  // ── Traduction des erreurs Supabase en français ────────────────────────────
  String _translateAuthError(String message) {
    final msg = message.toLowerCase();
    if (msg.contains('invalid login credentials') ||
        msg.contains('invalid credentials')) {
      return 'Email ou mot de passe incorrect.';
    }
    if (msg.contains('email not confirmed')) {
      return 'Veuillez confirmer votre email avant de vous connecter.';
    }
    if (msg.contains('user already registered') ||
        msg.contains('already been registered')) {
      return 'Cette adresse email est déjà utilisée.';
    }
    if (msg.contains('password should be at least')) {
      return 'Le mot de passe doit contenir au moins 6 caractères.';
    }
    if (msg.contains('rate limit')) {
      return 'Trop de tentatives. Veuillez patienter quelques minutes.';
    }
    // Fallback : message original
    return message;
  }
}

// ── Provider public ───────────────────────────────────────────────────────────
final authProvider = StateNotifierProvider<AuthNotifier, AuthState>((ref) {
  return AuthNotifier(ref.watch(supabaseClientProvider));
});

// Raccourci : uid de l'utilisateur connecté
final currentUidProvider = Provider<String?>((ref) {
  return Supabase.instance.client.auth.currentUser?.id;
});