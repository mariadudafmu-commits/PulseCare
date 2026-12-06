import 'package:supabase_flutter/supabase_flutter.dart';

/// Exception whose [message] is already written in clean, user-facing Portuguese.
class UserFacingException implements Exception {
  const UserFacingException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Translates Supabase Auth, PostgREST, Edge Function, and network exceptions
/// into short, direct Portuguese messages without exposing technical codes.
class AppErrorTranslator {
  const AppErrorTranslator._();

  static String toPtBr(Object error) {
    if (error is UserFacingException) {
      return error.message;
    }

    String code = '';
    String message = '';

    if (error is AuthException) {
      code = (error.code ?? '').trim().toLowerCase();
      message = error.message.trim().toLowerCase();
    } else if (error is PostgrestException) {
      code = (error.code ?? '').trim().toLowerCase();
      message = error.message.trim().toLowerCase();
    } else if (error is FunctionException) {
      code = '${error.status}';
      message = '${error.details ?? ''} ${error.reasonPhrase ?? ''}'
          .trim()
          .toLowerCase();
    } else {
      message = error.toString().trim().toLowerCase();
    }

    final combined = '$code $message';

    if (code == 'invalid_credentials' ||
        combined.contains('invalid login credentials')) {
      return 'E-mail ou senha incorretos.';
    }

    if (code == 'email_not_confirmed' ||
        combined.contains('email not confirmed')) {
      return 'Seu e-mail ainda não foi confirmado. Verifique sua caixa de entrada ou spam.';
    }

    if (code == 'user_already_exists' ||
        code == 'email_exists' ||
        combined.contains('user already registered') ||
        combined.contains('already been registered')) {
      return 'Este e-mail já está cadastrado. Faça login ou toque em "Esqueci minha senha".';
    }

    if (code == 'weak_password' || combined.contains('password should be')) {
      return 'A senha é muito fraca. Use pelo menos 6 caracteres.';
    }

    if (code == 'same_password' ||
        combined.contains('different from the old password')) {
      return 'A nova senha precisa ser diferente da senha atual.';
    }

    if (code == 'over_email_send_rate_limit' ||
        combined.contains('email rate limit exceeded')) {
      return 'Muitos e-mails enviados em sequência. Aguarde alguns minutos e tente novamente.';
    }

    if (code == 'over_request_rate_limit' ||
        code == 'too_many_requests' ||
        combined.contains('for security purposes, you can only request this') ||
        combined.contains('rate limit')) {
      return 'Muitas tentativas seguidas. Aguarde um minuto antes de tentar novamente.';
    }

    if (code == 'otp_expired' ||
        code == 'flow_state_expired' ||
        combined.contains('email link is invalid or has expired') ||
        combined.contains('token has expired') ||
        combined.contains('otp_expired')) {
      return 'Este link expirou ou já foi utilizado. Solicite um novo envio.';
    }

    if (code == 'validation_failed' ||
        code == 'email_address_invalid' ||
        combined.contains('unable to validate email address') ||
        combined.contains('invalid email')) {
      return 'Informe um endereço de e-mail válido.';
    }

    if (code == 'signup_disabled' || combined.contains('signup is disabled')) {
      return 'Novos cadastros estão temporariamente indisponíveis.';
    }

    if (code == 'user_not_found' || combined.contains('user not found')) {
      return 'Nenhuma conta encontrada com este e-mail.';
    }

    if (code == 'session_not_found' ||
        code == 'refresh_token_not_found' ||
        combined.contains('jwt expired') ||
        combined.contains('invalid refresh token')) {
      return 'Sua sessão expirou. Entre novamente.';
    }

    if (combined.contains('socketexception') ||
        combined.contains('failed host lookup') ||
        combined.contains('network is unreachable') ||
        combined.contains('clientexception') ||
        combined.contains('connection refused') ||
        combined.contains('connection closed') ||
        combined.contains('timed out') ||
        combined.contains('timeoutexception')) {
      return 'Sem conexão com a internet. Verifique sua rede e tente novamente.';
    }

    return 'Não foi possível concluir a operação agora. Tente novamente em instantes.';
  }
}
