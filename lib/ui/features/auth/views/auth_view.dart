import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/pulse_brand_icon.dart';
import '../view_models/auth_view_model.dart';

class AuthView extends StatefulWidget {
  const AuthView({super.key, required this.viewModel});

  final AuthViewModel viewModel;

  @override
  State<AuthView> createState() => _AuthViewState();
}

class _AuthViewState extends State<AuthView> {
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: ListenableBuilder(
          listenable: widget.viewModel,
          builder: (context, _) {
            final vm = widget.viewModel;
            return Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 420),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Center(child: PulseBrandIcon(size: 56)),
                      const SizedBox(height: 14),
                      const Text(
                        'PulseCare',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 28,
                          fontWeight: FontWeight.w800,
                          color: AppTheme.ink,
                        ),
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'Bem-Estar ao Seu Ritmo',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: AppTheme.mutedInk),
                      ),
                      const SizedBox(height: 24),
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(20),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Text(
                                vm.isLoginMode ? 'Entrar' : 'Criar conta',
                                style: const TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w700,
                                  color: AppTheme.ink,
                                ),
                              ),
                              const SizedBox(height: 16),
                              if (!vm.isLoginMode) ...[
                                TextField(
                                  controller: _nameController,
                                  textInputAction: TextInputAction.next,
                                  decoration: const InputDecoration(
                                    labelText: 'Como você quer ser chamado?',
                                    prefixIcon: Icon(Icons.person_outline),
                                  ),
                                ),
                                const SizedBox(height: 12),
                              ],
                              TextField(
                                controller: _emailController,
                                keyboardType: TextInputType.emailAddress,
                                textInputAction: TextInputAction.next,
                                decoration: const InputDecoration(
                                  labelText: 'E-mail',
                                  prefixIcon: Icon(Icons.email_outlined),
                                ),
                              ),
                              const SizedBox(height: 12),
                              TextField(
                                controller: _passwordController,
                                obscureText: true,
                                textInputAction: TextInputAction.done,
                                onSubmitted: (_) {
                                  if (!vm.isLoading) {
                                    vm.submit(
                                      email: _emailController.text,
                                      password: _passwordController.text,
                                      displayName: _nameController.text,
                                    );
                                  }
                                },
                                decoration: const InputDecoration(
                                  labelText: 'Senha',
                                  prefixIcon: Icon(Icons.lock_outline),
                                ),
                              ),
                              if (vm.errorMessage != null) ...[
                                const SizedBox(height: 12),
                                Text(
                                  vm.errorMessage!,
                                  style: const TextStyle(
                                    color: AppTheme.highRiskFg,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                              if (vm.infoMessage != null) ...[
                                const SizedBox(height: 12),
                                Text(
                                  vm.infoMessage!,
                                  style: const TextStyle(
                                    color: AppTheme.primaryDeep,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                              if (vm.canResendConfirmation) ...[
                                const SizedBox(height: 10),
                                OutlinedButton(
                                  onPressed: vm.isLoading
                                      ? null
                                      : () => vm.resendConfirmation(
                                          email: _emailController.text,
                                        ),
                                  child: const Text(
                                    'Reenviar e-mail de confirmação',
                                  ),
                                ),
                              ],
                              const SizedBox(height: 20),
                              FilledButton(
                                onPressed: vm.isLoading
                                    ? null
                                    : () => vm.submit(
                                        email: _emailController.text,
                                        password: _passwordController.text,
                                        displayName: _nameController.text,
                                      ),
                                child: vm.isLoading
                                    ? const SizedBox(
                                        height: 20,
                                        width: 20,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: Colors.white,
                                        ),
                                      )
                                    : Text(
                                        vm.isLoginMode ? 'Entrar' : 'Cadastrar',
                                      ),
                              ),
                              if (vm.isLoginMode) ...[
                                const SizedBox(height: 4),
                                TextButton(
                                  onPressed: vm.isLoading
                                      ? null
                                      : () => vm.requestPasswordReset(
                                          email: _emailController.text,
                                        ),
                                  child: const Text('Esqueci minha senha'),
                                ),
                              ],
                              const SizedBox(height: 4),
                              TextButton(
                                onPressed: vm.isLoading ? null : vm.toggleMode,
                                child: Text(
                                  vm.isLoginMode
                                      ? 'Ainda não tem conta? Cadastre-se'
                                      : 'Já tem conta? Entrar',
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
