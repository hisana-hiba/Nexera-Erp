import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/repository/erp_repository.dart';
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
    final pages = [
      ('Models', 'Devices used on intake', Icons.devices_outlined, const ModelsConfigPage()),
      ('Types', 'Complaints, QC and fields', Icons.category_outlined, const TypesConfigPage()),
      ('Pricing', 'Labour used on a job', Icons.sell_outlined, const PricingConfigPage()),
      ('Racks', 'Ready / Rack storage', Icons.inventory_2_outlined, const RacksConfigPage()),
      ('Numbers', 'Next service number', Icons.tag, const NumberingConfigPage()),
      ('Stickers', 'Identification label', Icons.qr_code_2, const StickerConfigPage()),
      ('Ledgers', 'Billing accounts and tax', Icons.account_balance_outlined, const LedgerConfigPage()),
    ];
    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: AppBar(
        backgroundColor: AppColors.bg,
        title: const Text('Setup'),
      ),
      body: PageFrame(
        child: GridView.builder(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            childAspectRatio: 1.12,
          ),
          itemCount: pages.length,
          itemBuilder: (context, index) {
            final page = pages[index];
            return Material(
              color: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18),
                side: const BorderSide(color: AppColors.line),
              ),
              child: InkWell(
                borderRadius: BorderRadius.circular(18),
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
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(page.$3, color: AppColors.primary, size: 20),
                      ),
                      const Spacer(),
                      Text(
                        page.$1,
                        style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16, letterSpacing: -0.2),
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
        ),
      ),
    );
  }
}
