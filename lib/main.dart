import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'core/config/app_config.dart';
import 'core/utils/error_translator.dart';
import 'data/repositories/wellness_repository.dart';
import 'data/services/gemini_direct_service.dart';
import 'data/services/local_storage_service.dart';
import 'data/services/supabase_wellness_service.dart';
import 'ui/core/theme/app_theme.dart';
import 'ui/features/auth/view_models/auth_view_model.dart';
import 'ui/features/auth/views/auth_view.dart';
import 'ui/features/home/view_models/wellness_view_model.dart';
import 'ui/features/home/views/pulse_shell_view.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final isAndroidRuntime =
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  if (!isAndroidRuntime) {
    runApp(const _AndroidOnlyNoticeApp());
    return;
  }

  if (AppConfig.isSupabaseConfigured) {
    await Supabase.initialize(
      url: AppConfig.supabaseUrl,
      publishableKey: AppConfig.supabaseKey,
    );
  }

  runApp(const PulseCareApp());
}

class PulseCareApp extends StatelessWidget {
  const PulseCareApp({super.key, this.repositoryOverride});

  /// Allows injecting a deterministic repository in widget tests.
  final WellnessRepository? repositoryOverride;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'PulseCare',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      home: _buildHome(),
    );
  }

  Widget _buildHome() {
    if (repositoryOverride != null) {
      return _ManagedShellHost(repository: repositoryOverride!);
    }

    final directGemini = AppConfig.isDirectGeminiConfigured
        ? GeminiDirectService()
        : null;

    if (!AppConfig.isSupabaseConfigured) {
      return _ManagedShellHost(
        repository: LocalWellnessRepository(
          storage: LocalStorageService(),
          directGemini: directGemini,
        ),
      );
    }

    final supabaseService = SupabaseWellnessService(Supabase.instance.client);
    return _SupabaseAuthGate(
      service: supabaseService,
      directGemini: directGemini,
    );
  }
}

/// Owns the [WellnessViewModel] lifecycle cleanly so it is never recreated on
/// rebuild or leaked when unmounted.
class _ManagedShellHost extends StatefulWidget {
  const _ManagedShellHost({required this.repository});

  final WellnessRepository repository;

  @override
  State<_ManagedShellHost> createState() => _ManagedShellHostState();
}

class _ManagedShellHostState extends State<_ManagedShellHost> {
  late final WellnessViewModel _viewModel;

  @override
  void initState() {
    super.initState();
    _viewModel = WellnessViewModel(repository: widget.repository);
  }

  @override
  void dispose() {
    _viewModel.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return PulseShellView(viewModel: _viewModel);
  }
}

class _SupabaseAuthGate extends StatefulWidget {
  const _SupabaseAuthGate({required this.service, this.directGemini});

  final SupabaseWellnessService service;
  final GeminiDirectService? directGemini;

  @override
  State<_SupabaseAuthGate> createState() => _SupabaseAuthGateState();
}

class _SupabaseAuthGateState extends State<_SupabaseAuthGate> {
  late final AuthViewModel _authViewModel;
  late final StreamSubscription<AuthState> _authSubscription;

  WellnessViewModel? _wellnessViewModel;
  String? _activeUserId;
  bool _isPasswordRecovery = false;

  @override
  void initState() {
    super.initState();
    _authViewModel = AuthViewModel(authService: widget.service);
    _syncUser(widget.service.currentUser);
    _authSubscription = widget.service.onAuthStateChange.listen((authState) {
      if (!mounted) return;
      if (authState.event == AuthChangeEvent.passwordRecovery) {
        setState(() {
          _isPasswordRecovery = true;
          _syncUser(authState.session?.user ?? widget.service.currentUser);
        });
        return;
      }
      final nextUser = authState.session?.user ?? widget.service.currentUser;
      if (nextUser?.id != _activeUserId) {
        setState(() {
          if (nextUser == null) _isPasswordRecovery = false;
          _syncUser(nextUser);
        });
      }
    });
  }

  void _syncUser(User? user) {
    if (user == null) {
      _activeUserId = null;
      _wellnessViewModel?.dispose();
      _wellnessViewModel = null;
      return;
    }

    if (_activeUserId != user.id || _wellnessViewModel == null) {
      _activeUserId = user.id;
      _wellnessViewModel?.dispose();
      _wellnessViewModel = WellnessViewModel(
        repository: SupabaseWellnessRepository(
          service: widget.service,
          directGemini: widget.directGemini,
        ),
      );
    }
  }

  @override
  void dispose() {
    _authSubscription.cancel();
    _authViewModel.dispose();
    _wellnessViewModel?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_isPasswordRecovery) {
      return _PasswordRecoveryView(
        service: widget.service,
        onCompleted: () {
          if (!mounted) return;
          setState(() {
            _isPasswordRecovery = false;
            _syncUser(widget.service.currentUser);
          });
        },
        onCancel: () async {
          await widget.service.signOut();
          if (!mounted) return;
          setState(() {
            _isPasswordRecovery = false;
            _syncUser(null);
          });
        },
      );
    }

    final vm = _wellnessViewModel;
    final userId = _activeUserId;
    if (vm == null || userId == null) {
      return AuthView(viewModel: _authViewModel);
    }

    return PulseShellView(
      key: ValueKey(userId),
      viewModel: vm,
      onSignOut: widget.service.signOut,
    );
  }
}

class _PasswordRecoveryView extends StatefulWidget {
  const _PasswordRecoveryView({
    required this.service,
    required this.onCompleted,
    required this.onCancel,
  });

  final SupabaseWellnessService service;
  final VoidCallback onCompleted;
  final Future<void> Function() onCancel;

  @override
  State<_PasswordRecoveryView> createState() => _PasswordRecoveryViewState();
}

class _PasswordRecoveryViewState extends State<_PasswordRecoveryView> {
  final _passwordController = TextEditingController();
  final _confirmController = TextEditingController();
  bool _isSaving = false;
  String? _errorMessage;

  @override
  void dispose() {
    _passwordController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  Future<void> _saveNewPassword() async {
    final password = _passwordController.text;
    final confirm = _confirmController.text;
    if (password.length < 6) {
      setState(() {
        _errorMessage = 'A nova senha precisa ter pelo menos 6 caracteres.';
      });
      return;
    }
    if (password != confirm) {
      setState(() {
        _errorMessage = 'As senhas informadas não conferem.';
      });
      return;
    }

    setState(() {
      _isSaving = true;
      _errorMessage = null;
    });

    try {
      await widget.service.updatePassword(password);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Senha atualizada com sucesso!'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      widget.onCompleted();
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _errorMessage = AppErrorTranslator.toPtBr(error);
      });
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Text(
                        'Definir nova senha',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.ink,
                        ),
                      ),
                      const SizedBox(height: 6),
                      const Text(
                        'Escolha uma nova senha para acessar sua conta do PulseCare.',
                        style: TextStyle(
                          fontSize: 13,
                          color: AppTheme.mutedInk,
                        ),
                      ),
                      const SizedBox(height: 16),
                      TextField(
                        controller: _passwordController,
                        obscureText: true,
                        textInputAction: TextInputAction.next,
                        decoration: const InputDecoration(
                          labelText: 'Nova senha',
                          prefixIcon: Icon(Icons.lock_outline),
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _confirmController,
                        obscureText: true,
                        textInputAction: TextInputAction.done,
                        onSubmitted: (_) {
                          if (!_isSaving) _saveNewPassword();
                        },
                        decoration: const InputDecoration(
                          labelText: 'Confirmar nova senha',
                          prefixIcon: Icon(Icons.lock_reset_rounded),
                        ),
                      ),
                      if (_errorMessage != null) ...[
                        const SizedBox(height: 12),
                        Text(
                          _errorMessage!,
                          style: const TextStyle(
                            color: AppTheme.highRiskFg,
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                      const SizedBox(height: 18),
                      FilledButton(
                        onPressed: _isSaving ? null : _saveNewPassword,
                        child: _isSaving
                            ? const SizedBox(
                                height: 20,
                                width: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Text('Salvar nova senha'),
                      ),
                      const SizedBox(height: 8),
                      TextButton(
                        onPressed: _isSaving ? null : widget.onCancel,
                        child: const Text('Cancelar e voltar ao login'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _AndroidOnlyNoticeApp extends StatelessWidget {
  const _AndroidOnlyNoticeApp();

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'PulseCare',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      home: const Scaffold(
        body: Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Card(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.android_rounded,
                      size: 56,
                      color: AppTheme.primaryDeep,
                    ),
                    SizedBox(height: 12),
                    Text(
                      'PulseCare — Exclusivo para Android',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: AppTheme.ink,
                      ),
                    ),
                    SizedBox(height: 8),
                    Text(
                      'Esta versão está disponível apenas para dispositivos Android no momento.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: AppTheme.mutedInk),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
