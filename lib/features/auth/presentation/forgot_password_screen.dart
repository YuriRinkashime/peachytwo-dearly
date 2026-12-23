import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/dearly_theme.dart';
import '../../../core/widgets/dearly_duo.dart';
import '../../../core/widgets/pastel_card.dart';
import 'auth_controller.dart';

class ForgotPasswordScreen extends ConsumerStatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  ConsumerState<ForgotPasswordScreen> createState() =>
      _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends ConsumerState<ForgotPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  bool _sent = false;

  @override
  void dispose() {
    _emailController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    HapticFeedback.lightImpact();
    FocusScope.of(context).unfocus();

    final ok = await ref
        .read(authControllerProvider.notifier)
        .sendPasswordResetEmail(_emailController.text.trim());
    if (!mounted) return;
    if (ok) {
      setState(() => _sent = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authControllerProvider);
    final isLoading = authState.isLoading;
    final palette = context.dearlyPalette;
    final text = Theme.of(context).textTheme;
    final errorMessage = authState.whenOrNull(
      error: (err, _) => friendlyAuthError(err),
    );

    return Scaffold(
      appBar: AppBar(title: const Text('Reset Password')),
      extendBodyBehindAppBar: true,
      body: DearlyBackground(
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child:
                    PastelCard(
                          child: AnimatedSize(
                            duration: MediaQuery.disableAnimationsOf(context)
                                ? Duration.zero
                                : 300.ms,
                            curve: Curves.easeOutCubic,
                            alignment: Alignment.topCenter,
                            child: Form(
                              key: _formKey,
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Center(
                                    child: DearlyDuo(
                                      symbol: _sent
                                          ? Icons.mark_email_read_rounded
                                          : Icons.key_rounded,
                                    ),
                                  ),
                                  const SizedBox(height: 12),
                                  Text(
                                    _sent
                                        ? 'Check Your Inbox'
                                        : 'Forgot Your Password?',
                                    textAlign: TextAlign.center,
                                    style: text.headlineSmall,
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    _sent
                                        ? 'If an account exists for ${_emailController.text.trim()}, we sent a password reset link.'
                                        : 'Enter your email and we’ll send you a reset link to get you back in.',
                                    textAlign: TextAlign.center,
                                    style: text.bodyMedium,
                                  ),
                                  const SizedBox(height: 20),
                                  if (errorMessage != null && !_sent) ...[
                                    Container(
                                      padding: const EdgeInsets.all(12),
                                      decoration: BoxDecoration(
                                        color: Theme.of(context)
                                            .colorScheme
                                            .error
                                            .withValues(alpha: 0.11),
                                        borderRadius: BorderRadius.circular(16),
                                      ),
                                      child: Text(
                                        errorMessage,
                                        style: text.bodySmall?.copyWith(
                                          color: palette.textPrimary,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 14),
                                  ],
                                  if (!_sent) ...[
                                    TextFormField(
                                      controller: _emailController,
                                      enabled: !isLoading,
                                      keyboardType: TextInputType.emailAddress,
                                      textInputAction: TextInputAction.done,
                                      onFieldSubmitted: (_) => _submit(),
                                      decoration: const InputDecoration(
                                        labelText: 'Email',
                                        hintText: 'you@example.com',
                                        prefixIcon: Icon(
                                          Icons.mail_outline_rounded,
                                        ),
                                      ),
                                      validator: (value) {
                                        final email = (value ?? '').trim();
                                        if (email.isEmpty) {
                                          return 'Please enter your email.';
                                        }
                                        if (!email.contains('@') ||
                                            !email.contains('.')) {
                                          return 'Please enter a valid email address.';
                                        }
                                        return null;
                                      },
                                    ),
                                    const SizedBox(height: 20),
                                    FilledButton(
                                      onPressed: isLoading ? null : _submit,
                                      child: isLoading
                                          ? SizedBox(
                                              width: 20,
                                              height: 20,
                                              child: CircularProgressIndicator(
                                                strokeWidth: 2.4,
                                                color: palette.onPrimary,
                                              ),
                                            )
                                          : const Text('Send Reset Link'),
                                    ),
                                  ] else ...[
                                    FilledButton(
                                      onPressed: () => context.pop(),
                                      child: const Text('Back to Sign In'),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ),
                        )
                        .animate(
                          autoPlay: !MediaQuery.disableAnimationsOf(context),
                          value: MediaQuery.disableAnimationsOf(context)
                              ? 1
                              : 0,
                        )
                        .fadeIn(duration: 340.ms, curve: Curves.easeOutCubic)
                        .slideY(
                          begin: 0.04,
                          end: 0,
                          curve: Curves.easeOutCubic,
                        ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
