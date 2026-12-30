import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/layout/responsive.dart';
import '../../../core/model/drafts.dart';
import '../../../core/model/permissions.dart';
import '../../../core/repository/erp_repository.dart';
import '../../../core/session/session_view_model.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common_widgets.dart';
import '../viewmodel/customers_view_model.dart';

class CustomersView extends StatefulWidget {
  const CustomersView({super.key, this.selectMode = false});

  final bool selectMode;

  @override
  State<CustomersView> createState() => _CustomersViewState();
}

class _CustomersViewState extends State<CustomersView> {
  late final CustomersViewModel _model;
  final _search = TextEditingController();

  @override
  void initState() {
    super.initState();
    _model = CustomersViewModel(context.read<ErpRepository>())..load();
  }

  @override
  void dispose() {
    _model.dispose();
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final canCreate = context.watch<SessionViewModel>().user!.can(Perm.customerCreate);
    return AnimatedBuilder(
      animation: _model,
      builder: (context, _) {
        return Scaffold(
          appBar: AppBar(title: Text(widget.selectMode ? 'Choose' : 'People')),
          floatingActionButton: canCreate
              ? FloatingActionButton.extended(
                  onPressed: () => _create(context),
                  icon: const Icon(Icons.person_add_alt_1),
                  label: const Text('New'),
                )
              : null,
          body: PageFrame(
            child: Column(
              children: [
                Padding(
                  padding: NexLayout.pagePadding(context, top: 8, bottom: 8),
                  child: AppSearchField(
                    controller: _search,
                    hint: 'Name, phone or customer code',
                    onChanged: _model.search,
                  ),
                ),
                if (_model.error != null)
                  Padding(
                    padding: EdgeInsets.symmetric(horizontal: NexLayout.gutter(context)),
                    child: ErrorBanner(message: _model.error!, onClose: _model.clearError),
                  ),
                Expanded(
                  child: _model.loading
                      ? const LoadingBlock()
                      : _model.customers.isEmpty
                      ? const EmptyState(
                          title: 'No customers found',
                          message: 'Search by name, phone or code, or create a new customer.',
                        )
                      : ListView.separated(
                          padding: NexLayout.pagePadding(context, bottom: 96),
                          itemCount: _model.customers.length,
                          separatorBuilder: (_, _) => const Divider(height: 1),
                          itemBuilder: (context, index) {
                            final customer = _model.customers[index];
                            return InkWell(
                              onTap: widget.selectMode ? () => Navigator.pop(context, customer) : null,
                              child: Padding(
                                padding: const EdgeInsets.symmetric(vertical: 14),
                                child: Row(
                                  children: [
                                    InitialsAvatar(name: customer.name, radius: 22),
                                    const SizedBox(width: 14),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(customer.name, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 17)),
                                          const SizedBox(height: 2),
                                          Text(customer.phone, style: const TextStyle(color: AppColors.muted)),
                                        ],
                                      ),
                                    ),
                                    Text(customer.code, style: const TextStyle(color: AppColors.primary, fontWeight: FontWeight.w700, fontSize: 12)),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _create(BuildContext context) async {
    final draft = await Navigator.of(context).push<CustomerDraft>(
      MaterialPageRoute(builder: (_) => const CustomerFormView()),
    );
    if (draft == null) return;
    final created = await _model.create(draft);
    if (!context.mounted || created == null) return;
    if (widget.selectMode) Navigator.pop(context, created);
  }
}

class CustomerFormView extends StatefulWidget {
  const CustomerFormView({super.key});

  @override
  State<CustomerFormView> createState() => _CustomerFormViewState();
}

class _CustomerFormViewState extends State<CustomerFormView> {
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _email = TextEditingController();
  final _address = TextEditingController();
  final _gstin = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _email.dispose();
    _address.dispose();
    _gstin.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('New customer')),
      body: PageFrame(
        child: ListView(
          padding: NexLayout.pagePadding(context, top: 8),
          children: [
            if (_error != null) ...[
              ErrorBanner(message: _error!),
              const SizedBox(height: 12),
            ],
            TextField(controller: _name, decoration: const InputDecoration(labelText: 'Name')),
            const SizedBox(height: 12),
            TextField(
              controller: _phone,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(labelText: 'Phone'),
            ),
            const SizedBox(height: 12),
            TextField(controller: _email, decoration: const InputDecoration(labelText: 'Email')),
            const SizedBox(height: 12),
            TextField(controller: _address, decoration: const InputDecoration(labelText: 'Address')),
            const SizedBox(height: 12),
            TextField(controller: _gstin, decoration: const InputDecoration(labelText: 'GSTIN')),
            const SizedBox(height: 20),
            PrimaryButton(label: 'Save customer', onPressed: _save),
          ],
        ),
      ),
    );
  }

  void _save() {
    final name = _name.text.trim();
    final phone = _phone.text.replaceAll(RegExp(r'\D'), '');
    if (name.length < 2) {
      setState(() => _error = 'Customer name is required.');
      return;
    }
    if (phone.length < 7 || phone.length > 15) {
      setState(() => _error = 'Enter a phone number of 7 to 15 digits.');
      return;
    }
    final email = _email.text.trim();
    if (email.isNotEmpty && (!email.contains('@') || !email.contains('.'))) {
      setState(() => _error = 'Enter a valid email address.');
      return;
    }
    Navigator.pop(
      context,
      CustomerDraft()
        ..name = name
        ..phone = phone
        ..email = email
        ..address = _address.text.trim()
        ..gstin = _gstin.text.trim(),
    );
  }
}
