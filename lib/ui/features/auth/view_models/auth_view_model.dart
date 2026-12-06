import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../core/utils/error_translator.dart';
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

  bool _canResendConfirmation = false;
  bool get canResendConfirmation => _canResendConfirmation;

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
    _canResendConfirmation = false;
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
      _infoMessage = null;
      _safeNotify();
      return;
    }
    if (password.length < 6) {
      _errorMessage = 'A senha precisa ter pelo menos 6 caracteres.';
      _infoMessage = null;
      _safeNotify();
      return;
    }

    _isLoading = true;
    _errorMessage = null;
    _infoMessage = null;
    _canResendConfirmation = false;
    _safeNotify();

    try {
      if (_isLoginMode) {
        await _authService.signIn(email: trimmedEmail, password: password);
      } else {
        final response = await _authService.signUp(
          email: trimmedEmail,
          password: password,
          displayName: displayName.trim().isEmpty
              ? 'Estudante'
              : displayName.trim(),
        );
        final identities = response.user?.identities;
        if (identities != null && identities.isEmpty) {
          _errorMessage =
              'Este e-mail já possui cadastro. Faça login ou toque em "Esqueci minha senha".';
          _isLoginMode = true;
          return;
        }
        if (response.session == null && _authService.currentUser == null) {
          _infoMessage =
              'Conta criada! Enviamos um link de confirmação para o seu e-mail.';
          _canResendConfirmation = true;
        }
      }
    } catch (error) {
      _errorMessage = AppErrorTranslator.toPtBr(error);
      _canResendConfirmation =
          (error is AuthException && error.code == 'email_not_confirmed') ||
          error.toString().toLowerCase().contains('email not confirmed');
    } finally {
      _isLoading = false;
      _safeNotify();
    }
  }

  Future<void> requestPasswordReset({required String email}) async {
    final trimmedEmail = email.trim();
    if (!_emailRegex.hasMatch(trimmedEmail)) {
      _errorMessage = 'Informe seu e-mail acima para recuperar a senha.';
      _infoMessage = null;
      _safeNotify();
      return;
    }

    _isLoading = true;
    _errorMessage = null;
    _infoMessage = null;
    _safeNotify();

    try {
      await _authService.resetPassword(email: trimmedEmail);
      _infoMessage =
          'Enviamos um link de recuperação de senha para o seu e-mail.';
    } catch (error) {
      _errorMessage = AppErrorTranslator.toPtBr(error);
    } finally {
      _isLoading = false;
      _safeNotify();
    }
  }

  Future<void> resendConfirmation({required String email}) async {
    final trimmedEmail = email.trim();
    if (!_emailRegex.hasMatch(trimmedEmail)) {
      _errorMessage = 'Informe um endereço de e-mail válido.';
      _infoMessage = null;
      _safeNotify();
      return;
    }

    _isLoading = true;
    _errorMessage = null;
    _infoMessage = null;
    _safeNotify();

    try {
      await _authService.resendSignupConfirmation(email: trimmedEmail);
      _infoMessage = 'Reenviamos o link de confirmação para o seu e-mail.';
    } catch (error) {
      _errorMessage = AppErrorTranslator.toPtBr(error);
    } finally {
      _isLoading = false;
      _safeNotify();
    }
  }
}
