import 'package:flutter/foundation.dart';

import '../../../../data/services/supabase_wellness_service.dart';

class AuthViewModel extends ChangeNotifier {
  AuthViewModel({required this._authService});

  final SupabaseWellnessService _authService;

  static final RegExp _emailRegex = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

  bool _disposed = false;
  bool _isLoginMode = true;
  bool get isLoginMode => _isLoginMode;

  bool _isLoading = false;
  bool get isLoading => _isLoading;

  String? _errorMessage;
  String? get errorMessage => _errorMessage;

  String? _infoMessage;
  String? get infoMessage => _infoMessage;

  void _safeNotify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  void toggleMode() {
    _isLoginMode = !_isLoginMode;
    _errorMessage = null;
    _infoMessage = null;
    _safeNotify();
  }

  Future<void> submit({
    required String email,
    required String password,
    required String displayName,
  }) async {
    final trimmedEmail = email.trim();
    if (!_emailRegex.hasMatch(trimmedEmail)) {
      _errorMessage = 'Informe um endereço de e-mail válido.';
      _safeNotify();
      return;
    }
    if (password.length < 6) {
      _errorMessage = 'A senha precisa ter pelo menos 6 caracteres.';
      _safeNotify();
      return;
    }

    _isLoading = true;
    _errorMessage = null;
    _infoMessage = null;
    _safeNotify();

    try {
      if (_isLoginMode) {
        await _authService.signIn(email: trimmedEmail, password: password);
      } else {
        await _authService.signUp(
          email: trimmedEmail,
          password: password,
          displayName: displayName.trim().isEmpty
              ? 'Estudante'
              : displayName.trim(),
        );
        if (_authService.currentUser == null) {
          _infoMessage = 'Conta criada! Verifique seu e-mail caso a confirmação esteja ativa no Supabase.';
        }
      }
    } catch (error) {
      _errorMessage = error
          .toString()
          .replaceFirst('AuthException: ', '')
          .replaceFirst('Exception: ', '');
    } finally {
      _isLoading = false;
      _safeNotify();
    }
  }
}
