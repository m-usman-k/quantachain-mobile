import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/backend/backend_gateway.dart';
import '../../../core/router/app_router.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text.dart';
import '../../../core/theme/theme_mode_provider.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/widgets.dart';
import '../../auth/presentation/auth_controller.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({this.initialTab, super.key});

  final String? initialTab;

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  static const _timezones = [
    'UTC',
    'Asia/Karachi',
    'America/New_York',
    'America/Chicago',
    'America/Los_Angeles',
    'Europe/London',
    'Europe/Berlin',
    'Asia/Dubai',
    'Asia/Singapore',
    'Asia/Tokyo',
  ];

  final _fullName = TextEditingController();
  final _newSymbol = TextEditingController();
  final _currentPassword = TextEditingController();
  final _newPassword = TextEditingController();
  final _mfaCode = TextEditingController();
  final _disableCode = TextEditingController();
  final _newKeyName = TextEditingController();
  final _kycLegalName = TextEditingController();
  final _kycDob = TextEditingController(text: '1998-01-15');
  final _kycNationality = TextEditingController();
  final _kycResidence = TextEditingController();
  final _kycAddress = TextEditingController();
  final _kycCity = TextEditingController();
  final _kycPostal = TextEditingController();
  final _kycIdNumber = TextEditingController();
  final _kycSourceOfFunds = TextEditingController(text: 'Salary & Savings');
  String _kycIdType = 'passport';
  bool _submittingKyc = false;

  String _tab = 'profile';
  String _timezone = 'UTC';
  List<String> _watchlist = ['BTC', 'ETH'];
  bool _emailAlerts = false;
  bool _pushEnabled = true;
  bool _whaleAlerts = true;
  bool _orderUpdates = true;
  bool _savingPrefs = false;
  bool _updatingPw = false;

  List<NotificationOut> _alerts = [];
  List<SessionPublic> _sessions = [];
  List<ApiKeyPublic> _apiKeys = [];
  List<AuditLogPublic> _audit = [];
  String? _mfaSecret;
  String? _createdKeySecret;
  KycStatusResponse? _kycStatus;
  String? _feedback;
  bool _feedbackError = false;
  bool _loading = true;
  bool _initialised = false;
  String _alertFilter = 'all';
  int _visibleAlerts = 6;

  BackendGateway get _gateway => ref.read(backendGatewayProvider);

  @override
  void initState() {
    super.initState();
    final tab = widget.initialTab;
    if (tab != null && tab.isNotEmpty) {
      _tab = tab;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) => _syncFromUser());
  }

  @override
  void dispose() {
    _fullName.dispose();
    _newSymbol.dispose();
    _currentPassword.dispose();
    _newPassword.dispose();
    _mfaCode.dispose();
    _disableCode.dispose();
    _newKeyName.dispose();
    _kycLegalName.dispose();
    _kycDob.dispose();
    _kycNationality.dispose();
    _kycResidence.dispose();
    _kycAddress.dispose();
    _kycCity.dispose();
    _kycPostal.dispose();
    _kycIdNumber.dispose();
    _kycSourceOfFunds.dispose();
    super.dispose();
  }

  void _syncFromUser() {
    final user = ref.read(authControllerProvider).user;
    if (user != null && !_initialised) {
      _initialised = true;
      _fullName.text = user.fullName ?? '';
      final prefs = user.preferences;
      _timezone = prefs.timezone;
      _watchlist = [...prefs.favoriteSymbols];
      _emailAlerts = prefs.notifications.emailAlerts;
      _pushEnabled = prefs.notifications.pushEnabled;
      _whaleAlerts = prefs.notifications.whaleAlerts;
      _orderUpdates = prefs.notifications.orderUpdates;
    }
    _load();
  }

  Future<void> _load() async {
    final user = ref.read(authControllerProvider).user;
    if (user == null) {
      setState(() => _loading = false);
      return;
    }
    setState(() => _loading = true);
    final gateway = _gateway;
    final notifications = await gateway.getNotifications(limit: 20);
    final sessions = await gateway.getSessions();
    final keys = await gateway.getApiKeys();
    final audit = await gateway.getAudit(limit: 15);
    final kyc = await gateway.getKycStatus();
    if (!mounted) return;
    setState(() {
      _alerts = notifications.valueOrNull?.items ?? [];
      _sessions = sessions.valueOrNull ?? [];
      _apiKeys = keys.valueOrNull ?? [];
      _audit = audit.valueOrNull?.items ?? [];
      _kycStatus = kyc.valueOrNull;
      _loading = false;
    });
  }

  void _showFeedback(String message, {bool error = false}) {
    setState(() {
      _feedback = message;
      _feedbackError = error;
    });
  }

  Future<void> _savePreferences() async {
    setState(() => _savingPrefs = true);
    final current =
        ref.read(authControllerProvider).user?.preferences ??
        const UserPreferences();
    final preferences = current.copyWith(
      timezone: _timezone,
      favoriteSymbols: _watchlist,
      notifications: current.notifications.copyWith(
        pushEnabled: _pushEnabled,
        whaleAlerts: _whaleAlerts,
        orderUpdates: _orderUpdates,
        emailAlerts: _emailAlerts,
      ),
    );
    await ref
        .read(authControllerProvider.notifier)
        .updatePreferences(
          preferences,
          fullName: _fullName.text.trim().isEmpty
              ? null
              : _fullName.text.trim(),
        );
    final error = ref.read(authControllerProvider).errorMessage;
    if (!mounted) return;
    setState(() => _savingPrefs = false);
    _showFeedback(
      error ?? 'Profile and preferences saved.',
      error: error != null,
    );
  }

  void _addWatchSymbol() {
    final clean = _newSymbol.text.trim().toUpperCase().replaceAll(
      RegExp(r'[^A-Z0-9]'),
      '',
    );
    if (clean.isEmpty || _watchlist.contains(clean)) return;
    setState(() {
      _watchlist = [..._watchlist, clean];
      _newSymbol.clear();
    });
  }

  String? _validatePassword(String pw) {
    if (pw.length < 8) return 'Password must be at least 8 characters.';
    if (pw.toLowerCase() == pw || !RegExp(r'\d').hasMatch(pw)) {
      return 'Password must include an uppercase letter and a digit.';
    }
    return null;
  }

  Future<void> _changePassword() async {
    final error = _validatePassword(_newPassword.text);
    if (error != null) {
      _showFeedback(error, error: true);
      return;
    }
    setState(() => _updatingPw = true);
    final result = await _gateway.changePassword(
      currentPassword: _currentPassword.text.isEmpty
          ? null
          : _currentPassword.text,
      newPassword: _newPassword.text,
    );
    if (!mounted) return;
    setState(() => _updatingPw = false);
    switch (result) {
      case Success():
        _currentPassword.clear();
        _newPassword.clear();
        _showFeedback('Password updated. Other sessions have been revoked.');
        await _load();
      case Err(:final error):
        _showFeedback(error.message, error: true);
    }
  }

  Future<void> _setupMfa() async {
    final result = await _gateway.setupMfa();
    if (!mounted) return;
    switch (result) {
      case Success(:final value):
        setState(() => _mfaSecret = value.secret);
      case Err(:final error):
        _showFeedback(error.message, error: true);
    }
  }

  Future<void> _enableMfa() async {
    final result = await _gateway.enableMfa(_mfaCode.text.trim());
    if (!mounted) return;
    switch (result) {
      case Success(:final value):
        setState(() {
          _mfaSecret = null;
          _mfaCode.clear();
        });
        _showFeedback(
          'MFA enabled. Save recovery codes: '
          '${value.recoveryCodes.join(', ')}',
        );
        await ref.read(authControllerProvider.notifier).refreshUser();
      case Err(:final error):
        _showFeedback(error.message, error: true);
    }
  }

  Future<void> _disableMfa() async {
    final result = await _gateway.disableMfa(code: _disableCode.text.trim());
    if (!mounted) return;
    switch (result) {
      case Success():
        _disableCode.clear();
        _showFeedback('MFA disabled.');
        await ref.read(authControllerProvider.notifier).refreshUser();
      case Err(:final error):
        _showFeedback(error.message, error: true);
    }
  }

  Future<void> _regenerateRecoveryCodes() async {
    final result = await _gateway.regenerateRecoveryCodes(
      _disableCode.text.trim(),
    );
    if (!mounted) return;
    switch (result) {
      case Success(:final value):
        _showFeedback('New recovery codes: ${value.recoveryCodes.join(', ')}');
      case Err():
        _showFeedback(
          'Enter the current TOTP code to regenerate recovery codes.',
          error: true,
        );
    }
  }

  Future<void> _createKey() async {
    if (_newKeyName.text.trim().isEmpty) return;
    final result = await _gateway.createApiKey(_newKeyName.text.trim());
    if (!mounted) return;
    switch (result) {
      case Success(:final value):
        setState(() {
          _createdKeySecret = value.key;
          _newKeyName.clear();
        });
        _showFeedback(
          'API key created. Copy the secret now; it is shown once.',
        );
        await _load();
      case Err(:final error):
        _showFeedback(error.message, error: true);
    }
  }

  Future<void> _deleteAccount() async {
    final confirmed = await showConfirmSheet(
      context,
      title: 'Request Account Deletion?',
      description:
          'Eligible user-linked records will be removed under the retention '
          'policy while preserving audit obligations.',
      confirmLabel: 'Confirm Deletion',
      danger: true,
    );
    if (confirmed != true) return;
    final result = await _gateway.deleteAccount();
    if (!mounted) return;
    switch (result) {
      case Success():
        await ref
            .read(authControllerProvider.notifier)
            .logout(allDevices: true);
        if (mounted) context.go(AppRoutes.signIn);
      case Err(:final error):
        _showFeedback(error.message, error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final auth = ref.watch(authControllerProvider);
    final user = auth.user;

    return AppScaffold(
      title: 'Account & Settings',
      subtitle: 'Profile, security, access and activity',
      titleLeading: IconButton(
        tooltip: 'Back',
        onPressed: () => Navigator.of(context).maybePop(),
        icon: Icon(Icons.arrow_back, color: c.textPrimary),
      ),
      padding: const EdgeInsets.fromLTRB(18, 0, 18, 24),
      body: auth.isLoading
          ? const DataStateView(
              state: DataStateKind.loading,
              title: 'Loading account...',
            )
          : user == null
          ? AppCard(
              title: 'Sign In Required',
              subtitle: 'Account, security, and API key settings',
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Sign in to manage your profile, two-factor '
                    'authentication, active sessions, and API keys.',
                    style: AppText.caption.copyWith(
                      color: c.textSecondary,
                      height: 1.5,
                    ),
                  ),
                  const SizedBox(height: 14),
                  PrimaryButton(
                    label: 'Log In',
                    onPressed: () => context.go(AppRoutes.signIn),
                  ),
                  const SizedBox(height: 8),
                  SecondaryButton(
                    label: 'Create Account',
                    onPressed: () => context.go(AppRoutes.register),
                  ),
                ],
              ),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_feedback != null) ...[
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 9,
                    ),
                    decoration: BoxDecoration(
                      color: _feedbackError ? c.dangerSoft : c.accentSoft,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: _feedbackError ? c.negative : c.primary,
                      ),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            _feedback!,
                            style: AppText.captionSmall.copyWith(
                              color: _feedbackError ? c.negative : c.accentText,
                            ),
                          ),
                        ),
                        IconButton(
                          tooltip: 'Dismiss',
                          onPressed: () => setState(() => _feedback = null),
                          icon: Icon(Icons.close, size: 14, color: c.textMuted),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                ],
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 44,
                            height: 44,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              gradient:
                                  Theme.of(context).brightness ==
                                      Brightness.dark
                                  ? AppGradients.action
                                  : null,
                              color: c.primary,
                              shape: BoxShape.circle,
                            ),
                            child: Text(
                              _initials(user),
                              style: AppText.mono.copyWith(
                                color: c.onPrimary,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  user.displayName,
                                  style: AppText.cardTitle.copyWith(
                                    color: c.textPrimary,
                                  ),
                                ),
                                Text(
                                  user.email,
                                  style: AppText.mono.copyWith(
                                    color: c.textMuted,
                                    fontSize: 10,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        children: [
                          AppBadge(
                            user.role == 'admin'
                                ? 'Administrator'
                                : 'Researcher',
                            tone: AppBadgeTone.info,
                          ),
                          AppBadge(
                            user.mfaEnabled ? 'MFA Enabled' : 'MFA Off',
                            tone: user.mfaEnabled
                                ? AppBadgeTone.success
                                : AppBadgeTone.neutral,
                          ),
                          AppBadge(
                            user.isVerified ? 'Verified' : 'Unverified',
                            tone: user.isVerified
                                ? AppBadgeTone.success
                                : AppBadgeTone.warning,
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Member since ${formatUtcDate(user.createdAt)}',
                        style: AppText.mono.copyWith(
                          color: c.textMuted,
                          fontSize: 9,
                        ),
                      ),
                      const SizedBox(height: 10),
                      SecondaryButton(
                        label: 'Sign Out All Devices',
                        icon: Icons.logout,
                        onPressed: () async {
                          await ref
                              .read(authControllerProvider.notifier)
                              .logout(allDevices: true);
                          if (context.mounted) context.go(AppRoutes.signIn);
                        },
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (final (id, label) in [
                        ('profile', 'Profile & Preferences'),
                        ('security', 'Security & MFA'),
                        ('access', 'API Keys & Sessions'),
                        ('activity', 'Alerts & Audit'),
                      ])
                        Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: MiniPill(
                            label: label,
                            selected: _tab == id,
                            onTap: () => setState(() => _tab = id),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                if (_tab == 'profile') _profileTab(c),
                if (_tab == 'security') _securityTab(c, user),
                if (_tab == 'access') _accessTab(c),
                if (_tab == 'activity') _activityTab(c),
              ],
            ),
    );
  }

  static String _initials(UserPublic user) {
    final source = (user.fullName ?? user.email).split(RegExp(r'[\s@._-]+'));
    final parts = source.where((p) => p.isNotEmpty).take(2);
    final text = parts.map((p) => p[0].toUpperCase()).join();
    return text.isEmpty ? 'QC' : text;
  }

  Widget _profileTab(AppColors c) {
    final themeMode = ref.watch(themeModeProvider);
    return AppCard(
      title: 'Profile & Workspace Preferences',
      subtitle: 'Identity, theme, timezone, watchlist, and alerts',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppTextField(label: 'Full Name', controller: _fullName),
          const SizedBox(height: 10),
          Text(
            'Display Timezone',
            style: AppText.caption.copyWith(color: c.textSecondary),
          ),
          const SizedBox(height: 4),
          DropdownButtonFormField<String>(
            isExpanded: true,
            initialValue: _timezones.contains(_timezone) ? _timezone : 'UTC',
            items: [
              for (final tz in _timezones)
                DropdownMenuItem(value: tz, child: Text(tz)),
            ],
            onChanged: (value) => setState(() => _timezone = value ?? 'UTC'),
          ),
          const SizedBox(height: 12),
          Text(
            'Theme',
            style: AppText.caption.copyWith(color: c.textSecondary),
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              for (final (mode, label) in [
                (ThemeMode.system, 'System'),
                (ThemeMode.dark, 'Dark'),
                (ThemeMode.light, 'Light'),
              ])
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: MiniPill(
                    label: label,
                    selected: themeMode == mode,
                    onTap: () =>
                        ref.read(themeModeProvider.notifier).setThemeMode(mode),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            'Watchlist Symbols',
            style: AppText.caption.copyWith(color: c.textSecondary),
          ),
          const SizedBox(height: 4),
          Wrap(
            spacing: 5,
            runSpacing: 5,
            children: [
              for (final symbol in _watchlist)
                InputChip(
                  label: Text(symbol),
                  onDeleted: () => setState(
                    () => _watchlist = _watchlist
                        .where((s) => s != symbol)
                        .toList(),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: AppTextField(
                  hint: 'Add symbol (e.g. SOL)',
                  controller: _newSymbol,
                  onSubmitted: (_) => _addWatchSymbol(),
                ),
              ),
              const SizedBox(width: 6),
              SecondaryButton(
                label: 'Add',
                compact: true,
                onPressed: _addWatchSymbol,
              ),
            ],
          ),
          const SizedBox(height: 12),
          ToggleRow(
            label: 'Email Alerts',
            description:
                'Receive high-priority whale, risk and security alerts by email.',
            value: _emailAlerts,
            onChanged: (v) => setState(() => _emailAlerts = v),
          ),
          const SizedBox(height: 6),
          ToggleRow(
            label: 'In-App & Push Notifications',
            description: 'Keep real-time alerts enabled across sessions.',
            value: _pushEnabled,
            onChanged: (v) => setState(() => _pushEnabled = v),
          ),
          const SizedBox(height: 6),
          ToggleRow(
            label: 'Whale Flow Alerts',
            description: 'Large on-chain exchange inflows and outflows.',
            value: _whaleAlerts,
            onChanged: (v) => setState(() => _whaleAlerts = v),
          ),
          const SizedBox(height: 6),
          ToggleRow(
            label: 'Paper Order Updates',
            description: 'Execution notifications when simulated orders fill.',
            value: _orderUpdates,
            onChanged: (v) => setState(() => _orderUpdates = v),
          ),
          const SizedBox(height: 12),
          PrimaryButton(
            label: 'Save Changes',
            isLoading: _savingPrefs,
            onPressed: _savePreferences,
          ),
        ],
      ),
    );
  }

  Widget _securityTab(AppColors c, UserPublic user) {
    final kyc = _kycStatus;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppCard(
          title: 'Identity Verification (KYC)',
          subtitle: 'Required for regulated account actions',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(
                    'Verification status',
                    style: AppText.caption.copyWith(color: c.textSecondary),
                  ),
                  const Spacer(),
                  AppBadge(
                    kyc?.kycStatus ?? 'not_submitted',
                    tone: switch (kyc?.kycStatus) {
                      'approved' => AppBadgeTone.success,
                      'pending' => AppBadgeTone.warning,
                      'rejected' => AppBadgeTone.danger,
                      _ => AppBadgeTone.neutral,
                    },
                  ),
                ],
              ),
              if (kyc?.kycVerifiedAt != null)
                Text(
                  'Verified ${formatUtcDate(kyc!.kycVerifiedAt)}',
                  style: AppText.mono.copyWith(color: c.textMuted, fontSize: 9),
                ),
              if (kyc?.latestSubmission != null) ...[
                const SizedBox(height: 4),
                Text(
                  'Latest submission: '
                  '${formatUtcDate(kyc!.latestSubmission!.submittedAt)}',
                  style: AppText.captionSmall.copyWith(color: c.textMuted),
                ),
                if (kyc.latestSubmission!.rejectionReason != null)
                  Text(
                    'Reason: ${kyc.latestSubmission!.rejectionReason}',
                    style: AppText.captionSmall.copyWith(color: c.negative),
                  ),
              ],
              const SizedBox(height: 8),
              if (kyc?.kycStatus != 'approved' && kyc?.kycStatus != 'pending') ...[
                AppTextField(
                  label: 'Legal Full Name',
                  controller: _kycLegalName,
                ),
                const SizedBox(height: 6),
                AppTextField(
                  label: 'Date of Birth (YYYY-MM-DD)',
                  controller: _kycDob,
                ),
                const SizedBox(height: 6),
                AppTextField(
                  label: 'Nationality',
                  controller: _kycNationality,
                ),
                const SizedBox(height: 6),
                AppTextField(
                  label: 'Country of Residence',
                  controller: _kycResidence,
                ),
                const SizedBox(height: 6),
                AppTextField(
                  label: 'Address Line',
                  controller: _kycAddress,
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Expanded(
                      child: AppTextField(label: 'City', controller: _kycCity),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: AppTextField(
                        label: 'Postal Code',
                        controller: _kycPostal,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  children: [
                    for (final (val, label) in const [
                      ('passport', 'Passport'),
                      ('national_id', 'National ID'),
                      ('drivers_license', 'Driver License'),
                    ])
                      MiniPill(
                        label: label,
                        selected: _kycIdType == val,
                        onTap: () => setState(() => _kycIdType = val),
                      ),
                  ],
                ),
                const SizedBox(height: 6),
                AppTextField(
                  label: 'ID Number',
                  controller: _kycIdNumber,
                ),
                const SizedBox(height: 6),
                AppTextField(
                  label: 'Source of Funds',
                  controller: _kycSourceOfFunds,
                ),
                const SizedBox(height: 10),
                PrimaryButton(
                  label: _submittingKyc ? 'Submitting KYC…' : 'Submit KYC Verification',
                  onPressed: _submittingKyc
                      ? null
                      : () async {
                          if (_kycLegalName.text.trim().length < 2 ||
                              _kycIdNumber.text.trim().length < 4) {
                            _showFeedback(
                              'Please complete all required KYC fields.',
                              error: true,
                            );
                            return;
                          }
                          setState(() => _submittingKyc = true);
                          final res = await _gateway.submitKyc(
                            KycSubmitInput(
                              legalFullName: _kycLegalName.text.trim(),
                              dateOfBirth: _kycDob.text.trim(),
                              nationality: _kycNationality.text.trim().isEmpty
                                  ? 'PK'
                                  : _kycNationality.text.trim(),
                              countryOfResidence:
                                  _kycResidence.text.trim().isEmpty
                                  ? 'PK'
                                  : _kycResidence.text.trim(),
                              addressLine: _kycAddress.text.trim().length < 4
                                  ? 'Verified Street Address'
                                  : _kycAddress.text.trim(),
                              city: _kycCity.text.trim().isEmpty
                                  ? 'Islamabad'
                                  : _kycCity.text.trim(),
                              postalCode: _kycPostal.text.trim().isEmpty
                                  ? '44000'
                                  : _kycPostal.text.trim(),
                              idType: _kycIdType,
                              idNumber: _kycIdNumber.text.trim(),
                              idFrontData:
                                  'data:text/plain;base64,bW9iaWxlX2t5Y19pZF9mcm9udF9kb2N1bWVudA==',
                              selfieData:
                                  'data:text/plain;base64,bW9iaWxlX2t5Y19zZWxmaWVfdmVyaWZpY2F0aW9u',
                              sourceOfFunds:
                                  _kycSourceOfFunds.text.trim().isEmpty
                                  ? 'Salary & Savings'
                                  : _kycSourceOfFunds.text.trim(),
                            ),
                          );
                          if (!mounted) return;
                          setState(() => _submittingKyc = false);
                          if (res.isSuccess) {
                            _showFeedback('KYC verification submitted for review.');
                            await ref
                                .read(authControllerProvider.notifier)
                                .restoreSession();
                            await _load();
                          } else {
                            _showFeedback(
                              res.errorOrNull?.message ?? 'KYC submission failed.',
                              error: true,
                            );
                          }
                        },
                ),
              ] else
                Text(
                  kyc?.kycStatus == 'approved'
                      ? 'Your identity is verified for live trading and withdrawals.'
                      : 'Your KYC submission is pending administrator review.',
                  style: AppText.captionSmall.copyWith(color: c.textMuted),
                ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        AppCard(
          title: 'Two-Factor Authentication (TOTP)',
          subtitle: 'Authenticator app verification',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Text(
                    'Authenticator MFA Status',
                    style: AppText.caption.copyWith(color: c.textSecondary),
                  ),
                  const Spacer(),
                  AppBadge(
                    user.mfaEnabled ? 'Enabled' : 'Disabled',
                    tone: user.mfaEnabled
                        ? AppBadgeTone.success
                        : AppBadgeTone.warning,
                  ),
                ],
              ),
              const SizedBox(height: 8),
              if (!user.mfaEnabled && _mfaSecret == null)
                PrimaryButton(
                  label: 'Setup Authenticator MFA',
                  onPressed: _setupMfa,
                ),
              if (_mfaSecret != null) ...[
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: c.rail,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: c.border),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Text(
                            'Secret: ',
                            style: AppText.caption.copyWith(color: c.textMuted),
                          ),
                          Expanded(
                            child: SelectableText(
                              _mfaSecret!,
                              style: AppText.mono.copyWith(
                                color: c.accentText,
                                fontSize: 11,
                              ),
                            ),
                          ),
                          IconButton(
                            tooltip: 'Copy secret key',
                            icon: Icon(
                              Icons.copy_outlined,
                              size: 16,
                              color: c.textSecondary,
                            ),
                            onPressed: () {
                              Clipboard.setData(
                                ClipboardData(text: _mfaSecret!),
                              );
                              _showFeedback('Authenticator secret copied.');
                            },
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Add this key in Google Authenticator, Authy, or Microsoft Authenticator (Enter a setup key), then enter the 6-digit code it generates.',
                        style: AppText.captionSmall.copyWith(color: c.textMuted),
                      ),
                      const SizedBox(height: 8),
                      AppTextField(
                        label: '6-digit code',
                        controller: _mfaCode,
                        keyboardType: TextInputType.number,
                      ),
                      const SizedBox(height: 8),
                      PrimaryButton(label: 'Enable MFA', onPressed: _enableMfa),
                    ],
                  ),
                ),
              ],
              if (user.mfaEnabled) ...[
                const SizedBox(height: 8),
                AppTextField(
                  label: 'Current 6-digit code',
                  controller: _disableCode,
                  keyboardType: TextInputType.number,
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: SecondaryButton(
                        label: 'Regenerate Codes',
                        compact: true,
                        onPressed: _regenerateRecoveryCodes,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: SecondaryButton(
                        label: 'Disable MFA',
                        compact: true,
                        danger: true,
                        onPressed: _disableMfa,
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 10),
        AppCard(
          title: 'Change Password',
          subtitle: 'Updating your password revokes other sessions',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AppTextField(
                label: 'Current Password',
                controller: _currentPassword,
                obscureText: true,
              ),
              const SizedBox(height: 8),
              AppTextField(
                label: 'New Password',
                hint: '8+ chars, uppercase and digit',
                controller: _newPassword,
                obscureText: true,
              ),
              const SizedBox(height: 10),
              SecondaryButton(
                label: 'Update Password',
                isLoading: _updatingPw,
                onPressed: _changePassword,
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        AppCard(
          title: 'Danger Zone',
          subtitle: 'Permanent account removal',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Requesting deletion removes eligible user-linked records '
                'while preserving required security audit logs.',
                style: AppText.caption.copyWith(color: c.textMuted),
              ),
              const SizedBox(height: 8),
              SecondaryButton(
                label: 'Request Account Deletion',
                danger: true,
                onPressed: _deleteAccount,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _accessTab(AppColors c) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppCard(
          title: 'API Keys',
          subtitle: 'Programmatic read access (X-API-Key)',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: AppTextField(
                      hint: 'Key label (e.g. research-script)',
                      controller: _newKeyName,
                    ),
                  ),
                  const SizedBox(width: 6),
                  SecondaryButton(
                    label: 'Create',
                    compact: true,
                    onPressed: _createKey,
                  ),
                ],
              ),
              if (_createdKeySecret != null) ...[
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.all(9),
                  decoration: BoxDecoration(
                    color: c.warningSoft,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: c.warning.withValues(alpha: 0.4)),
                  ),
                  child: SelectableText(
                    'Copy now (shown once): $_createdKeySecret',
                    style: AppText.mono.copyWith(
                      color: c.warning,
                      fontSize: 10,
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 8),
              if (_loading)
                const DataStateView(
                  state: DataStateKind.loading,
                  title: 'Loading API keys...',
                )
              else if (_apiKeys.isEmpty)
                const DataStateView(
                  state: DataStateKind.empty,
                  title: 'No API keys created',
                )
              else
                for (final key in _apiKeys) ...[
                  InfoRow(
                    title: key.name,
                    subtitle: '${key.prefix}…',
                    trailing: SecondaryButton(
                      label: 'Revoke',
                      compact: true,
                      danger: true,
                      onPressed: () async {
                        await _gateway.revokeApiKey(key.id);
                        await _load();
                      },
                    ),
                  ),
                  const RowDivider(),
                ],
            ],
          ),
        ),
        const SizedBox(height: 10),
        AppCard(
          title: 'Active Sessions',
          subtitle: 'Revocable JWT refresh sessions',
          child: _loading
              ? const DataStateView(
                  state: DataStateKind.loading,
                  title: 'Loading sessions...',
                )
              : _sessions.isEmpty
              ? const DataStateView(
                  state: DataStateKind.empty,
                  title: 'No active sessions',
                )
              : Column(
                  children: [
                    for (final session in _sessions) ...[
                      InfoRow(
                        title: _formatUserAgent(session.userAgent),
                        subtitle:
                            'IP: ${session.ip ?? '-'} · Expires '
                            '${formatUtcDate(session.expiresAt)}',
                        trailing: SecondaryButton(
                          label: 'Revoke',
                          compact: true,
                          danger: true,
                          onPressed: () async {
                            await _gateway.revokeSession(session.id);
                            await _load();
                          },
                        ),
                      ),
                      const RowDivider(),
                    ],
                  ],
                ),
        ),
      ],
    );
  }

  static String _formatUserAgent(String? ua) {
    if (ua == null || ua.isEmpty) return 'Client session';
    final browser = ua.contains('Edg/')
        ? 'Edge'
        : ua.contains('Chrome/')
        ? 'Chrome'
        : ua.contains('Firefox/')
        ? 'Firefox'
        : ua.contains('Safari/')
        ? 'Safari'
        : ua.contains('curl')
        ? 'cURL'
        : 'Client';
    final os = ua.contains('Windows')
        ? 'Windows'
        : ua.contains('Mac OS')
        ? 'macOS'
        : ua.contains('Android')
        ? 'Android'
        : ua.contains('iPhone') || ua.contains('iPad')
        ? 'iOS'
        : ua.contains('Linux')
        ? 'Linux'
        : 'Unknown OS';
    return '$browser on $os';
  }

  Widget _activityTab(AppColors c) {
    final unread = _alerts.where((a) => !a.isRead).length;
    final filtered = _alertFilter == 'unread'
        ? _alerts.where((a) => !a.isRead).toList()
        : _alerts;
    final displayed = filtered.take(_visibleAlerts).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppCard(
          title: 'In-App Alerts & Notifications',
          subtitle: 'Retained even if external push delivery fails',
          action: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              MiniPill(
                label: 'All (${_alerts.length})',
                selected: _alertFilter == 'all',
                onTap: () => setState(() {
                  _alertFilter = 'all';
                  _visibleAlerts = 6;
                }),
              ),
              const SizedBox(width: 4),
              MiniPill(
                label: 'Unread ($unread)',
                selected: _alertFilter == 'unread',
                onTap: () => setState(() {
                  _alertFilter = 'unread';
                  _visibleAlerts = 6;
                }),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (unread > 0)
                Align(
                  alignment: Alignment.centerRight,
                  child: SecondaryButton(
                    label: 'Mark all read',
                    compact: true,
                    onPressed: () async {
                      await _gateway.markAllNotificationsRead();
                      await _load();
                    },
                  ),
                ),
              const SizedBox(height: 4),
              if (_loading)
                const DataStateView(
                  state: DataStateKind.loading,
                  title: 'Loading notifications...',
                )
              else if (filtered.isEmpty)
                DataStateView(
                  state: DataStateKind.empty,
                  title: _alertFilter == 'unread'
                      ? 'No unread notifications'
                      : 'No notifications',
                )
              else ...[
                for (final notification in displayed) ...[
                  InfoRow(
                    title: notification.title,
                    subtitle:
                        '${notification.body} · '
                        '${formatUtcDate(notification.createdAt)}',
                    trailing: notification.isRead
                        ? const AppBadge('Read')
                        : LinkButton(
                            label: 'Mark read',
                            onPressed: () async {
                              await _gateway.markNotificationRead(
                                notification.id,
                              );
                              await _load();
                            },
                          ),
                  ),
                  const RowDivider(),
                ],
                Row(
                  children: [
                    Text(
                      'Showing ${displayed.length} of ${filtered.length}',
                      style: AppText.captionSmall.copyWith(color: c.textMuted),
                    ),
                    const Spacer(),
                    if (_visibleAlerts < filtered.length)
                      SecondaryButton(
                        label: 'Show more',
                        compact: true,
                        onPressed: () => setState(() => _visibleAlerts += 6),
                      )
                    else
                      SecondaryButton(
                        label: 'Show less',
                        compact: true,
                        onPressed: () => setState(() => _visibleAlerts = 6),
                      ),
                  ],
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 10),
        AppCard(
          title: 'Personal Security Audit Trail',
          subtitle: 'Record of your security-relevant actions',
          child: _loading
              ? const DataStateView(
                  state: DataStateKind.loading,
                  title: 'Loading audit trail...',
                )
              : _audit.isEmpty
              ? const DataStateView(
                  state: DataStateKind.empty,
                  title: 'No personal audit events recorded',
                )
              : Column(
                  children: [
                    const TableHeader(
                      cells: ['Time', 'Action', 'Resource', 'Outcome'],
                      flex: [3, 3, 2, 2],
                    ),
                    for (final entry in _audit) ...[
                      TableRowView(
                        cells: [
                          formatUtcDateTimeShort(entry.createdAt),
                          entry.action,
                          entry.resource,
                          entry.outcome,
                        ],
                        colors: [
                          null,
                          null,
                          null,
                          entry.outcome == 'success'
                              ? c.accentText
                              : c.negative,
                        ],
                      ),
                      const RowDivider(),
                    ],
                  ],
                ),
        ),
      ],
    );
  }
}
