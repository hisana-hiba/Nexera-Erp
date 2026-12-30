import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/layout/responsive.dart';
import '../../../core/model/permissions.dart';
import '../../../core/repository/erp_repository.dart';
import '../../../core/session/session_view_model.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common_widgets.dart';
import '../viewmodel/configuration_view_model.dart';
import 'configuration_pages.dart';

class ConfigurationView extends StatefulWidget {
  const ConfigurationView({super.key});

  @override
  State<ConfigurationView> createState() => _ConfigurationViewState();
}

class _ConfigurationViewState extends State<ConfigurationView> {
  late final ConfigurationViewModel _model;

  @override
  void initState() {
    super.initState();
    _model = ConfigurationViewModel(context.read<ErpRepository>())..load();
  }

  @override
  void dispose() {
    _model.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<SessionViewModel>().user;
    bool can(String permission) => user?.can(permission) ?? false;
    bool canAny(Iterable<String> permissions) => user?.canAny(permissions) ?? false;
    final pages = [
      if (can(Perm.deviceModelRead))
        ('Models', 'Devices used on intake', Icons.devices_outlined, const ModelsConfigPage()),
      if (canAny(Perm.deviceTypeConfig))
        ('Types', 'Complaints, QC and fields', Icons.category_outlined, const TypesConfigPage()),
      if (can(Perm.pricingRead))
        ('Pricing', 'Labour used on a job', Icons.sell_outlined, const PricingConfigPage()),
      if (can(Perm.rackRead))
        ('Racks', 'Ready / Rack storage', Icons.inventory_2_outlined, const RacksConfigPage()),
      if (can(Perm.numberingRead))
        ('Numbers', 'Next service number', Icons.tag, const NumberingConfigPage()),
      if (can(Perm.stickerRead))
        ('Stickers', 'Identification label', Icons.qr_code_2, const StickerConfigPage()),
      if (can(Perm.billingConfigRead))
        ('Ledgers', 'Billing accounts and tax', Icons.account_balance_outlined, const LedgerConfigPage()),
    ];
    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: AppBar(
        backgroundColor: AppColors.bg,
        title: const Text('Setup'),
      ),
      body: PageFrame(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final columns = NexLayout.columnsFor(
              constraints.maxWidth,
              minTile: 160,
              min: 2,
              max: 4,
            );
            return GridView.builder(
          padding: NexLayout.pagePadding(context, top: 8),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: columns,
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            childAspectRatio: columns > 2 ? 1.2 : 1.12,
          ),
          itemCount: pages.length,
          itemBuilder: (context, index) {
            final page = pages[index];
            return Material(
              color: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
                side: const BorderSide(color: AppColors.line),
              ),
              child: InkWell(
                borderRadius: BorderRadius.circular(20),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => ChangeNotifierProvider<ConfigurationViewModel>.value(
                      value: _model,
                      child: page.$4,
                    ),
                  ),
                ),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: AppColors.soft,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Icon(page.$3, color: AppColors.primary, size: 20),
                      ),
                      const Spacer(),
                      Text(
                        page.$1,
                        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16, letterSpacing: -0.2),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        page.$2,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: AppColors.muted, fontSize: 12, height: 1.3),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
            );
          },
        ),
      ),
    );
  }
}
