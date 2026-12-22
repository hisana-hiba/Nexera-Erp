import 'package:flutter/material.dart';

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
  Navigator.of(context, rootNavigator: true).push(
    MaterialPageRoute<void>(builder: (_) => page),
  );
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
  const NexLogo({super.key, this.size = 22, this.dark = true, this.showWord = true, this.color});

  final double size;
  final bool dark;
  final bool showWord;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final word = color ?? (dark ? AppColors.ink : Colors.white);
    final accent = color ?? AppColors.primary;
    return Row(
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
                TextSpan(text: 'Era', style: TextStyle(color: accent)),
              ],
            ),
          ),
        ],
      ],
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
  bool shouldRepaint(covariant _MarkPainter oldDelegate) => oldDelegate.color != color;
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

  @override
  Widget build(BuildContext context) {
    final content = body ?? const SizedBox.shrink();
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
              style: const TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.4,
                color: AppColors.ink,
              ),
            ),
        actions: actions,
      ),
      body: scroll
          ? ListView(
              padding: padding,
              children: [content],
            )
          : Padding(padding: padding, child: content),
      bottomNavigationBar: footer == null
          ? null
          : Material(
              color: AppColors.bg,
              child: SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                  child: footer,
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
  });

  final Widget child;
  final EdgeInsets padding;
  final VoidCallback? onTap;
  final Color? color;
  final Color? borderColor;
  final double borderWidth;

  @override
  Widget build(BuildContext context) {
    final box = Container(
      width: double.infinity,
      padding: padding,
      decoration: BoxDecoration(
        color: color ?? Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: borderColor ?? AppColors.line, width: borderWidth),
      ),
      child: child,
    );
    if (onTap == null) return box;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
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
    return Container(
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
          Text(
            label,
            style: TextStyle(color: colors.fg, fontSize: 12, fontWeight: FontWeight.w700),
          ),
        ],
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
          if (icon != null) ...[
            Icon(icon, size: 18),
            const SizedBox(width: 8),
          ],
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
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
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
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    color: value.isEmpty ? AppColors.muted : AppColors.ink,
                  ),
                ),
              ),
              const Icon(Icons.keyboard_arrow_down_rounded, color: AppColors.muted),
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
          Text(text, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
        ],
      ),
    );
  }
}

class NexInfo extends StatelessWidget {
  const NexInfo(this.text, {super.key, this.tone = NexTone.blue, this.icon = Icons.info_outline});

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
            child: Text(text, style: TextStyle(color: colors.fg, height: 1.35, fontWeight: FontWeight.w600)),
          ),
        ],
      ),
    );
  }
}

class NexAvatar extends StatelessWidget {
  const NexAvatar(this.initials, {super.key, this.radius = 22, this.tone = NexTone.pink});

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
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, letterSpacing: -0.3),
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
            Text(
              label,
              style: const TextStyle(
                color: AppColors.primary,
                fontWeight: FontWeight.w700,
                decoration: TextDecoration.underline,
                decorationColor: AppColors.primary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class NexTabs extends StatelessWidget {
  const NexTabs({super.key, required this.tabs, required this.index, required this.onChanged});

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
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        color: i == index ? AppColors.primary : AppColors.muted,
                      ),
                    ),
                  ),
                  Container(
                    height: 3,
                    decoration: BoxDecoration(
                      color: i == index ? AppColors.primary : Colors.transparent,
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
              value ? Icons.check_box_rounded : Icons.check_box_outline_blank_rounded,
              color: value ? AppColors.primary : AppColors.muted,
            ),
            if (icon != null) ...[
              const SizedBox(width: 8),
              Icon(icon, size: 18, color: AppColors.ink),
            ],
            const SizedBox(width: 8),
            Expanded(child: Text(label, style: const TextStyle(fontWeight: FontWeight.w600))),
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
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool showDivider;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 14),
        decoration: BoxDecoration(
          border: showDivider ? const Border(bottom: BorderSide(color: AppColors.line)) : null,
        ),
        child: Row(
          children: [
            Icon(icon, size: 20, color: AppColors.ink),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                  if (subtitle != null)
                    Text(subtitle!, style: const TextStyle(color: AppColors.muted, fontSize: 12)),
                ],
              ),
            ),
            ?trailing,
            if (trailing == null) const Icon(Icons.chevron_right, color: AppColors.muted),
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
      final available = media.size.height - media.viewInsets.bottom - media.padding.top;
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
                    decoration: BoxDecoration(color: AppColors.line, borderRadius: BorderRadius.circular(99)),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
                  child: Text(title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
                ),
                Flexible(
                  child: ListView(
                    shrinkWrap: true,
                    padding: const EdgeInsets.only(bottom: 8),
                    children: [
                      for (final option in options)
                        ListTile(
                          title: Text(option, style: const TextStyle(fontWeight: FontWeight.w600)),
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
