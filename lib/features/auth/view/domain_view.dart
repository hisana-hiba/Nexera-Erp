import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../../core/layout/responsive.dart';
import '../../../core/session/session_view_model.dart';
import '../../../core/theme/app_theme.dart';
import '../../../ui/kit.dart';

String normalizeDomain(String raw) {
  var value = raw.trim().toLowerCase();
  value = value.replaceFirst(RegExp(r'^https?://'), '');
  final slash = value.indexOf('/');
  if (slash >= 0) value = value.substring(0, slash);
  const suffix = '.nexeraerp.com';
  if (value.endsWith(suffix)) value = value.substring(0, value.length - suffix.length);
  return value;
}

/// Keeps the editable field to the host only. The screen already shows `https://`.
class _DomainHostFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    var text = newValue.text.replaceFirst(RegExp(r'^https?://', caseSensitive: false), '');
    final slash = text.indexOf('/');
    if (slash >= 0) text = text.substring(0, slash);
    if (text == newValue.text) return newValue;
    return TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }
}

class DomainView extends StatefulWidget {
  const DomainView({super.key});

  @override
  State<DomainView> createState() => _DomainViewState();
}

class _DomainViewState extends State<DomainView> {
  final _domain = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _domain.dispose();
    super.dispose();
  }

  Future<void> _continue() async {
    final domain = normalizeDomain(_domain.text);
    if (domain.isEmpty) {
      setState(() => _error = 'Enter your company domain.');
      return;
    }
    final failure = await context.read<SessionViewModel>().connectDomain(domain);
    if (!mounted) return;
    setState(() => _error = failure);
  }

  @override
  Widget build(BuildContext context) {
    final checking = context.watch<SessionViewModel>().checking;
    const fieldRadius = 12.0;
    const fieldBorder = OutlineInputBorder(
      borderRadius: BorderRadius.all(Radius.circular(fieldRadius)),
      borderSide: BorderSide(color: AppColors.line),
    );

    return Scaffold(
      backgroundColor: AppColors.bg,
      body: SafeArea(
        child: NexResponsiveBody(
          child: ListView(
          padding: EdgeInsets.fromLTRB(
            NexLayout.gutter(context) + 4,
            NexLayout.isCompact(context) ? 32 : 56,
            NexLayout.gutter(context) + 4,
            24,
          ),
          children: [
            const Center(child: _DomainMark()),
            SizedBox(height: NexLayout.isCompact(context) ? 28 : 44),
            const Text(
              'Connect to Server',
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w800,
                height: 1.2,
                color: AppColors.ink,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Enter your company domain.',
              style: TextStyle(
                color: AppColors.muted,
                fontSize: 15,
                fontWeight: FontWeight.w400,
                height: 1.3,
              ),
            ),
            const SizedBox(height: 20),
            TextField(
              controller: _domain,
              keyboardType: TextInputType.url,
              textInputAction: TextInputAction.done,
              autocorrect: false,
              inputFormatters: [_DomainHostFormatter()],
              onChanged: (_) {
                if (_error != null) setState(() => _error = null);
              },
              onSubmitted: (_) => _continue(),
              style: const TextStyle(
                fontWeight: FontWeight.w500,
                fontSize: 15,
                color: AppColors.ink,
              ),
              decoration: const InputDecoration(
                hintText: 'yourcompany.com',
                hintStyle: TextStyle(
                  color: Color(0xFF9AA1AE),
                  fontWeight: FontWeight.w400,
                  fontSize: 15,
                ),
                filled: true,
                fillColor: Colors.white,
                isDense: true,
                prefixIcon: Padding(
                  padding: EdgeInsets.only(left: 14, right: 6),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.language_outlined, size: 22, color: Color(0xFF9AA1AE)),
                      SizedBox(width: 8),
                      Text(
                        'https://',
                        style: TextStyle(
                          color: AppColors.muted,
                          fontWeight: FontWeight.w500,
                          fontSize: 15,
                        ),
                      ),
                    ],
                  ),
                ),
                prefixIconConstraints: BoxConstraints(minWidth: 0, minHeight: 48),
                contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 16),
                border: fieldBorder,
                enabledBorder: fieldBorder,
                focusedBorder: fieldBorder,
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 10),
              Text(
                _error!,
                style: const TextStyle(color: AppColors.primary, fontWeight: FontWeight.w600),
              ),
            ],
            const SizedBox(height: 16),
            FilledButton(
              onPressed: checking ? null : _continue,
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
                minimumSize: const Size.fromHeight(52),
                elevation: 0,
                shape: const StadiumBorder(),
                textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
              ),
              child: Text(checking ? 'Checking…' : 'Continue'),
            ),
          ],
        ),
        ),
      ),
    );
  }
}

class _DomainMark extends StatelessWidget {
  const _DomainMark();

  @override
  Widget build(BuildContext context) {
    return const Column(
      children: [
        NexLogo(size: 78, showWord: false),
        SizedBox(height: 10),
        _DomainWordmark(),
      ],
    );
  }
}

class _DomainWordmark extends StatelessWidget {
  const _DomainWordmark();

  @override
  Widget build(BuildContext context) {
    return RichText(
      text: const TextSpan(
        style: TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.w800,
          letterSpacing: -0.3,
          color: AppColors.ink,
        ),
        children: [
          TextSpan(text: 'Nex'),
          TextSpan(text: 'Era', style: TextStyle(color: AppColors.primary)),
        ],
      ),
    );
  }
}
