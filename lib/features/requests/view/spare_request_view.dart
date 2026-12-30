import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/layout/responsive.dart';
import '../../../core/model/entities.dart';
import '../../../core/repository/erp_repository.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/util/format.dart';
import '../../../core/widgets/common_widgets.dart';

class SpareRequestView extends StatefulWidget {
  const SpareRequestView({super.key, required this.deviceId, required this.branchId});

  final String deviceId;
  final String branchId;

  @override
  State<SpareRequestView> createState() => _SpareRequestViewState();
}

class _SpareRequestViewState extends State<SpareRequestView> {
  final _search = TextEditingController();
  final _note = TextEditingController();
  final _qty = TextEditingController(text: '1');
  List<CatalogProduct> _products = [];
  CatalogProduct? _selected;
  String? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final rows = await context.read<ErpRepository>().searchProducts(
      _search.text,
      widget.branchId,
      ProductKind.spare,
    );
    if (mounted) setState(() => _products = rows);
  }

  @override
  void dispose() {
    _search.dispose();
    _note.dispose();
    _qty.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Request a part')),
      body: PageFrame(
        child: ListView(
          padding: NexLayout.pagePadding(context, top: 8),
          children: [
            const StatusBanner(
              message: 'If branch stock is short, this also raises a purchase request linked to the device. Approval and fulfilment stay separate.',
            ),
            const SizedBox(height: 12),
            if (_error != null) ...[ErrorBanner(message: _error!), const SizedBox(height: 12)],
            AppSearchField(controller: _search, hint: 'Search spares', onChanged: (_) => _load()),
            const SizedBox(height: 12),
            for (final product in _products)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: SurfaceCard(
                  color: _selected?.id == product.id ? AppColors.soft : Colors.white,
                  onTap: () => setState(() => _selected = product),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(product.name, style: const TextStyle(fontWeight: FontWeight.w800)),
                            Text('${product.sku} · stock ${product.stockAt(widget.branchId)}', style: const TextStyle(color: AppColors.muted)),
                          ],
                        ),
                      ),
                      Text(money(product.price), style: const TextStyle(fontWeight: FontWeight.w700)),
                    ],
                  ),
                ),
              ),
            TextField(controller: _qty, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Quantity')),
            const SizedBox(height: 8),
            TextField(controller: _note, decoration: const InputDecoration(labelText: 'Note'), minLines: 2, maxLines: 3),
            const SizedBox(height: 16),
            PrimaryButton(label: 'Submit request', busy: _busy, onPressed: _selected == null ? null : _submit),
          ],
        ),
      ),
    );
  }

  Future<void> _submit() async {
    final qty = int.tryParse(_qty.text) ?? 0;
    setState(() { _busy = true; _error = null; });
    try {
      await context.read<ErpRepository>().requestSpare(widget.deviceId, _selected!.id, qty, _note.text);
      if (mounted) Navigator.pop(context);
    } catch (error) {
      setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }
}
