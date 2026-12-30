import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/layout/responsive.dart';
import '../../../core/repository/erp_repository.dart';
import '../../../core/widgets/common_widgets.dart';

class ComplaintRequestView extends StatefulWidget {
  const ComplaintRequestView({super.key, required this.deviceId});

  final String deviceId;

  @override
  State<ComplaintRequestView> createState() => _ComplaintRequestViewState();
}

class _ComplaintRequestViewState extends State<ComplaintRequestView> {
  final _title = TextEditingController();
  final _detail = TextEditingController();
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _title.dispose();
    _detail.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Additional complaint')),
      body: PageFrame(
        child: ListView(
          padding: NexLayout.pagePadding(context, top: 8),
          children: [
            const StatusBanner(
              message: 'This is an extra fault found on the device. It is not a customer grievance about service quality. Approval adds it to the repair.',
            ),
            const SizedBox(height: 12),
            if (_error != null) ...[ErrorBanner(message: _error!), const SizedBox(height: 12)],
            TextField(controller: _title, decoration: const InputDecoration(labelText: 'Fault')),
            const SizedBox(height: 12),
            TextField(controller: _detail, minLines: 3, maxLines: 5, decoration: const InputDecoration(labelText: 'What did you find?')),
            const SizedBox(height: 16),
            PrimaryButton(label: 'Submit for review', busy: _busy, onPressed: _submit),
          ],
        ),
      ),
    );
  }

  Future<void> _submit() async {
    setState(() { _busy = true; _error = null; });
    try {
      await context.read<ErpRepository>().requestComplaint(widget.deviceId, _title.text, _detail.text);
      if (mounted) Navigator.pop(context);
    } catch (error) {
      setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }
}
