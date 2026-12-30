import 'package:flutter/material.dart';

import '../../../ui/app_icons.dart';
import 'package:provider/provider.dart';

import '../../../core/layout/responsive.dart';
import '../../../core/model/permissions.dart';
import '../../../core/session/session_view_model.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common_widgets.dart';
import '../../approvals/view/approvals_view.dart';
import '../../configuration/view/configuration_view.dart';
import '../../customers/view/customers_view.dart';
import '../../profile/view/profile_view.dart';
import '../../returns/view/returns_view.dart';

class MoreView extends StatelessWidget {
  const MoreView({super.key});

  @override
  Widget build(BuildContext context) {
    final user = context.watch<SessionViewModel>().user!;
    final items = <_MoreItem>[
      if (user.can(Perm.customerRead))
        _MoreItem('Customers', 'Search or create a customer', const CustomersView()),
      if (user.can(Perm.complaintReview) || user.can(Perm.spareReview) || user.can(Perm.purchasePost))
        _MoreItem('Request approval', 'Spares, complaints and purchases', const ApprovalsView()),
      if (user.can(Perm.returns))
        _MoreItem('Service returns', 'Devices coming back after service', const ReturnsView()),
      if (user.canAny(Perm.configMenu))
        _MoreItem('Service configuration', 'Models, pricing, racks, billing setup', const ConfigurationView()),
      _MoreItem('Profile', 'Account, role and branches', const ProfileView()),
    ];
    return PageFrame(
      child: ListView(
        padding: NexLayout.pagePadding(context, top: 8, bottom: 28),
        children: [
          const Text('MORE', style: TextStyle(fontSize: 11, letterSpacing: 1.4, fontWeight: FontWeight.w700, color: AppColors.muted)),
          const SizedBox(height: 4),
          Text(
            user.name,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: NexLayout.isCompact(context) ? 26 : 32,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.8,
              height: 1.05,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            '${user.role} · ${user.email}',
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: AppColors.muted),
          ),
          const SizedBox(height: 18),
          Material(
            color: Colors.white,
            borderRadius: BorderRadius.circular(28),
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                for (var i = 0; i < items.length; i++) ...[
                  InkWell(
                    onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => items[i].page)),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(18, 16, 16, 16),
                      child: Row(
                        children: [
                          SizedBox(
                            width: 28,
                            child: Text(
                              '${i + 1}'.padLeft(2, '0'),
                              style: const TextStyle(color: AppColors.primary, fontWeight: FontWeight.w700),
                            ),
                          ),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(items[i].title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                                const SizedBox(height: 2),
                                Text(items[i].subtitle, style: const TextStyle(color: AppColors.muted, fontSize: 13)),
                              ],
                            ),
                          ),
                          const Icon(NexIcons.arrowOutward, size: 18, color: AppColors.ink),
                        ],
                      ),
                    ),
                  ),
                  if (i != items.length - 1) const Divider(height: 1, indent: 18, endIndent: 18),
                ],
              ],
            ),
          ),
          const SizedBox(height: 18),
          SecondaryButton(
            label: 'Log out',
            icon: NexIcons.logout,
            onPressed: () => context.read<SessionViewModel>().signOut(),
          ),
        ],
      ),
    );
  }
}

class _MoreItem {
  const _MoreItem(this.title, this.subtitle, this.page);
  final String title;
  final String subtitle;
  final Widget page;
}
