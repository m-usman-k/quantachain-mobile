import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/backend/backend_gateway.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/widgets.dart';
import '../../auth/presentation/auth_controller.dart';
import 'admin_shell.dart';

class AdminUsersScreen extends ConsumerStatefulWidget {
  const AdminUsersScreen({super.key});

  @override
  ConsumerState<AdminUsersScreen> createState() => _AdminUsersScreenState();
}

class _AdminUsersScreenState extends ConsumerState<AdminUsersScreen> {
  List<AdminUserOut> _users = [];
  List<KycSubmissionAdminOut> _kyc = [];
  bool _loading = true;

  BackendGateway get _gateway => ref.read(backendGatewayProvider);

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final result = await _gateway.getAdminUsers(limit: 50);
    final kyc = await _gateway.getKycSubmissions(limit: 20);
    if (!mounted) return;
    setState(() {
      _users = result.valueOrNull?.items ?? [];
      _kyc = kyc.valueOrNull?.items ?? [];
      _loading = false;
    });
  }

  Future<void> _reviewKyc(KycSubmissionAdminOut submission) async {
    final c = context.colors;
    final action = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(18, 8, 18, 18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'KYC Review',
                      style: AppText.cardTitle.copyWith(color: c.textPrimary),
                    ),
                  ),
                  AppBadge(submission.status),
                ],
              ),
              const SizedBox(height: 8),
              KeyValueRow(label: 'User', value: submission.userEmail),
              KeyValueRow(label: 'Legal name', value: submission.legalFullName),
              KeyValueRow(
                label: 'Date of birth',
                value: submission.dateOfBirth,
              ),
              KeyValueRow(label: 'Nationality', value: submission.nationality),
              KeyValueRow(
                label: 'Residence',
                value:
                    '${submission.countryOfResidence} · ${submission.city}, '
                    '${submission.postalCode}',
              ),
              KeyValueRow(label: 'Address', value: submission.addressLine),
              KeyValueRow(
                label: 'ID',
                value: '${submission.idType} · ${submission.idNumber}',
              ),
              KeyValueRow(
                label: 'Source of funds',
                value: submission.sourceOfFunds,
              ),
              KeyValueRow(
                label: 'Documents',
                value:
                    'front ${submission.idFrontData == null ? 'no' : 'yes'} · '
                    'back ${submission.idBackData == null ? 'no' : 'yes'} · '
                    'selfie ${submission.selfieData == null ? 'no' : 'yes'}',
              ),
              KeyValueRow(
                label: 'Submitted',
                value: formatUtcDate(submission.submittedAt),
              ),
              if (submission.reviewNotes != null)
                KeyValueRow(
                  label: 'Review notes',
                  value: submission.reviewNotes!,
                ),
              if (submission.rejectionReason != null)
                KeyValueRow(
                  label: 'Rejection',
                  value: submission.rejectionReason!,
                  valueColor: c.negative,
                ),
              const SizedBox(height: 14),
              if (submission.status == 'pending') ...[
                PrimaryButton(
                  label: 'Approve',
                  onPressed: () => Navigator.of(ctx).pop('approve'),
                ),
                const SizedBox(height: 8),
                SecondaryButton(
                  label: 'Reject',
                  danger: true,
                  onPressed: () => Navigator.of(ctx).pop('reject'),
                ),
              ] else
                SecondaryButton(
                  label: 'Close',
                  onPressed: () => Navigator.of(ctx).pop(),
                ),
            ],
          ),
        ),
      ),
    );
    if (action == null || !mounted) return;

    String? rejectionReason;
    if (action == 'reject') {
      final reason = TextEditingController();
      final confirmed = await showConfirmSheet(
        context,
        title: 'Reject ${submission.userEmail}?',
        description: 'The user will see the rejection reason.',
        confirmLabel: 'Reject Submission',
        danger: true,
        child: AppTextField(label: 'Rejection reason', controller: reason),
      );
      if (confirmed != true) {
        reason.dispose();
        return;
      }
      rejectionReason = reason.text.trim();
      reason.dispose();
    }

    final result = await _gateway.reviewKyc(
      submission.id,
      decision: action == 'approve' ? 'approved' : 'rejected',
      rejectionReason: rejectionReason,
      reviewNotes: action == 'approve'
          ? 'Approved in mobile admin console'
          : null,
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          result.isSuccess
              ? 'KYC $action completed for ${submission.userEmail}.'
              : (result.errorOrNull?.message ?? 'KYC review failed.'),
        ),
      ),
    );
    await _load();
  }

  Future<void> _confirmRole(AdminUserOut user) async {
    final makeAdmin = !user.isAdmin;
    final confirmed = await showConfirmSheet(
      context,
      title: 'Change role for ${user.email}?',
      description: 'Access changes are audited and revoke affected sessions.',
      confirmLabel: makeAdmin ? 'Make Admin' : 'Make User',
    );
    if (confirmed != true) return;
    await _gateway.updateUser(user.id, role: makeAdmin ? 'admin' : 'user');
    await _load();
  }

  Future<void> _confirmActive(AdminUserOut user) async {
    final suspend = user.isActive;
    final confirmed = await showConfirmSheet(
      context,
      title: '${suspend ? 'Suspend' : 'Activate'} ${user.email}?',
      description: 'Access changes are audited and revoke affected sessions.',
      confirmLabel: 'Confirm Change',
      danger: suspend,
    );
    if (confirmed != true) return;
    await _gateway.updateUser(user.id, isActive: !suspend);
    await _load();
  }

  Future<void> _revokeSessions(AdminUserOut user) async {
    final count = await _gateway.revokeUserSessions(user.id);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Revoked ${count.valueOrNull ?? 0} session(s) for ${user.email}.',
        ),
      ),
    );
  }

  Future<void> _resetMfa(AdminUserOut user) async {
    await _gateway.resetUserMfa(user.id);
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final currentUserId = ref.watch(authControllerProvider).user?.id;
    return AdminShell(
      title: 'User Administration',
      subtitle: 'Role updates, suspension, MFA reset, and session revocation',
      current: 'users',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppCard(
            title: 'Registered Accounts',
            child: _loading
                ? const DataStateView(
                    state: DataStateKind.loading,
                    title: 'Loading users…',
                  )
                : _users.isEmpty
                ? const DataStateView(
                    state: DataStateKind.empty,
                    title: 'No users found',
                  )
                : Column(
                    children: [
                      for (final user in _users) ...[
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 7),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      user.email,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: AppText.body.copyWith(
                                        color: c.textPrimary,
                                        fontWeight: FontWeight.w600,
                                        fontSize: 12.5,
                                      ),
                                    ),
                                  ),
                                  if (currentUserId == user.id) ...[
                                    const AppBadge(
                                      'You',
                                      tone: AppBadgeTone.info,
                                    ),
                                    const SizedBox(width: 4),
                                  ],
                                  AppBadge(
                                    user.role,
                                    tone: user.isAdmin
                                        ? AppBadgeTone.info
                                        : AppBadgeTone.neutral,
                                  ),
                                ],
                              ),
                              const SizedBox(height: 2),
                              Wrap(
                                spacing: 6,
                                runSpacing: 3,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  AppBadge(
                                    user.isActive ? 'Active' : 'Suspended',
                                    tone: user.isActive
                                        ? AppBadgeTone.success
                                        : AppBadgeTone.danger,
                                  ),
                                  Text(
                                    'Last login: '
                                    '${formatUtcDateTimeShort(user.lastLoginAt)}',
                                    style: AppText.mono.copyWith(
                                      color: c.textMuted,
                                      fontSize: 9,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 5),
                              Wrap(
                                spacing: 6,
                                runSpacing: 4,
                                children: [
                                  SecondaryButton(
                                    label: user.isAdmin
                                        ? 'Make User'
                                        : 'Make Admin',
                                    compact: true,
                                    onPressed: currentUserId == user.id
                                        ? null
                                        : () => _confirmRole(user),
                                  ),
                                  SecondaryButton(
                                    label: user.isActive
                                        ? 'Suspend'
                                        : 'Activate',
                                    compact: true,
                                    onPressed: currentUserId == user.id
                                        ? null
                                        : () => _confirmActive(user),
                                  ),
                                  SecondaryButton(
                                    label: 'Revoke Sessions',
                                    compact: true,
                                    onPressed: () => _revokeSessions(user),
                                  ),
                                  if (user.mfaEnabled)
                                    SecondaryButton(
                                      label: 'Reset MFA',
                                      compact: true,
                                      danger: true,
                                      onPressed: () => _resetMfa(user),
                                    ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const RowDivider(),
                      ],
                    ],
                  ),
          ),
          const SizedBox(height: 10),
          AppCard(
            title: 'KYC Submissions',
            subtitle: 'Identity verification review queue',
            child: _kyc.isEmpty
                ? const DataStateView(
                    state: DataStateKind.empty,
                    title: 'No KYC submissions',
                  )
                : Column(
                    children: [
                      for (final submission in _kyc) ...[
                        InfoRow(
                          title: submission.userEmail,
                          subtitle:
                              '${submission.legalFullName} · '
                              '${formatUtcDate(submission.submittedAt)}',
                          trailing: AppBadge(
                            submission.status,
                            tone: submission.status == 'approved'
                                ? AppBadgeTone.success
                                : submission.status == 'rejected'
                                ? AppBadgeTone.danger
                                : AppBadgeTone.warning,
                          ),
                          onTap: () => _reviewKyc(submission),
                        ),
                        const RowDivider(),
                      ],
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}
