import 'package:flutter_test/flutter_test.dart';
import 'package:pulsecare/core/utils/error_translator.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  group('AppErrorTranslator QA', () {
    test('translates common Supabase AuthException messages to clean PT-BR', () {
      expect(
        AppErrorTranslator.toPtBr(
          const AuthException(
            'Invalid login credentials',
            code: 'invalid_credentials',
          ),
        ),
        'E-mail ou senha incorretos.',
      );

      expect(
        AppErrorTranslator.toPtBr(
          const AuthException(
            'Email not confirmed',
            code: 'email_not_confirmed',
          ),
        ),
        'Seu e-mail ainda não foi confirmado. Verifique sua caixa de entrada ou spam.',
      );

      expect(
        AppErrorTranslator.toPtBr(
          const AuthException(
            'User already registered',
            code: 'user_already_exists',
          ),
        ),
        'Este e-mail já está cadastrado. Faça login ou toque em "Esqueci minha senha".',
      );

      expect(
        AppErrorTranslator.toPtBr(
          const AuthException(
            'Email rate limit exceeded',
            code: 'over_email_send_rate_limit',
          ),
        ),
        'Muitos e-mails enviados em sequência. Aguarde alguns minutos e tente novamente.',
      );

      expect(
        AppErrorTranslator.toPtBr(
          const AuthException(
            'Email link is invalid or has expired',
            code: 'otp_expired',
          ),
        ),
        'Este link expirou ou já foi utilizado. Solicite um novo envio.',
      );
    });

    test('translates network errors and preserves UserFacingException', () {
      expect(
        AppErrorTranslator.toPtBr(
          Exception('SocketException: Failed host lookup'),
        ),
        'Sem conexão com a internet. Verifique sua rede e tente novamente.',
      );

      expect(
        AppErrorTranslator.toPtBr(
          const UserFacingException('Mensagem direta em português.'),
        ),
        'Mensagem direta em português.',
      );
    });

    test('never leaks raw English or exception class names on unknown errors', () {
      final translated = AppErrorTranslator.toPtBr(
        Exception('Unexpected HTTP 500 internal server error: {raw: true}'),
      );
      expect(
        translated,
        'Não foi possível concluir a operação agora. Tente novamente em instantes.',
      );
      expect(translated.contains('Exception'), isFalse);
      expect(translated.contains('500'), isFalse);
    });
  });
}
