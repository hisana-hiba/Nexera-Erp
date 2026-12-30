import 'package:flutter/material.dart';

import '../../../ui/app_icons.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../../core/layout/responsive.dart';
import '../../../core/session/session_view_model.dart';
import '../../../core/theme/app_theme.dart';
import '../../../ui/art.dart';
import '../../../ui/kit.dart';

String normalizeDomain(String raw) {
  var value = raw.trim().toLowerCase();
  value = value.replaceFirst(RegExp(r'^https?://'), '');
  final slash = value.indexOf('/');
  if (slash >= 0) value = value.substring(0, slash);
  const suffix = '.nexeraerp.com';
  if (value.endsWith(suffix))
    value = value.substring(0, value.length - suffix.length);
  return value;
}

/// Keeps the editable field to the host only. The screen already shows `https://`.
class _DomainHostFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    var text = newValue.text.replaceFirst(
      RegExp(r'^https?://', caseSensitive: false),
      '',
    );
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
    final failure = await context.read<SessionViewModel>().connectDomain(
      domain,
    );
    if (!mounted) return;
    setState(() => _error = failure);
  }

  @override
  Widget build(BuildContext context) {
    final checking = context.watch<SessionViewModel>().checking;
    const fieldBorder = OutlineInputBorder(
      borderRadius: BorderRadius.all(Radius.circular(AppRadius.control)),
      borderSide: BorderSide.none,
    );

    final compact = NexLayout.isCompact(context);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light.copyWith(
        statusBarColor: Colors.transparent,
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          const NexBackdrop(),
          // The form rises over the drawing when the keyboard is open.
          if (MediaQuery.viewInsetsOf(context).bottom == 0)
            const Align(
              alignment: Alignment(0, -0.36),
              child: FractionallySizedBox(
                heightFactor: 0.36,
                widthFactor: 0.9,
                child: ServiceScene(),
              ),
            ),
          Scaffold(
            backgroundColor: Colors.transparent,
            body: SafeArea(
              child: LayoutBuilder(
                builder: (context, constraints) => SingleChildScrollView(
                  child: Center(
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        maxWidth: 480,
                        minHeight: constraints.maxHeight,
                      ),
                      child: Padding(
                        padding: EdgeInsets.fromLTRB(
                          NexLayout.gutter(context) + 6,
                          compact ? 28 : 44,
                          NexLayout.gutter(context) + 6,
                          28,
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const _DomainMark(),
                            Padding(
                              padding: const EdgeInsets.only(top: 32),
                              child: _form(checking, fieldBorder),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _form(bool checking, InputBorder fieldBorder) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'Connect to Server',
          style: TextStyle(
            fontFamily: AppTheme.displayFont,
            fontFeatures: AppTheme.lining,
            fontSize: 36,
            fontWeight: FontWeight.w700,
            letterSpacing: -1.1,
            height: 1.15,
            color: Colors.white,
          ),
        ),
        const SizedBox(height: 8),
        const Text(
          'Enter your company domain.',
          style: TextStyle(color: Color(0xFFF3CDD6), fontSize: 16, height: 1.3),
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
          decoration: InputDecoration(
            hintText: 'yourcompany.com',
            hintStyle: const TextStyle(
              color: AppColors.muted,
              fontWeight: FontWeight.w400,
              fontSize: 15,
            ),
            filled: true,
            fillColor: Colors.white,
            isDense: true,
            prefixIcon: const Padding(
              padding: EdgeInsets.only(left: 14, right: 6),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    NexIcons.languageOutlined,
                    size: 22,
                    color: AppColors.muted,
                  ),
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
            prefixIconConstraints: const BoxConstraints(
              minWidth: 0,
              minHeight: 48,
            ),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 18,
            ),
            border: fieldBorder,
            enabledBorder: fieldBorder,
            focusedBorder: const OutlineInputBorder(
              borderRadius: BorderRadius.all(
                Radius.circular(AppRadius.control),
              ),
              borderSide: BorderSide(color: AppColors.sage, width: 2),
            ),
          ),
        ),
        if (_error != null) ...[
          const SizedBox(height: 10),
          Text(
            _error!,
            style: const TextStyle(
              color: Color(0xFFFFB9AE),
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
        const SizedBox(height: 14),
        FilledButton(
          onPressed: checking ? null : _continue,
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.accent,
            foregroundColor: AppColors.deep,
            disabledBackgroundColor: AppColors.sage,
            disabledForegroundColor: AppColors.deep,
          ),
          child: Text(checking ? 'Checking…' : 'Continue'),
        ),
      ],
    );
  }
}

class _DomainMark extends StatelessWidget {
  const _DomainMark();

  @override
  Widget build(BuildContext context) {
    return const NexLogo(size: 38, color: Colors.white);
  }
}
