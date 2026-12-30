import 'dart:async';

import 'package:flutter/material.dart';

import '../core/layout/responsive.dart';
import '../core/theme/app_theme.dart';

enum NexTone { pink, blue, green, amber, red, violet, gray, slate }

class NexToneColors {
  const NexToneColors(this.fg, this.bg);
  final Color fg;
  final Color bg;

  static NexToneColors of(NexTone tone) {
    switch (tone) {
      case NexTone.pink:
        return const NexToneColors(AppColors.primary, AppColors.soft);
      case NexTone.blue:
        return const NexToneColors(Color(0xFF2563EB), Color(0xFFE8F1FF));
      case NexTone.green:
        return const NexToneColors(Color(0xFF15803D), Color(0xFFE7F8EE));
      case NexTone.amber:
        return const NexToneColors(Color(0xFFB45309), Color(0xFFFFF3D6));
      case NexTone.red:
        return const NexToneColors(Color(0xFFE11D48), Color(0xFFFFE8EE));
      case NexTone.violet:
        return const NexToneColors(Color(0xFF7C3AED), Color(0xFFF3E8FF));
      case NexTone.gray:
        return const NexToneColors(Color(0xFF4B5563), Color(0xFFF3F4F6));
      case NexTone.slate:
        return const NexToneColors(Color(0xFF334155), Color(0xFFEEF2F7));
    }
  }
}

void nexOpen(BuildContext context, Widget page) {
  Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));
}

void nexOpenFull(BuildContext context, Widget page) {
  Navigator.of(
    context,
    rootNavigator: true,
  ).push(MaterialPageRoute<void>(builder: (_) => page));
}

void nexToast(BuildContext context, String message) {
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text(message),
      behavior: SnackBarBehavior.floating,
      backgroundColor: AppColors.ink,
    ),
  );
}

class NexLogo extends StatelessWidget {
  const NexLogo({
    super.key,
    this.size = 22,
    this.dark = true,
    this.showWord = true,
    this.color,
  });

  final double size;
  final bool dark;
  final bool showWord;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final word = color ?? (dark ? AppColors.ink : Colors.white);
    final accent = color ?? AppColors.primary;
    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          CustomPaint(
            size: Size(size, size * 0.72),
            painter: _MarkPainter(color: accent),
          ),
          if (showWord) ...[
            const SizedBox(width: 8),
            RichText(
              text: TextSpan(
                style: TextStyle(
                  fontSize: size * 0.95,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.4,
                  color: word,
                ),
                children: [
                  const TextSpan(text: 'Nex'),
                  TextSpan(
                    text: 'Era',
                    style: TextStyle(color: accent),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _MarkPainter extends CustomPainter {
  _MarkPainter({required this.color});
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    final w = size.width;
    final h = size.height;
    final left = Path()
      ..moveTo(0, 0)
      ..lineTo(w * 0.46, h / 2)
      ..lineTo(0, h)
      ..close();
    final right = Path()
      ..moveTo(w, 0)
      ..lineTo(w * 0.54, h / 2)
      ..lineTo(w, h)
      ..close();
    canvas.drawPath(left, paint);
    canvas.drawPath(right, paint);
  }

  @override
  bool shouldRepaint(covariant _MarkPainter oldDelegate) =>
      oldDelegate.color != color;
}

class NexRefresh extends StatelessWidget {
  const NexRefresh({
    super.key,
    required this.onRefresh,
    required this.child,
  });

  final Future<void> Function() onRefresh;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      color: AppColors.primary,
      onRefresh: onRefresh,
      child: child,
    );
  }
}

class NexScaffold extends StatelessWidget {
  const NexScaffold({
    super.key,
    this.title,
    this.titleWidget,
    this.actions = const [],
    this.body,
    this.footer,
    this.showBack = true,
    this.onBack,
    this.scroll = true,
    this.padding = const EdgeInsets.fromLTRB(16, 4, 16, 24),
    this.background,
    this.onRefresh,
  });

  final String? title;
  final Widget? titleWidget;
  final List<Widget> actions;
  final Widget? body;
  final Widget? footer;
  final bool showBack;
  final VoidCallback? onBack;
  final bool scroll;
  final EdgeInsets padding;
  final Color? background;
  final Future<void> Function()? onRefresh;

  @override
  Widget build(BuildContext context) {
    final content = body ?? const SizedBox.shrink();
    final refresh = onRefresh ?? () async {};
    final resolvedPadding = padding == const EdgeInsets.fromLTRB(16, 4, 16, 24)
        ? NexLayout.pagePadding(context)
        : padding;
    Widget bodyWidget;
    if (scroll) {
      bodyWidget = NexRefresh(
        onRefresh: refresh,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: resolvedPadding,
          children: [content],
        ),
      );
    } else {
      bodyWidget = Padding(padding: resolvedPadding, child: content);
    }
    return Scaffold(
      backgroundColor: background ?? AppColors.bg,
      appBar: AppBar(
        backgroundColor: background ?? AppColors.bg,
        automaticallyImplyLeading: false,
        titleSpacing: 4,
        leading: showBack
            ? IconButton(
                onPressed: onBack ?? () => Navigator.of(context).maybePop(),
                icon: const Icon(Icons.chevron_left_rounded, size: 28),
              )
            : null,
        leadingWidth: showBack ? 44 : 0,
        title: titleWidget ??
            Text(
              title ?? '',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: NexLayout.isCompact(context) ? 20 : 22,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.4,
                color: AppColors.ink,
              ),
            ),
        actions: actions,
      ),
      body: NexResponsiveBody(child: bodyWidget),
      bottomNavigationBar: footer == null
          ? null
          : Material(
              color: AppColors.bg,
              child: SafeArea(
                top: false,
                child: NexResponsiveBody(
                  expand: false,
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(
                      NexLayout.gutter(context),
                      8,
                      NexLayout.gutter(context),
                      12,
                    ),
                    child: footer,
                  ),
                ),
              ),
            ),
    );
  }
}

class NexCard extends StatelessWidget {
  const NexCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(14),
    this.onTap,
    this.color,
    this.borderColor,
    this.borderWidth = 1,
    this.compact = false,
    this.shadow = false,
    this.flow = false,
  });

  final Widget child;
  final EdgeInsets padding;
  final VoidCallback? onTap;
  final Color? color;
  final Color? borderColor;
  final double borderWidth;
  final bool compact;
  final bool shadow;
  final bool flow;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(flow ? 22 : (compact ? 14 : 16));
    final box = DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: flow || shadow
            ? const [
                BoxShadow(
                  color: Color(0x141C1917),
                  blurRadius: 18,
                  offset: Offset(0, 8),
                ),
              ]
            : null,
      ),
      child: Material(
        color: color ?? Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: BorderSide(
            color: flow
                ? (borderColor ?? const Color(0x00FFFFFF))
                : (borderColor ?? AppColors.line),
            width: flow ? (borderColor == null ? 0 : borderWidth) : borderWidth,
          ),
        ),
        child: Padding(
          padding: flow
              ? const EdgeInsets.fromLTRB(14, 12, 14, 12)
              : (compact ? const EdgeInsets.fromLTRB(10, 8, 10, 8) : padding),
          child: child,
        ),
      ),
    );
    if (onTap == null) return box;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: radius,
        child: box,
      ),
    );
  }
}

class NexPill extends StatelessWidget {
  const NexPill(this.label, {super.key, this.tone = NexTone.gray, this.icon});

  final String label;
  final NexTone tone;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final colors = NexToneColors.of(tone);
    return ConstrainedBox(
      constraints: BoxConstraints(maxWidth: NexLayout.pillMaxWidth(context)),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: colors.bg,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 12, color: colors.fg),
              const SizedBox(width: 4),
            ],
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: colors.fg,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class NexButton extends StatelessWidget {
  const NexButton(
    this.label, {
    super.key,
    this.onPressed,
    this.icon,
    this.outline = false,
    this.expand = true,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool outline;
  final bool expand;

  @override
  Widget build(BuildContext context) {
    final child = FittedBox(
      fit: BoxFit.scaleDown,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[Icon(icon, size: 18), const SizedBox(width: 8)],
          Text(
            label,
            maxLines: 1,
            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
          ),
        ],
      ),
    );
    final button = outline
        ? OutlinedButton(
            onPressed: onPressed,
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.primary,
              side: const BorderSide(color: AppColors.primary, width: 1.4),
              backgroundColor: Colors.white,
              minimumSize: Size(expand ? double.infinity : 0, 52),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            child: child,
          )
        : FilledButton(
            onPressed: onPressed,
            style: FilledButton.styleFrom(
              minimumSize: Size(expand ? double.infinity : 0, 52),
            ),
            child: child,
          );
    return button;
  }
}

class NexSearch extends StatelessWidget {
  const NexSearch({
    super.key,
    required this.hint,
    this.controller,
    this.onChanged,
    this.trailing,
  });

  final String hint;
  final TextEditingController? controller;
  final ValueChanged<String>? onChanged;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      onChanged: onChanged,
      decoration: InputDecoration(
        hintText: hint,
        prefixIcon: const Icon(Icons.search, color: AppColors.muted),
        suffixIcon: trailing,
        filled: true,
        fillColor: Colors.white,
        contentPadding: const EdgeInsets.symmetric(vertical: 14),
      ),
    );
  }
}

class NexSelect extends StatelessWidget {
  const NexSelect({
    super.key,
    required this.value,
    this.icon,
    this.onTap,
    this.hint,
  });

  final String value;
  final IconData? icon;
  final VoidCallback? onTap;
  final String? hint;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.line),
          ),
          child: Row(
            children: [
              if (icon != null) ...[
                Icon(icon, size: 18, color: AppColors.muted),
                const SizedBox(width: 8),
              ],
              Expanded(
                child: Text(
                  value.isEmpty ? (hint ?? '') : value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    color: value.isEmpty ? AppColors.muted : AppColors.ink,
                  ),
                ),
              ),
              const Icon(
                Icons.keyboard_arrow_down_rounded,
                color: AppColors.muted,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class NexLabel extends StatelessWidget {
  const NexLabel(this.text, {super.key, this.icon});

  final String text;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          if (icon != null) ...[
            Icon(icon, size: 16, color: AppColors.ink),
            const SizedBox(width: 6),
          ],
          Expanded(
            child: Text(
              text,
              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
            ),
          ),
        ],
      ),
    );
  }
}

class NexInfo extends StatelessWidget {
  const NexInfo(
    this.text, {
    super.key,
    this.tone = NexTone.blue,
    this.icon = Icons.info_outline,
  });

  final String text;
  final NexTone tone;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final colors = NexToneColors.of(tone);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colors.bg,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: colors.fg),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                color: colors.fg,
                height: 1.35,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class NexAvatar extends StatelessWidget {
  const NexAvatar(
    this.initials, {
    super.key,
    this.radius = 22,
    this.tone = NexTone.pink,
  });

  final String initials;
  final double radius;
  final NexTone tone;

  @override
  Widget build(BuildContext context) {
    final colors = NexToneColors.of(tone);
    return CircleAvatar(
      radius: radius,
      backgroundColor: colors.bg,
      child: Text(
        initials,
        style: TextStyle(
          color: colors.fg,
          fontWeight: FontWeight.w800,
          fontSize: radius * 0.62,
        ),
      ),
    );
  }
}

class NexSectionTitle extends StatelessWidget {
  const NexSectionTitle(this.text, {super.key, this.trailing});

  final String text;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            text,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.3,
            ),
          ),
        ),
        ?trailing,
      ],
    );
  }
}

class NexLink extends StatelessWidget {
  const NexLink(this.label, {super.key, this.onTap, this.icon});

  final String label;
  final VoidCallback? onTap;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 16, color: AppColors.primary),
              const SizedBox(width: 4),
            ],
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: AppColors.primary,
                  fontWeight: FontWeight.w700,
                  decoration: TextDecoration.underline,
                  decorationColor: AppColors.primary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class NexTabs extends StatelessWidget {
  const NexTabs({
    super.key,
    required this.tabs,
    required this.index,
    required this.onChanged,
  });

  final List<String> tabs;
  final int index;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (var i = 0; i < tabs.length; i++)
          Expanded(
            child: InkWell(
              onTap: () => onChanged(i),
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8, top: 4),
                    child: Text(
                      tabs[i],
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: NexLayout.isCompact(context) ? 13 : 14,
                        color: i == index ? AppColors.primary : AppColors.muted,
                      ),
                    ),
                  ),
                  Container(
                    height: 3,
                    decoration: BoxDecoration(
                      color: i == index
                          ? AppColors.primary
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(99),
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class NexCheckRow extends StatelessWidget {
  const NexCheckRow({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    this.icon,
  });

  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () => onChanged(!value),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: [
            Icon(
              value
                  ? Icons.check_box_rounded
                  : Icons.check_box_outline_blank_rounded,
              color: value ? AppColors.primary : AppColors.muted,
            ),
            if (icon != null) ...[
              const SizedBox(width: 8),
              Icon(icon, size: 18, color: AppColors.ink),
            ],
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                label,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class NexMenuTile extends StatelessWidget {
  const NexMenuTile({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    this.trailing,
    this.onTap,
    this.showDivider = true,
    this.dense = false,
    this.flow = false,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool showDivider;
  final bool dense;
  final bool flow;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Container(
        padding: EdgeInsets.symmetric(
          horizontal: 4,
          vertical: dense ? 8 : 14,
        ),
        decoration: BoxDecoration(
          border: showDivider
              ? const Border(bottom: BorderSide(color: AppColors.line))
              : null,
        ),
        child: Row(
          children: [
            if (flow)
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: const Color(0xFFFFF1F4),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, size: 16, color: AppColors.primary),
              )
            else
              Icon(icon, size: dense ? 18 : 20, color: AppColors.ink),
            SizedBox(width: flow || dense ? 10 : 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: dense ? 13 : 15,
                    ),
                  ),
                  if (subtitle != null)
                    Text(
                      subtitle!,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppColors.muted,
                        fontSize: 12,
                      ),
                    ),
                ],
              ),
            ),
            ?trailing,
            if (trailing == null)
              const Icon(Icons.chevron_right, color: AppColors.muted),
          ],
        ),
      ),
    );
  }
}

Future<void> nexPick(
  BuildContext context, {
  required String title,
  required List<String> options,
  required ValueChanged<String> onPick,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (context) {
      final media = MediaQuery.of(context);
      final available =
          media.size.height - media.viewInsets.bottom - media.padding.top;
      final maxHeight = available < 160 ? 160.0 : available;
      return Padding(
        padding: EdgeInsets.only(bottom: media.viewInsets.bottom),
        child: SafeArea(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxHeight: maxHeight),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: 10),
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: AppColors.line,
                      borderRadius: BorderRadius.circular(99),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
                  child: Text(
                    title,
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 18,
                    ),
                  ),
                ),
                Flexible(
                  child: ListView(
                    shrinkWrap: true,
                    padding: const EdgeInsets.only(bottom: 8),
                    children: [
                      for (final option in options)
                        ListTile(
                          title: Text(
                            option,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                            onTap: () {
                            Navigator.pop(context);
                            onPick(option);
                          },
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    },
  );
}

class NexWorkflowRail extends StatelessWidget {
  const NexWorkflowRail({
    super.key,
    required this.labels,
    required this.view,
    required this.reached,
    required this.skipped,
    required this.onSelect,
    this.types = const [],
  });

  final List<String> labels;
  final List<String> types;
  final int view;
  final int reached;
  final bool Function(int index) skipped;
  final ValueChanged<int> onSelect;

  static const _done = Color(0xFF0F766E);
  static const _current = Color(0xFFE2185A);
  static const _idle = Color(0xFFD6D3D1);
  static const _skip = Color(0xFFEF4444);

  IconData _iconFor(int index) {
    final type = index < types.length ? types[index].toUpperCase() : '';
    final label = labels[index].toLowerCase();
    if (type == 'INTAKE' || label.contains('service entry')) {
      return Icons.build_rounded;
    }
    if (type == 'ASSIGN' || label.contains('assign')) {
      return Icons.person_rounded;
    }
    if (type == 'WORK' || label.contains('repair')) {
      return Icons.settings_rounded;
    }
    if (type == 'QC' || label.contains('quality')) {
      return Icons.verified_user_rounded;
    }
    if (type == 'RACK' || label.contains('rack')) {
      return Icons.inventory_2_rounded;
    }
    if (type == 'DELIVERY' ||
        label.contains('collect') ||
        label.contains('bill')) {
      return Icons.receipt_long_rounded;
    }
    return Icons.circle;
  }

  @override
  Widget build(BuildContext context) {
    if (labels.isEmpty) return const SizedBox.shrink();
    final currentLabel = labels[view.clamp(0, labels.length - 1)];
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(12, 14, 12, 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 0, 4, 10),
            child: Row(
              children: [
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: const Color(0xFFEEF2F7),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    'Step ${view + 1} of ${labels.length}',
                    style: const TextStyle(
                      color: AppColors.ink,
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    currentLabel,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
          ),
          LayoutBuilder(
            builder: (context, constraints) {
              final minWidth = labels.length * 68.0;
              final width = constraints.maxWidth < minWidth
                  ? minWidth
                  : constraints.maxWidth;
              return SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: SizedBox(
                  width: width,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (var index = 0; index < labels.length; index++)
                        Expanded(child: _step(index)),
                    ],
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _step(int index) {
    final isSkipped = skipped(index);
    final locked = isSkipped || index > reached;
    final current = !isSkipped && index == view;
    final done = !isSkipped && index < reached && !current;
    final reachedHere = !isSkipped && index <= reached;
    final color = isSkipped
        ? _skip
        : current
            ? _current
            : done
                ? _done
                : locked
                    ? _idle
                    : _done;
    final leftOn = index > 0 &&
        !skipped(index - 1) &&
        (index - 1) < reached &&
        reachedHere;
    final rightOn =
        index < labels.length - 1 && !isSkipped && index < reached;
    final leftColor = index == 0
        ? Colors.transparent
        : leftOn
            ? (index == view || index - 1 == view ? _current : _done)
            : _idle;
    final rightColor = index == labels.length - 1
        ? Colors.transparent
        : rightOn
            ? (index == view || index + 1 == view ? _current : _done)
            : _idle;

    return InkWell(
      onTap: locked ? null : () => onSelect(index),
      borderRadius: BorderRadius.circular(12),
      child: Column(
        children: [
          SizedBox(
            height: 42,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Container(height: 3, color: leftColor),
                    ),
                    const SizedBox(width: 34),
                    Expanded(
                      child: Container(height: 3, color: rightColor),
                    ),
                  ],
                ),
                SizedBox(
                  width: 40,
                  height: 40,
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Center(
                        child: Container(
                          width: 34,
                          height: 34,
                          decoration: BoxDecoration(
                            color: current
                                ? _current
                                : done
                                    ? _done
                                    : isSkipped
                                        ? _skip
                                        : const Color(0xFFF8FAFC),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: color,
                              width: current || done || isSkipped ? 0 : 1.4,
                            ),
                          ),
                          child: Icon(
                            isSkipped ? Icons.close_rounded : _iconFor(index),
                            size: 16,
                            color: current || done || isSkipped
                                ? Colors.white
                                : const Color(0xFF94A3B8),
                          ),
                        ),
                      ),
                      if (done || current || isSkipped)
                        Positioned(
                          right: 0,
                          top: 0,
                          child: Container(
                            width: 14,
                            height: 14,
                            decoration: BoxDecoration(
                              color: isSkipped
                                  ? _skip
                                  : current
                                      ? _current
                                      : _done,
                              borderRadius: BorderRadius.circular(5),
                              border:
                                  Border.all(color: Colors.white, width: 1.4),
                            ),
                            child: Center(
                              child: isSkipped
                                  ? const Icon(
                                      Icons.close,
                                      size: 8,
                                      color: Colors.white,
                                    )
                                  : done
                                      ? const Icon(
                                          Icons.check,
                                          size: 9,
                                          color: Colors.white,
                                        )
                                      : Text(
                                          '${index + 1}',
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontSize: 8,
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          Text(
            labels[index],
            maxLines: 2,
            textAlign: TextAlign.center,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: labels.length > 5 ? 9 : 10,
              height: 1.15,
              fontWeight: current ? FontWeight.w800 : FontWeight.w600,
              color: isSkipped
                  ? _skip
                  : current
                      ? _current
                      : done
                          ? _done
                          : const Color(0xFFA8A29E),
            ),
          ),
        ],
      ),
    );
  }
}
