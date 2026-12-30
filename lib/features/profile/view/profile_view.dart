import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/model/entities.dart';
import '../../../core/layout/responsive.dart';
import '../../../core/model/permissions.dart';
import '../../../core/repository/erp_repository.dart';
import '../../../core/session/session_view_model.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/util/format.dart';
import '../../../core/widgets/common_widgets.dart';
import '../../configuration/view/configuration_view.dart';
import '../../customers/view/customers_view.dart';
import '../../returns/view/returns_view.dart';
import '../viewmodel/profile_view_model.dart';

class ProfileView extends StatefulWidget {
  const ProfileView({super.key});

  @override
  State<ProfileView> createState() => _ProfileViewState();
}

class _ProfileViewState extends State<ProfileView> {
  late final ProfileViewModel _model;

  @override
  void initState() {
    super.initState();
    _model = ProfileViewModel(context.read<ErpRepository>())..load();
  }

  @override
  void dispose() {
    _model.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final session = context.watch<SessionViewModel>();
    return AnimatedBuilder(
      animation: _model,
      builder: (context, _) {
        final user = _model.profile;
        return Scaffold(
          backgroundColor: AppColors.bg,
          appBar: AppBar(
            backgroundColor: AppColors.bg,
            title: const Text('Profile'),
          ),
          body: PageFrame(
            child: _model.loading
                ? const LoadingBlock()
                : user == null
                    ? Padding(
                        padding: const EdgeInsets.all(16),
                        child: ErrorBanner(message: _model.error ?? 'Profile unavailable.'),
                      )
                    : ListView(
                        padding: NexLayout.pagePadding(context, bottom: 28),
                        children: [
                          _ProfileCard(
                            user: user,
                            branches: _model.branches,
                            primaryBranchId: session.branchId ?? (_model.branches.length == 1 ? _model.branches.first.id : null),
                            onCustomers: user.can(Perm.customerRead)
                                ? () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const CustomersView()))
                                : null,
                            onReturns: user.can(Perm.returns)
                                ? () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const ReturnsView()))
                                : null,
                            onConfig: user.canAny(Perm.configMenu)
                                ? () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const ConfigurationView()))
                                : null,
                            onLogout: () async {
                              Navigator.of(context).pop();
                              await session.signOut();
                            },
                          ),
                        ],
                      ),
          ),
        );
      },
    );
  }
}

class _ProfileCard extends StatelessWidget {
  const _ProfileCard({
    required this.user,
    required this.branches,
    required this.primaryBranchId,
    required this.onLogout,
    this.onCustomers,
    this.onReturns,
    this.onConfig,
  });

  final AppUser user;
  final List<Branch> branches;
  final String? primaryBranchId;
  final VoidCallback? onCustomers;
  final VoidCallback? onReturns;
  final VoidCallback? onConfig;
  final VoidCallback onLogout;

  @override
  Widget build(BuildContext context) {
    final code = user.employeeCode;
    final accountLine = [
      if (code != null && code.isNotEmpty) code,
      'Nexcrest',
    ].join(' · ');
    final operations = <_Operation>[
      if (onReturns != null)
        _Operation(
          icon: Icons.assignment_return_outlined,
          title: 'Service return',
          subtitle: 'Link a device that comes back after service',
          onTap: onReturns!,
        ),
      if (onCustomers != null)
        _Operation(
          icon: Icons.person_search_outlined,
          title: 'Customer lookup',
          subtitle: 'Search customers or create a record',
          onTap: onCustomers!,
        ),
      if (onConfig != null)
        _Operation(
          icon: Icons.tune,
          title: 'Service configuration',
          subtitle: 'Models, racks, pricing and stickers',
          onTap: onConfig!,
        ),
    ];

    return Material(
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: const BorderSide(color: AppColors.line),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              children: [
                _Glyph(icon: Icons.grid_view_rounded),
                SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Profile & tools',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _Portrait(name: user.name),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(user.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, letterSpacing: -0.3)),
                      const SizedBox(height: 2),
                      Text(user.designation ?? user.role, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: AppColors.muted, fontWeight: FontWeight.w600)),
                      const SizedBox(height: 6),
                      Text(user.email, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: AppColors.muted, fontSize: 13)),
                      if ((user.phone ?? '').isNotEmpty)
                        Text(user.phone!, style: const TextStyle(color: AppColors.muted, fontSize: 13)),
                      Text(accountLine, style: const TextStyle(color: AppColors.muted, fontSize: 13)),
                      Text('Joined ${formatDate(user.joinedAt)}', style: const TextStyle(color: AppColors.muted, fontSize: 13)),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            const Text('Accessible branches', style: TextStyle(fontWeight: FontWeight.w800)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final branch in branches)
                  _BranchChip(label: branch.name, primary: branch.id == primaryBranchId),
              ],
            ),
            if (operations.isNotEmpty) ...[
              const SizedBox(height: 18),
              const Text('Service operations', style: TextStyle(fontWeight: FontWeight.w800)),
              const SizedBox(height: 8),
              for (var i = 0; i < operations.length; i++) ...[
                if (i > 0) const SizedBox(height: 8),
                operations[i],
              ],
            ],
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFFFFE8E2),
                  foregroundColor: const Color(0xFFD4534A),
                  minimumSize: const Size.fromHeight(48),
                  elevation: 0,
                ),
                onPressed: onLogout,
                icon: const Icon(Icons.logout, size: 18),
                label: const Text('Log out of NexEra ERP'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Portrait extends StatelessWidget {
  const _Portrait({required this.name});

  final String name;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 52,
      height: 52,
      alignment: Alignment.center,
      decoration: const BoxDecoration(color: AppColors.primary, shape: BoxShape.circle),
      child: Text(
        initials(name),
        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 16),
      ),
    );
  }
}

class _Glyph extends StatelessWidget {
  const _Glyph({required this.icon});

  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 36,
      height: 36,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: AppColors.soft, borderRadius: BorderRadius.circular(12)),
      child: Icon(icon, color: AppColors.primary, size: 18),
    );
  }
}

class _BranchChip extends StatelessWidget {
  const _BranchChip({required this.label, required this.primary});

  final String label;
  final bool primary;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: primary ? AppColors.soft : Colors.white,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: primary ? const Color(0xFFC9E6DC) : AppColors.line),
      ),
      child: Text(
        primary ? '$label · Primary' : label,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(color: primary ? AppColors.primaryDark : AppColors.ink, fontWeight: FontWeight.w700, fontSize: 13),
      ),
    );
  }
}

class _Operation extends StatelessWidget {
  const _Operation({required this.icon, required this.title, required this.subtitle, required this.onTap});

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: AppColors.line),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              _Glyph(icon: icon),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: const TextStyle(fontWeight: FontWeight.w800)),
                    const SizedBox(height: 2),
                    Text(subtitle, style: const TextStyle(color: AppColors.muted, fontSize: 12, height: 1.3)),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
