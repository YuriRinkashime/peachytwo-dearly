import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/dearly_theme.dart';
import '../../../core/widgets/dearly_duo.dart';
import '../../../core/widgets/pastel_card.dart';
import '../../../core/widgets/pastel_selector.dart';
import 'auth_controller.dart';
import 'welcome_screen.dart';

enum AuthMode {
  signIn,
  signUp;

  static AuthMode fromQuery(String? raw) {
    if (raw?.toLowerCase() == 'signup') return AuthMode.signUp;
    return AuthMode.signIn;
  }
}

class AuthScreen extends ConsumerStatefulWidget {
  const AuthScreen({super.key, this.initialMode = AuthMode.signIn});

  final AuthMode initialMode;

  @override
  ConsumerState<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends ConsumerState<AuthScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  late bool _isSignUp;
  bool _obscurePassword = true;
  String? _infoMessage;

  @override
  void initState() {
    super.initState();
    _isSignUp = widget.initialMode == AuthMode.signUp;
  }

  @override
  void didUpdateWidget(covariant AuthScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialMode != oldWidget.initialMode) {
      _isSignUp = widget.initialMode == AuthMode.signUp;
      _infoMessage = null;
      _confirmPasswordController.clear();
    }
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  void _toggleMode(bool signUp) {
    if (_isSignUp == signUp) return;
    ref.read(authControllerProvider.notifier).clearError();
    setState(() {
      _isSignUp = signUp;
      _infoMessage = null;
      _confirmPasswordController.clear();
    });
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    HapticFeedback.lightImpact();
    FocusScope.of(context).unfocus();
    setState(() => _infoMessage = null);

    final controller = ref.read(authControllerProvider.notifier);
    final email = _emailController.text.trim();
    final password = _passwordController.text;

    if (_isSignUp) {
      final outcome = await controller.signUp(email: email, password: password);
      if (!mounted) return;
      if (outcome == SignUpOutcome.confirmationRequired) {
        setState(() {
          _infoMessage =
              'We sent a confirmation link to $email. Confirm it, then sign in!';
          _isSignUp = false;
          _passwordController.clear();
          _confirmPasswordController.clear();
        });
      }
    } else {
      await controller.signIn(email: email, password: password);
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

    final router = GoRouter.maybeOf(context);
    final canPop = Navigator.of(context).canPop();
    final showBackButton = canPop || router != null;

    return Scaffold(
      appBar: showBackButton
          ? AppBar(
              leading: IconButton(
                tooltip: 'Back to Welcome',
                icon: const Icon(Icons.arrow_back_rounded),
                onPressed: isLoading
                    ? null
                    : () {
                        ref.read(authControllerProvider.notifier).clearError();
                        if (Navigator.of(context).canPop()) {
                          Navigator.of(context).pop();
                        } else {
                          context.go('/welcome');
                        }
                      },
              ),
            )
          : null,
      extendBodyBehindAppBar: true,
      body: DearlyBackground(
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: PastelCard(
                  padding: const EdgeInsets.all(26),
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
                            child: Hero(
                              tag: kDearlyDuoHeroTag,
                              child: DearlyDuo(
                                symbol: _isSignUp
                                    ? Icons.auto_awesome_rounded
                                    : Icons.favorite_rounded,
                                animate: false,
                              ),
                            ),
                          ),
                                  const SizedBox(height: 12),
                                  Text(
                                    'Peachytwo Dearly',
                                    textAlign: TextAlign.center,
                                    style: text.headlineMedium,
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    _isSignUp
                                        ? 'Create an account for your shared space.'
                                        : 'Welcome back to your little space for two.',
                                    textAlign: TextAlign.center,
                                    style: text.bodyMedium,
                                  ),
                                  const SizedBox(height: 22),
                                  PastelSelector(
                                    labels: const ['Sign In', 'Sign Up'],
                                    flat: true,
                                    selectedIndex: _isSignUp ? 1 : 0,
                                    onChanged: isLoading
                                        ? null
                                        : (i) => _toggleMode(i == 1),
                                  ),
                                  const SizedBox(height: 20),
                                  if (errorMessage != null) ...[
                                    _StatusBanner(
                                      message: errorMessage,
                                      isError: true,
                                    ),
                                    const SizedBox(height: 14),
                                  ],
                                  if (_infoMessage != null) ...[
                                    _StatusBanner(
                                      message: _infoMessage!,
                                      isError: false,
                                    ),
                                    const SizedBox(height: 14),
                                  ],
                                  TextFormField(
                                    controller: _emailController,
                                    enabled: !isLoading,
                                    keyboardType: TextInputType.emailAddress,
                                    autofillHints: const [AutofillHints.email],
                                    textInputAction: TextInputAction.next,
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
                                  const SizedBox(height: 14),
                                  TextFormField(
                                    controller: _passwordController,
                                    enabled: !isLoading,
                                    obscureText: _obscurePassword,
                                    autofillHints: _isSignUp
                                        ? const [AutofillHints.newPassword]
                                        : const [AutofillHints.password],
                                    textInputAction: _isSignUp
                                        ? TextInputAction.next
                                        : TextInputAction.done,
                                    onFieldSubmitted: (_) {
                                      if (!_isSignUp) _submit();
                                    },
                                    decoration: InputDecoration(
                                      labelText: 'Password',
                                      hintText: _isSignUp
                                          ? 'At least 6 characters'
                                          : null,
                                      prefixIcon: const Icon(
                                        Icons.lock_outline_rounded,
                                      ),
                                      suffixIcon: IconButton(
                                        tooltip: _obscurePassword
                                            ? 'Show password'
                                            : 'Hide password',
                                        onPressed: () => setState(
                                          () => _obscurePassword =
                                              !_obscurePassword,
                                        ),
                                        icon: Icon(
                                          _obscurePassword
                                              ? Icons.visibility_off_outlined
                                              : Icons.visibility_outlined,
                                        ),
                                      ),
                                    ),
                                    validator: (value) {
                                      final pw = value ?? '';
                                      if (pw.isEmpty) {
                                        return 'Please enter your password.';
                                      }
                                      if (pw.length < 6) {
                                        return 'Password must be at least 6 characters.';
                                      }
                                      return null;
                                    },
                                  ),
                                  if (_isSignUp) ...[
                                    const SizedBox(height: 14),
                                    TextFormField(
                                      controller: _confirmPasswordController,
                                      enabled: !isLoading,
                                      obscureText: _obscurePassword,
                                      textInputAction: TextInputAction.done,
                                      onFieldSubmitted: (_) => _submit(),
                                      decoration: const InputDecoration(
                                        labelText: 'Confirm Password',
                                        prefixIcon: Icon(
                                          Icons.verified_user_outlined,
                                        ),
                                      ),
                                      validator: (value) {
                                        if (value != _passwordController.text) {
                                          return 'Passwords do not match.';
                                        }
                                        return null;
                                      },
                                    ),
                                  ],
                                  if (!_isSignUp)
                                    Align(
                                      alignment: Alignment.centerRight,
                                      child: TextButton(
                                        onPressed: isLoading
                                            ? null
                                            : () => context.push(
                                                '/auth/forgot-password',
                                              ),
                                        child: const Text('Forgot password?'),
                                      ),
                                    )
                                  else
                                    const SizedBox(height: 18),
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
                                        : Text(
                                            _isSignUp
                                                ? 'Create Account'
                                                : 'Sign In',
                                          ),
                                  ),
                        ],
                      ),
                    ),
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

class _StatusBanner extends StatelessWidget {
  const _StatusBanner({required this.message, required this.isError});

  final String message;
  final bool isError;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final palette = context.dearlyPalette;
    final accent = isError ? colorScheme.error : palette.primaryDeep;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.11),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: accent.withValues(alpha: 0.32)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            isError
                ? Icons.error_outline_rounded
                : Icons.mark_email_read_rounded,
            size: 20,
            color: accent,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: palette.textPrimary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
