import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/backend/backend_gateway.dart';
import '../../../core/router/app_router.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text.dart';
import '../../../core/widgets/widgets.dart';
import '../presentation/auth_controller.dart';

/// Centered card layout shared by the auth screens (no bottom nav).
class AuthShell extends StatelessWidget {
  const AuthShell({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final isDark = context.isDarkTheme;
    return Scaffold(
      backgroundColor: c.bg,
      body: DecoratedBox(
        decoration: BoxDecoration(
          gradient: isDark ? AppGradients.page : null,
          color: isDark ? null : c.bg,
        ),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(18),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 460),
                child: AppCard(padding: 22, child: child),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class AuthHeader extends StatelessWidget {
  const AuthHeader({
    this.title,
    this.titleWidget,
    required this.subtitle,
    super.key,
  });

  final String? title;
  final Widget? titleWidget;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final titleStyle = AppText.screenTitle.copyWith(
      fontSize: 20,
      color: c.textPrimary,
    );
    return Row(
      children: [
        const QuantaChainMark(size: 36),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (titleWidget != null)
                titleWidget!
              else
                Text(title ?? '', style: titleStyle),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: AppText.kicker.copyWith(color: c.textMuted),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class AuthErrorBox extends StatelessWidget {
  const AuthErrorBox({required this.message, super.key});

  final String message;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        color: c.dangerSoft,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: c.negative.withValues(alpha: 0.4)),
      ),
      child: Text(message, style: AppText.caption.copyWith(color: c.negative)),
    );
  }
}

class SignInScreen extends ConsumerStatefulWidget {
  const SignInScreen({super.key});

  @override
  ConsumerState<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends ConsumerState<SignInScreen> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _code = TextEditingController();
  bool _showPassword = false;
  bool _adminMode = false;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    _code.dispose();
    super.dispose();
  }

  Future<void> _oauth(String provider) async {
    final controller = ref.read(authControllerProvider.notifier);
    final url = await controller.oauthStart(provider);
    if (!mounted) return;
    if (url == null) {
      controller.setError('$provider OAuth is not configured.');
      return;
    }
    final uri = Uri.tryParse(url);
    if (uri != null) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
    if (!mounted) return;
    controller.setError(
      'Complete sign-in in the browser. Mobile OAuth redirects must be '
      'registered by the backend (see docs/BACKEND_CHANGES_NEEDED.md).',
    );
  }

  void _setAdminMode(bool value) {
    setState(() => _adminMode = value);
    if (value && BackendConfig.useMock) {
      _email.text = 'admin@quantachain.app';
      _password.text = 'Admin1234!';
    }
  }

  Future<void> _submitLogin() async {
    final ok = await ref
        .read(authControllerProvider.notifier)
        .login(email: _email.text.trim(), password: _password.text);
    if (!mounted || !ok) return;
    context.go(_adminMode ? AppRoutes.admin : AppRoutes.home);
  }

  Future<void> _submitMfa() async {
    final ok = await ref
        .read(authControllerProvider.notifier)
        .verifyMfa(_code.text.trim());
    if (!mounted || !ok) return;
    context.go(_adminMode ? AppRoutes.admin : AppRoutes.home);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final auth = ref.watch(authControllerProvider);
    final controller = ref.read(authControllerProvider.notifier);

    if (auth.isSignedIn && auth.user != null) {
      return AuthShell(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AuthHeader(
              title: 'Active Session',
              subtitle: 'Signed in as ${auth.user!.email}',
            ),
            const SizedBox(height: 14),
            Text(
              'You are already authenticated '
              '(${auth.isAdmin ? 'Administrator' : 'Researcher'} role).',
              style: AppText.body.copyWith(color: c.textSecondary),
            ),
            const SizedBox(height: 18),
            PrimaryButton(
              label: 'Go to Dashboard',
              onPressed: () => context.go('/'),
            ),
            const SizedBox(height: 8),
            SecondaryButton(
              label: 'Sign Out',
              onPressed: () => controller.logout(),
            ),
          ],
        ),
      );
    }

    final mfa = auth.mfaToken;
    final titleStyle = AppText.screenTitle.copyWith(
      fontSize: 20,
      color: c.textPrimary,
    );
    return AuthShell(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AuthHeader(
            titleWidget: _adminMode
                ? Text('Administrator Sign in', style: titleStyle)
                : Text.rich(
                    TextSpan(
                      style: titleStyle,
                      children: [
                        const TextSpan(text: 'Sign in to '),
                        brandTextSpan(context, style: titleStyle),
                      ],
                    ),
                  ),
            subtitle: _adminMode
                ? 'Access the operations console'
                : 'Access your account',
          ),
          const SizedBox(height: 14),
          SegmentedTabs(
            tabs: const ['Researcher', 'Administrator'],
            selected: _adminMode ? 'Administrator' : 'Researcher',
            onSelected: (tab) => _setAdminMode(tab == 'Administrator'),
          ),
          const SizedBox(height: 14),
          if (_adminMode) ...[
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: c.accentSoft,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: c.primary.withValues(alpha: 0.4)),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.admin_panel_settings_outlined,
                    size: 18,
                    color: c.accentText,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Administrator access is enforced by the server '
                      '(RBAC). Sign in with an account that has the admin role.',
                      style: AppText.captionSmall.copyWith(
                        color: c.textSecondary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
          ],
          if (auth.errorMessage != null)
            AuthErrorBox(message: auth.errorMessage!),
          if (mfa == null) ...[
            AppTextField(
              label: 'Email address',
              hint: 'researcher@quantachain.local',
              controller: _email,
              keyboardType: TextInputType.emailAddress,
              autofillHints: const [AutofillHints.email],
            ),
            const SizedBox(height: 12),
            AppTextField(
              label: 'Password',
              controller: _password,
              obscureText: !_showPassword,
              autofillHints: const [AutofillHints.password],
              suffix: IconButton(
                tooltip: _showPassword ? 'Hide password' : 'Show password',
                onPressed: () => setState(() => _showPassword = !_showPassword),
                icon: Icon(
                  _showPassword ? Icons.visibility_off : Icons.visibility,
                  size: 18,
                ),
              ),
            ),
            Align(
              alignment: Alignment.centerRight,
              child: LinkButton(
                label: 'Forgot password?',
                onPressed: () => context.push('/auth/forgot-password'),
              ),
            ),
            const SizedBox(height: 6),
            PrimaryButton(
              label: 'Sign in',
              icon: Icons.login,
              isLoading: auth.isSubmitting,
              onPressed: _submitLogin,
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                Expanded(child: Divider(color: c.border)),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  child: Text(
                    'OR CONTINUE WITH',
                    style: AppText.kicker.copyWith(color: c.textMuted),
                  ),
                ),
                Expanded(child: Divider(color: c.border)),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: SecondaryButton(
                    label: 'Google',
                    onPressed: () => _oauth('google'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: SecondaryButton(
                    label: 'GitHub',
                    onPressed: () => _oauth('github'),
                  ),
                ),
              ],
            ),
          ] else ...[
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: c.infoSoft,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: c.info.withValues(alpha: 0.4)),
              ),
              child: Text(
                'Multi-factor authentication is enabled on this account. '
                'Enter your 6-digit TOTP code or a recovery code.',
                style: AppText.caption.copyWith(color: c.textSecondary),
              ),
            ),
            const SizedBox(height: 12),
            AppTextField(
              label: 'Verification code',
              hint: '123456',
              controller: _code,
              keyboardType: TextInputType.number,
              autofillHints: const [AutofillHints.oneTimeCode],
            ),
            const SizedBox(height: 12),
            PrimaryButton(
              label: 'Verify MFA',
              icon: Icons.key,
              isLoading: auth.isSubmitting,
              onPressed: _submitMfa,
            ),
            Center(
              child: LinkButton(
                label: 'Cancel',
                onPressed: controller.cancelMfa,
              ),
            ),
          ],
          if (!_adminMode) ...[
            const SizedBox(height: 14),
            Center(
              child: Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    'Need an account?',
                    style: AppText.caption.copyWith(color: c.textMuted),
                  ),
                  LinkButton(
                    label: 'Register',
                    onPressed: () => context.push('/auth/register'),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class RegisterScreen extends ConsumerStatefulWidget {
  const RegisterScreen({super.key});

  @override
  ConsumerState<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends ConsumerState<RegisterScreen> {
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _showPassword = false;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  String? _validatePassword(String pw) {
    if (pw.length < 8) return 'Password must be at least 8 characters.';
    if (pw.toLowerCase() == pw || !RegExp(r'\d').hasMatch(pw)) {
      return 'Password must include at least one uppercase letter and one digit.';
    }
    return null;
  }

  Future<void> _submit() async {
    final controller = ref.read(authControllerProvider.notifier);
    final pwError = _validatePassword(_password.text);
    if (pwError != null) {
      controller.setError(pwError);
      return;
    }
    final ok = await controller.register(
      email: _email.text.trim(),
      password: _password.text,
      fullName: _name.text.trim().isEmpty ? null : _name.text.trim(),
    );
    if (ok && mounted) context.go('/');
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final auth = ref.watch(authControllerProvider);
    return AuthShell(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AuthHeader(
            titleWidget: Text.rich(
              TextSpan(
                style: AppText.screenTitle.copyWith(
                  fontSize: 20,
                  color: c.textPrimary,
                ),
                children: [
                  const TextSpan(text: 'Create '),
                  brandTextSpan(
                    context,
                    style: AppText.screenTitle.copyWith(
                      fontSize: 20,
                      color: c.textPrimary,
                    ),
                  ),
                  const TextSpan(text: ' Account'),
                ],
              ),
            ),
            subtitle: 'Create your researcher account',
          ),
          const SizedBox(height: 18),
          if (auth.errorMessage != null)
            AuthErrorBox(message: auth.errorMessage!),
          AppTextField(
            label: 'Full name',
            hint: 'Muhammad Usman',
            controller: _name,
            maxLength: 120,
            autofillHints: const [AutofillHints.name],
          ),
          const SizedBox(height: 12),
          AppTextField(
            label: 'Email address',
            hint: 'you@example.com',
            controller: _email,
            keyboardType: TextInputType.emailAddress,
            autofillHints: const [AutofillHints.email],
          ),
          const SizedBox(height: 12),
          AppTextField(
            label: 'Password (8+ chars, uppercase & digit)',
            controller: _password,
            obscureText: !_showPassword,
            autofillHints: const [AutofillHints.newPassword],
            suffix: IconButton(
              tooltip: _showPassword ? 'Hide password' : 'Show password',
              onPressed: () => setState(() => _showPassword = !_showPassword),
              icon: Icon(
                _showPassword ? Icons.visibility_off : Icons.visibility,
                size: 18,
              ),
            ),
          ),
          const SizedBox(height: 16),
          PrimaryButton(
            label: 'Create account',
            icon: Icons.person_add_alt,
            isLoading: auth.isSubmitting,
            onPressed: _submit,
          ),
          const SizedBox(height: 14),
          Center(
            child: Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  'Already registered?',
                  style: AppText.caption.copyWith(color: c.textMuted),
                ),
                LinkButton(
                  label: 'Sign in',
                  onPressed: () => context.go('/auth/login'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class AccountRecoveryScreen extends ConsumerStatefulWidget {
  const AccountRecoveryScreen({this.initialToken, super.key});

  final String? initialToken;

  @override
  ConsumerState<AccountRecoveryScreen> createState() =>
      _AccountRecoveryScreenState();
}

class _AccountRecoveryScreenState extends ConsumerState<AccountRecoveryScreen> {
  final _email = TextEditingController();
  late final _token = TextEditingController(text: widget.initialToken);
  final _newPassword = TextEditingController();
  String _step = 'request';
  String? _message;
  String? _error;
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    if (widget.initialToken != null && widget.initialToken!.isNotEmpty) {
      _step = 'reset';
    }
  }

  @override
  void dispose() {
    _email.dispose();
    _token.dispose();
    _newPassword.dispose();
    super.dispose();
  }

  Future<void> _request() async {
    setState(() {
      _submitting = true;
      _error = null;
    });
    final message = await ref
        .read(authControllerProvider.notifier)
        .forgotPassword(_email.text.trim());
    if (!mounted) return;
    setState(() {
      _submitting = false;
      if (message == null) {
        _error = 'Recovery request failed.';
      } else {
        _message = message;
        _step = 'reset';
      }
    });
  }

  Future<void> _reset() async {
    setState(() {
      _submitting = true;
      _error = null;
    });
    final error = await ref
        .read(authControllerProvider.notifier)
        .resetPassword(
          token: _token.text.trim(),
          newPassword: _newPassword.text,
        );
    if (!mounted) return;
    setState(() {
      _submitting = false;
      if (error != null) {
        _error = error;
      } else {
        _message = 'Password updated and prior sessions revoked.';
        _step = 'done';
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return AuthShell(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(Icons.key, color: c.accentText, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Account Recovery',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.screenTitle.copyWith(
                    fontSize: 20,
                    color: c.textPrimary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Single-use expiring recovery token; successful recovery revokes '
            'prior sessions.',
            style: AppText.caption.copyWith(color: c.textMuted),
          ),
          const SizedBox(height: 16),
          if (_error != null) AuthErrorBox(message: _error!),
          if (_message != null)
            Container(
              margin: const EdgeInsets.only(bottom: 14),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: c.accentSoft,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: c.primary.withValues(alpha: 0.4)),
              ),
              child: Text(
                _message!,
                style: AppText.caption.copyWith(color: c.accentText),
              ),
            ),
          if (_step == 'request') ...[
            AppTextField(
              label: 'Account email',
              controller: _email,
              keyboardType: TextInputType.emailAddress,
            ),
            const SizedBox(height: 14),
            PrimaryButton(
              label: 'Request recovery token',
              isLoading: _submitting,
              onPressed: _request,
            ),
          ] else if (_step == 'reset') ...[
            AppTextField(label: 'Recovery token', controller: _token),
            const SizedBox(height: 12),
            AppTextField(
              label: 'New password',
              controller: _newPassword,
              obscureText: true,
            ),
            const SizedBox(height: 14),
            PrimaryButton(
              label: 'Reset password',
              isLoading: _submitting,
              onPressed: _reset,
            ),
          ],
          const SizedBox(height: 14),
          Center(
            child: LinkButton(
              label: 'Back to Sign in',
              onPressed: () => context.go('/auth/login'),
            ),
          ),
        ],
      ),
    );
  }
}
