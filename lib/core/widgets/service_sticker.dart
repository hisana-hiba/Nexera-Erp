import 'package:flutter/material.dart';

import '../model/entities.dart';
import '../theme/app_theme.dart';

class ServiceSticker extends StatelessWidget {
  const ServiceSticker({
    super.key,
    required this.config,
    required this.serviceNo,
    required this.customer,
    required this.device,
    required this.branch,
    required this.date,
  });

  final StickerConfig config;
  final String serviceNo;
  final String customer;
  final String device;
  final String branch;
  final String date;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.ink, width: 1.2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            color: AppColors.ink,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            child: const Text(
              'NEXERA  ·  SERVICE TAG',
              style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700, letterSpacing: 1.2, fontSize: 11),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (config.showServiceNo)
                  Text(
                    serviceNo,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w700, letterSpacing: -0.6),
                  ),
                if (config.showCustomer)
                  Text(customer, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600)),
                if (config.showDevice) Text(device, maxLines: 2, overflow: TextOverflow.ellipsis),
                if (config.showBranch)
                  Text(branch, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: AppColors.muted)),
                if (config.showDate)
                  Text(date, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: AppColors.muted)),
                if (config.showBarcode) ...[
                  const SizedBox(height: 12),
                  LayoutBuilder(
                    builder: (context, constraints) {
                      return ClipRect(
                        child: SizedBox(
                          height: 36,
                          width: constraints.maxWidth,
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              for (final code in serviceNo.codeUnits)
                                Container(
                                  width: code.isEven ? 2 : 3,
                                  margin: EdgeInsets.only(right: code % 3 == 0 ? 2 : 1),
                                  color: AppColors.ink,
                                ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ],
                if (config.footer.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(config.footer, style: const TextStyle(fontSize: 12)),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
