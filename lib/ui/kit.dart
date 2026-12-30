import 'dart:async';

import 'package:flutter/material.dart';

import 'app_icons.dart';

import '../core/layout/responsive.dart';
import '../core/theme/app_theme.dart';
import 'art.dart';

export 'logo.dart';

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
        return const NexToneColors(AppColors.info, AppColors.infoSoft);
      case NexTone.green:
        return const NexToneColors(AppColors.success, AppColors.successSoft);
      case NexTone.amber:
        return const NexToneColors(AppColors.warning, AppColors.warningSoft);
      case NexTone.red:
        return const NexToneColors(AppColors.danger, AppColors.dangerSoft);
      case NexTone.violet:
        return const NexToneColors(AppColors.violet, AppColors.violetSoft);
      case NexTone.gray:
        return const NexToneColors(AppColors.inkSoft, AppColors.fill);
      case NexTone.slate:
        return const NexToneColors(AppColors.inkSoft, AppColors.fill);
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
      backgroundColor: AppColors.deep,
    ),
  );
}

class NexRefresh extends StatelessWidget {
  const NexRefresh({super.key, required this.onRefresh, required this.child});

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

/// Leading slot width that keeps the back button on the page gutter.
double nexLeadingWidth(BuildContext context) => NexLayout.gutter(context) + 44;

/// Standard round back button for app bars.
Widget nexLeading(BuildContext context, {VoidCallback? onTap}) {
  return Padding(
    padding: EdgeInsets.only(left: NexLayout.gutter(context)),
    child: Center(
      child: NexRoundButton(
        icon: NexIcons.arrowBackRounded,
        color: Colors.white,
        background: Colors.white.withValues(alpha: 0.12),
        onTap: onTap ?? () => Navigator.of(context).maybePop(),
      ),
    ),
  );
}

/// Dark page header over a quiet line pattern. Buttons inside it turn light.
class NexHeaderBar extends StatelessWidget implements PreferredSizeWidget {
  const NexHeaderBar({
    super.key,
    this.title,
    this.leading,
    this.leadingWidth,
    this.titleSpacing,
    this.actions,
    this.automaticallyImplyLeading = true,
    this.height = 76,
  });

  final Widget? title;
  final Widget? leading;
  final double? leadingWidth;
  final double? titleSpacing;
  final List<Widget>? actions;
  final bool automaticallyImplyLeading;
  final double height;

  @override
  Size get preferredSize => Size.fromHeight(height);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Theme(
      data: theme.copyWith(
        colorScheme: theme.colorScheme.copyWith(
          primary: AppColors.accent,
          onPrimary: AppColors.deep,
        ),
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.accent,
            foregroundColor: AppColors.deep,
          ).merge(theme.filledButtonTheme.style),
        ),
        textButtonTheme: TextButtonThemeData(
          style: TextButton.styleFrom(
            foregroundColor: AppColors.accent,
          ).merge(theme.textButtonTheme.style),
        ),
      ),
      child: AppBar(
        toolbarHeight: height,
        automaticallyImplyLeading: automaticallyImplyLeading,
        leading: leading,
        leadingWidth: leadingWidth,
        titleSpacing: titleSpacing,
        title: title,
        actions: actions,
        flexibleSpace: const NexHeaderArt(),
      ),
    );
  }
}

/// Light page surface with rounded top corners, laid under a [NexHeaderBar].
class NexSheet extends StatelessWidget {
  const NexSheet({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.bg,
      borderRadius: const BorderRadius.vertical(
        top: Radius.circular(AppRadius.sheet),
      ),
      clipBehavior: Clip.antiAlias,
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
    this.padding = const EdgeInsets.fromLTRB(16, 4, 16, 28),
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
  final Future<void> Function()? onRefresh;

  @override
  Widget build(BuildContext context) {
    final content = body ?? const SizedBox.shrink();
    final refresh = onRefresh ?? () async {};
    final resolvedPadding = padding == const EdgeInsets.fromLTRB(16, 4, 16, 28)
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
      backgroundColor: AppColors.header,
      appBar: NexHeaderBar(
        automaticallyImplyLeading: false,
        titleSpacing: showBack ? 12 : NexLayout.gutter(context) + 4,
        leading: showBack ? nexLeading(context, onTap: onBack) : null,
        leadingWidth: showBack ? nexLeadingWidth(context) : 0,
        title:
            titleWidget ??
            Text(
              title ?? '',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: NexLayout.isCompact(context) ? 20 : 22,
              ),
            ),
        actions: actions,
      ),
      body: NexSheet(child: NexResponsiveBody(child: bodyWidget)),
      bottomNavigationBar: footer == null ? null : NexFooter(child: footer!),
    );
  }
}

/// Strip that keeps the page's main action above the system bar.
class NexFooter extends StatelessWidget {
  const NexFooter({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final side = NexLayout.gutter(context);
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: AppColors.bg,
        border: Border(top: BorderSide(color: AppColors.line)),
      ),
      child: SafeArea(
        top: false,
        child: NexResponsiveBody(
          expand: false,
          child: Padding(
            padding: EdgeInsets.fromLTRB(side, 12, side, 12),
            child: child,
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
    this.padding = const EdgeInsets.all(16),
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
    final radius = BorderRadius.circular(compact ? 18 : AppRadius.card);
    final body = Padding(
      padding: flow
          ? const EdgeInsets.all(16)
          : (compact ? const EdgeInsets.fromLTRB(12, 10, 12, 10) : padding),
      child: child,
    );
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: flow || shadow ? AppShadows.raised : AppShadows.card,
      ),
      child: Material(
        color: color ?? Colors.white,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: borderColor == null
              ? BorderSide.none
              : BorderSide(color: borderColor!, width: borderWidth),
        ),
        child: onTap == null ? body : InkWell(onTap: onTap, child: body),
      ),
    );
  }
}

/// Round white icon button used for back and header actions.
class NexRoundButton extends StatelessWidget {
  const NexRoundButton({
    super.key,
    required this.icon,
    this.onTap,
    this.color = AppColors.ink,
    this.background = Colors.white,
  });

  final IconData icon;
  final VoidCallback? onTap;
  final Color color;
  final Color background;

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: 44,
      child: Material(
        color: background,
        shape: const CircleBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Icon(icon, size: 20, color: color),
        ),
      ),
    );
  }
}

/// Tinted tile with a solid icon over an enlarged ghost of itself.
class NexIconBadge extends StatelessWidget {
  const NexIconBadge(
    this.icon, {
    super.key,
    this.tone = NexTone.pink,
    this.size = 42,
  });

  final IconData icon;
  final NexTone tone;
  final double size;

  /// Tones that read well side by side in a menu.
  static const cycle = [
    NexTone.pink,
    NexTone.blue,
    NexTone.amber,
    NexTone.green,
    NexTone.violet,
  ];

  static List<Color> gradient(NexTone tone) => switch (tone) {
    NexTone.pink => const [Color(0xFFCC5671), Color(0xFF6D1D32)],
    NexTone.blue => const [Color(0xFF4699AE), Color(0xFF1B5067)],
    NexTone.green => const [Color(0xFF55B07A), Color(0xFF1F6B43)],
    NexTone.amber => const [Color(0xFFE8AE4B), Color(0xFFAF6A14)],
    NexTone.red => const [Color(0xFFE27564), Color(0xFFA5301F)],
    NexTone.violet => const [Color(0xFF8E79BD), Color(0xFF503D77)],
    NexTone.gray ||
    NexTone.slate => const [Color(0xFF9C7A84), Color(0xFF5E3F49)],
  };

  @override
  Widget build(BuildContext context) {
    final colors = NexToneColors.of(tone);
    return Container(
      width: size,
      height: size,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(size * 0.34),
        color: colors.bg,
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          Positioned(
            right: -size * 0.28,
            bottom: -size * 0.28,
            child: Transform.rotate(
              angle: -0.25,
              child: Icon(
                icon,
                size: size * 0.95,
                color: colors.fg.withValues(alpha: 0.13),
              ),
            ),
          ),
          ShaderMask(
            blendMode: BlendMode.srcIn,
            shaderCallback: (bounds) => LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: gradient(tone),
            ).createShader(bounds),
            child: Icon(icon, size: size * 0.52, color: Colors.white),
          ),
        ],
      ),
    );
  }
}

/// Friendly placeholder for a list with nothing in it.
class NexEmpty extends StatelessWidget {
  const NexEmpty(this.message, {super.key, this.icon = NexIcons.inboxOutlined});

  final String message;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 32),
      child: Center(
        child: Column(
          children: [
            NexIconBadge(icon, size: 64),
            const SizedBox(height: 12),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: AppColors.muted,
                fontSize: 15,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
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
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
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
                  fontFamily: AppTheme.fontFamily,
                  color: colors.fg,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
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
          Text(label, maxLines: 1),
        ],
      ),
    );
    final button = outline
        ? OutlinedButton(
            onPressed: onPressed,
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.primary,
              side: const BorderSide(color: AppColors.primaryLine, width: 1.4),
              backgroundColor: Colors.white,
              minimumSize: Size(expand ? double.infinity : 0, 54),
            ),
            child: child,
          )
        : FilledButton(
            onPressed: onPressed,
            style: FilledButton.styleFrom(
              minimumSize: Size(expand ? double.infinity : 0, 54),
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
        prefixIcon: const Icon(
          NexIcons.searchRounded,
          size: 22,
          color: AppColors.muted,
        ),
        suffixIcon: trailing,
        filled: true,
        fillColor: AppColors.field,
        contentPadding: const EdgeInsets.symmetric(vertical: 16),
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
      borderRadius: BorderRadius.circular(AppRadius.control),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.control),
        child: Container(
          constraints: const BoxConstraints(minHeight: 52),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadius.control),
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
                    fontWeight: FontWeight.w500,
                    color: value.isEmpty ? AppColors.muted : AppColors.ink,
                  ),
                ),
              ),
              const Icon(
                NexIcons.keyboardArrowDownRounded,
                color: AppColors.muted, size: 16),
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
              style: const TextStyle(
                color: AppColors.inkSoft,
                fontWeight: FontWeight.w600,
                fontSize: 14,
              ),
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
    this.icon = NexIcons.infoOutline,
  });

  final String text;
  final NexTone tone;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final colors = NexToneColors.of(tone);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colors.bg,
        borderRadius: BorderRadius.circular(AppRadius.control),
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
                height: 1.4,
                fontWeight: FontWeight.w500,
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
          fontWeight: FontWeight.w700,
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
              fontFamily: AppTheme.displayFont,
              fontFeatures: AppTheme.lining,
              fontSize: 21,
              fontWeight: FontWeight.w600,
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
      borderRadius: BorderRadius.circular(10),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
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
                  fontWeight: FontWeight.w600,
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
    this.badges = const {},
    this.menuIndex,
  });

  final List<String> tabs;
  final int index;
  final ValueChanged<int> onChanged;

  /// Count text shown after a tab label, keyed by tab index.
  final Map<int, String> badges;

  /// Tab that opens a menu, marked with a down arrow.
  final int? menuIndex;

  @override
  Widget build(BuildContext context) {
    final small = tabs.length > 3 || NexLayout.isCompact(context);
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(999),
        boxShadow: AppShadows.card,
      ),
      child: Row(
        children: [
          for (var i = 0; i < tabs.length; i++) Expanded(child: _tab(i, small)),
        ],
      ),
    );
  }

  Widget _tab(int i, bool small) {
    final on = i == index;
    final badge = badges[i];
    return Semantics(
      button: true,
      selected: on,
      child: Material(
        color: on ? AppColors.deep : Colors.transparent,
        borderRadius: BorderRadius.circular(999),
        child: InkWell(
          onTap: () => onChanged(i),
          borderRadius: BorderRadius.circular(999),
          child: Container(
            height: 44,
            alignment: Alignment.center,
            padding: EdgeInsets.symmetric(horizontal: small ? 4 : 8),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    tabs[i],
                    maxLines: 1,
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: small ? 13 : 14,
                      color: on ? Colors.white : AppColors.muted,
                    ),
                  ),
                  if (badge != null) ...[
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: on ? AppColors.accent : AppColors.soft,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        badge,
                        style: TextStyle(
                          color: on ? AppColors.deep : AppColors.primary,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                  if (i == menuIndex)
                    Icon(
                      NexIcons.keyboardArrowDownRounded,
                      size: 16,
                      color: on ? Colors.white : AppColors.muted,
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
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
        padding: const EdgeInsets.symmetric(vertical: 11),
        child: Row(
          children: [
            Icon(
              value
                  ? NexIcons.checkBoxRounded
                  : NexIcons.checkBoxOutlineBlankRounded,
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
                style: const TextStyle(fontWeight: FontWeight.w500),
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
    this.tone = NexTone.pink,
  });

  final NexTone tone;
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
        padding: EdgeInsets.symmetric(vertical: dense ? 8 : 11),
        decoration: BoxDecoration(
          border: showDivider
              ? const Border(bottom: BorderSide(color: AppColors.line))
              : null,
        ),
        child: Row(
          children: [
            NexIconBadge(icon, tone: tone, size: dense ? 34 : 42),
            SizedBox(width: dense ? 10 : 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: dense ? 14 : 15,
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
              const Icon(
                NexIcons.chevronRightRounded,
                size: 16,
                color: AppColors.hint,
              ),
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
      borderRadius: BorderRadius.vertical(
        top: Radius.circular(AppRadius.sheet),
      ),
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
                      color: AppColors.lineStrong,
                      borderRadius: BorderRadius.circular(99),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 18, 20, 8),
                  child: Text(
                    title,
                    style: const TextStyle(
                      fontFamily: AppTheme.displayFont,
                      fontFeatures: AppTheme.lining,
                      fontWeight: FontWeight.w600,
                      fontSize: 22,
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
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 20,
                          ),
                          title: Text(
                            option,
                            style: const TextStyle(fontWeight: FontWeight.w500),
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

  static const _done = AppColors.success;
  static const _current = AppColors.primary;
  static const _idle = AppColors.lineStrong;
  static const _skip = AppColors.danger;

  IconData _iconFor(int index) {
    final type = index < types.length ? types[index].toUpperCase() : '';
    final label = labels[index].toLowerCase();
    if (type == 'INTAKE' || label.contains('service entry')) {
      return NexIcons.buildRounded;
    }
    if (type == 'ASSIGN' || label.contains('assign')) {
      return NexIcons.personRounded;
    }
    if (type == 'WORK' || label.contains('repair')) {
      return NexIcons.settingsRounded;
    }
    if (type == 'QC' || label.contains('quality')) {
      return NexIcons.verifiedUserRounded;
    }
    if (type == 'RACK' || label.contains('rack')) {
      return NexIcons.inventory2Rounded;
    }
    if (type == 'DELIVERY' ||
        label.contains('collect') ||
        label.contains('bill')) {
      return NexIcons.receiptLongRounded;
    }
    return NexIcons.circle;
  }

  @override
  Widget build(BuildContext context) {
    if (labels.isEmpty) return const SizedBox.shrink();
    final currentLabel = labels[view.clamp(0, labels.length - 1)];
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(10, 16, 10, 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(AppRadius.card),
        boxShadow: AppShadows.card,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(6, 0, 6, 12),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    currentLabel,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.3,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                NexPill('Step ${view + 1} of ${labels.length}'),
              ],
            ),
          ),
          LayoutBuilder(
            builder: (context, constraints) {
              final minWidth = labels.length * 53.0;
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
    final leftOn =
        index > 0 &&
        !skipped(index - 1) &&
        (index - 1) < reached &&
        reachedHere;
    final rightOn = index < labels.length - 1 && !isSkipped && index < reached;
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
      borderRadius: BorderRadius.circular(14),
      child: Column(
        children: [
          SizedBox(
            height: 42,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Row(
                  children: [
                    Expanded(child: Container(height: 2, color: leftColor)),
                    const SizedBox(width: 34),
                    Expanded(child: Container(height: 2, color: rightColor)),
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
                                : AppColors.fill,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: color,
                              width: current || done || isSkipped ? 0 : 1.4,
                            ),
                          ),
                          child: Icon(
                            isSkipped ? NexIcons.closeRounded : _iconFor(index),
                            size: 16,
                            color: current || done || isSkipped
                                ? Colors.white
                                : AppColors.hint,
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
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: Colors.white,
                                width: 1.4,
                              ),
                            ),
                            child: Center(
                              child: isSkipped
                                  ? const Icon(
                                      NexIcons.close,
                                      size: 8,
                                      color: Colors.white,
                                    )
                                  : done
                                  ? const Icon(
                                      NexIcons.check,
                                      size: 9,
                                      color: Colors.white,
                                    )
                                  : Text(
                                      '${index + 1}',
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 8,
                                        fontWeight: FontWeight.w700,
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
              fontSize: labels.length > 5 ? 10 : 11,
              height: 1.15,
              fontWeight: current ? FontWeight.w700 : FontWeight.w500,
              color: isSkipped
                  ? _skip
                  : current
                  ? _current
                  : done
                  ? _done
                  : AppColors.hint,
            ),
          ),
        ],
      ),
    );
  }
}
