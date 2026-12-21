import 'package:flutter/material.dart';

import '../config/app_theme.dart';

enum KartTone { neutral, brand, success, warning, danger, info }

Color kartToneForeground(KartTone tone) => switch (tone) {
  KartTone.brand => KartColors.primary,
  KartTone.success => KartColors.success,
  KartTone.warning => KartColors.warning,
  KartTone.danger => KartColors.danger,
  KartTone.info => KartColors.info,
  KartTone.neutral => KartColors.inkSoft,
};

Color kartToneBackground(KartTone tone) => switch (tone) {
  KartTone.brand => KartColors.primarySoft,
  KartTone.success => KartColors.successSoft,
  KartTone.warning => KartColors.warningSoft,
  KartTone.danger => KartColors.dangerSoft,
  KartTone.info => KartColors.infoSoft,
  KartTone.neutral => KartColors.subtle,
};

/// Minimal floating toast notification backed by ScaffoldMessenger.
abstract final class KartToast {
  static void show(
    BuildContext context,
    String message, {
    KartTone tone = KartTone.neutral,
    Duration duration = const Duration(seconds: 3),
    String? actionLabel,
    VoidCallback? onAction,
  }) {
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) return;

    final icon = switch (tone) {
      KartTone.success => Icons.check_circle_rounded,
      KartTone.warning => Icons.warning_amber_rounded,
      KartTone.danger || KartTone.brand => Icons.error_outline_rounded,
      KartTone.info => Icons.info_outline_rounded,
      KartTone.neutral => null,
    };
    final accent = switch (tone) {
      KartTone.success => const Color(0xFF6CD9AD),
      KartTone.warning => const Color(0xFFFFCF70),
      KartTone.danger || KartTone.brand => const Color(0xFFFF8F82),
      KartTone.info => const Color(0xFF8CC4FF),
      KartTone.neutral => Colors.white,
    };

    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          duration: duration,
          backgroundColor: KartColors.ink,
          behavior: SnackBarBehavior.floating,
          content: Row(
            children: [
              if (icon != null) ...[
                Icon(icon, color: accent, size: 18),
                const SizedBox(width: 10),
              ],
              Expanded(
                child: Text(
                  message,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    height: 1.35,
                  ),
                ),
              ),
            ],
          ),
          action: actionLabel != null && onAction != null
              ? SnackBarAction(label: actionLabel, onPressed: onAction)
              : null,
        ),
      );
  }

  static void success(BuildContext context, String message) =>
      show(context, message, tone: KartTone.success);

  static void error(BuildContext context, String message) =>
      show(context, message, tone: KartTone.danger);

  static void info(BuildContext context, String message) =>
      show(context, message, tone: KartTone.info);
}

/// Clean flat surface card with generous rounding and optional tap target.
class KartCard extends StatelessWidget {
  const KartCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.margin = EdgeInsets.zero,
    this.onTap,
    this.color = KartColors.surface,
    this.borderColor = KartColors.line,
    this.radius = 14,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry margin;
  final VoidCallback? onTap;
  final Color color;
  final Color borderColor;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final borderRadius = BorderRadius.circular(radius);
    return Padding(
      padding: margin,
      child: Material(
        color: color,
        shape: RoundedRectangleBorder(
          borderRadius: borderRadius,
          side: borderColor == Colors.transparent
              ? BorderSide.none
              : BorderSide(color: borderColor, width: 1),
        ),
        clipBehavior: Clip.antiAlias,
        child: onTap == null
            ? Padding(padding: padding, child: child)
            : InkWell(
                onTap: onTap,
                borderRadius: borderRadius,
                child: Padding(padding: padding, child: child),
              ),
      ),
    );
  }
}

/// Compact semantic badge pairing status text with an optional leading icon.
class KartOrderHeading extends StatelessWidget {
  const KartOrderHeading({
    super.key,
    required this.reference,
    required this.status,
  });
  final String reference;
  final Widget status;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: double.infinity,
    child: Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 10,
      runSpacing: 8,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.receipt_long_outlined,
              size: 19,
              color: KartColors.primaryDark,
            ),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                reference,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -.25,
                  color: KartColors.ink,
                ),
              ),
            ),
          ],
        ),
        status,
      ],
    ),
  );
}

class KartStatusBadge extends StatelessWidget {
  const KartStatusBadge({
    super.key,
    required this.label,
    this.tone = KartTone.neutral,
    this.icon,
    this.semanticLabel,
  });

  final String label;
  final KartTone tone;
  final IconData? icon;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final fg = kartToneForeground(tone);
    final bg = kartToneBackground(tone);
    return Semantics(
      label: semanticLabel ?? label,
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4.5),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(7),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 13, color: fg),
              const SizedBox(width: 4),
            ],
            Flexible(
              child: Text(
                label,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: fg,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.1,
                  height: 1.15,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Subtle inline callout banner for notices, validation, and guidance.
class KartBanner extends StatelessWidget {
  const KartBanner({
    super.key,
    required this.message,
    this.tone = KartTone.neutral,
    this.icon,
    this.title,
  });

  final String message;
  final KartTone tone;
  final IconData? icon;
  final String? title;

  @override
  Widget build(BuildContext context) {
    final fg = kartToneForeground(tone);
    final bg = kartToneBackground(tone);
    final leadingIcon =
        icon ??
        switch (tone) {
          KartTone.success => Icons.check_circle_outline_rounded,
          KartTone.warning => Icons.info_outline_rounded,
          KartTone.danger || KartTone.brand => Icons.error_outline_rounded,
          KartTone.info => Icons.info_outline_rounded,
          KartTone.neutral => Icons.info_outline_rounded,
        };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(KartRadii.md),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(leadingIcon, size: 18, color: fg),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (title != null) ...[
                  Text(
                    title!,
                    style: TextStyle(
                      color: fg,
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 2),
                ],
                Text(
                  message,
                  semanticsLabel: message,
                  style: TextStyle(
                    color: tone == KartTone.neutral ? KartColors.muted : fg,
                    fontSize: 12.5,
                    height: 1.4,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Consistent section header with optional trailing text/icon action.
class KartSectionHeader extends StatelessWidget {
  const KartSectionHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.actionLabel,
    this.onAction,
  });

  final String title;
  final String? subtitle;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 21,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.35,
                  color: KartColors.ink,
                ),
              ),
              if (subtitle != null) ...[
                const SizedBox(height: 2),
                Text(
                  subtitle!,
                  style: const TextStyle(
                    fontSize: 12.5,
                    color: KartColors.muted,
                  ),
                ),
              ],
            ],
          ),
        ),
        if (onAction != null && actionLabel != null)
          TextButton(
            onPressed: onAction,
            style: TextButton.styleFrom(
              foregroundColor: KartColors.primaryDark,
              minimumSize: const Size(0, 48),
              padding: const EdgeInsets.symmetric(horizontal: 10),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  actionLabel!,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(width: 2),
                const Icon(Icons.chevron_right_rounded, size: 18),
              ],
            ),
          ),
      ],
    );
  }
}

/// Compact operational header card for Supplier and Admin desks.
class KartHeroCard extends StatelessWidget {
  const KartHeroCard({
    super.key,
    required this.title,
    required this.subtitle,
    this.eyebrow,
    this.icon,
  });

  final String title;
  final String subtitle;
  final String? eyebrow;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: KartColors.surface,
        borderRadius: BorderRadius.circular(KartRadii.lg),
        border: Border.all(color: KartColors.line, width: 1),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (icon != null) ...[
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: KartColors.primarySoft,
                shape: BoxShape.circle,
              ),
              child: Icon(icon, size: 22, color: KartColors.primaryDark),
            ),
            const SizedBox(width: 14),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (eyebrow != null) ...[
                  Text(
                    eyebrow!.toUpperCase(),
                    style: const TextStyle(
                      color: KartColors.primary,
                      fontSize: 10.5,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.8,
                    ),
                  ),
                  const SizedBox(height: 3),
                ],
                Text(
                  title,
                  style: const TextStyle(
                    color: KartColors.ink,
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.3,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  subtitle,
                  style: const TextStyle(
                    color: KartColors.muted,
                    fontSize: 13,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Unified empty, error, offline, and session-expired state container.
class KartStateView extends StatelessWidget {
  const KartStateView({
    super.key,
    required this.icon,
    required this.message,
    this.title,
    this.actionLabel,
    this.actionIcon,
    this.onAction,
    this.semanticLabel,
    this.tone = KartTone.neutral,
  });

  final IconData icon;
  final String message;
  final String? title;
  final String? actionLabel;
  final IconData? actionIcon;
  final VoidCallback? onAction;
  final String? semanticLabel;
  final KartTone tone;

  @override
  Widget build(BuildContext context) {
    final fg = tone == KartTone.neutral
        ? KartColors.muted
        : kartToneForeground(tone);
    final bg = tone == KartTone.neutral
        ? KartColors.subtle
        : kartToneBackground(tone);

    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 60,
              height: 60,
              decoration: BoxDecoration(color: bg, shape: BoxShape.circle),
              child: Icon(
                icon,
                size: 28,
                color: fg,
                semanticLabel: semanticLabel,
              ),
            ),
            const SizedBox(height: 16),
            if (title != null) ...[
              Text(
                title!,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.3,
                  color: KartColors.ink,
                ),
              ),
              const SizedBox(height: 6),
            ],
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: KartColors.muted,
                fontSize: 14,
                height: 1.45,
              ),
            ),
            if (actionLabel != null && onAction != null) ...[
              const SizedBox(height: 20),
              FilledButton.tonalIcon(
                onPressed: onAction,
                style: FilledButton.styleFrom(
                  backgroundColor: KartColors.subtle,
                  foregroundColor: KartColors.ink,
                  minimumSize: const Size(128, 46),
                ),
                icon: Icon(actionIcon ?? Icons.refresh_rounded, size: 18),
                label: Text(actionLabel!),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Accessible pill quantity control with >= 40dp touch target.
class KartQuantityStepper extends StatelessWidget {
  const KartQuantityStepper({
    super.key,
    required this.quantity,
    required this.canIncrease,
    required this.enabled,
    required this.onChanged,
  });

  final int quantity;
  final bool canIncrease;
  final bool enabled;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) => Container(
    height: 48,
    decoration: BoxDecoration(
      color: KartColors.surface,
      border: Border.all(color: KartColors.line),
      borderRadius: BorderRadius.circular(KartRadii.md),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          tooltip: 'Decrease quantity',
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
          onPressed: enabled && quantity > 1
              ? () => onChanged(quantity - 1)
              : null,
          icon: const Icon(Icons.remove_rounded, size: 18),
        ),
        ConstrainedBox(
          constraints: const BoxConstraints(minWidth: 22),
          child: Text(
            '$quantity',
            textAlign: TextAlign.center,
            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
          ),
        ),
        IconButton(
          tooltip: 'Increase quantity',
          style: IconButton.styleFrom(
            foregroundColor: KartColors.primaryDark,
            backgroundColor: KartColors.primarySoft,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(9),
            ),
          ),
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
          onPressed: enabled && canIncrease
              ? () => onChanged(quantity + 1)
              : null,
          icon: const Icon(Icons.add_rounded, size: 18),
        ),
      ],
    ),
  );
}

class KartDrawerItem {
  const KartDrawerItem({
    required this.icon,
    required this.label,
    required this.onTap,
    this.subtitle,
    this.selected = false,
  });

  final IconData icon;
  final String label;
  final String? subtitle;
  final bool selected;
  final VoidCallback onTap;
}

class KartDrawerSection {
  const KartDrawerSection({this.heading, required this.items});

  final String? heading;
  final List<KartDrawerItem> items;
}

/// Clean, structured navigation drawer shared across Staff, Supplier, and Admin.
class KartDrawer extends StatelessWidget {
  const KartDrawer({
    super.key,
    required this.workspaceLabel,
    required this.sections,
    this.title = 'CampusKart',
    this.subtitle = 'K. K. Wagh College',
    this.footer,
  });

  final String title;
  final String subtitle;
  final String workspaceLabel;
  final List<KartDrawerSection> sections;
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    return Drawer(
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 16),
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: KartColors.primary,
                      borderRadius: BorderRadius.circular(KartRadii.md),
                    ),
                    child: Image.asset(
                      'assets/images/White Shopping Cart Icon.png',
                      fit: BoxFit.contain,
                      semanticLabel: 'CampusKart logo',
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.35,
                            color: KartColors.ink,
                          ),
                        ),
                        Text(
                          subtitle,
                          style: const TextStyle(
                            fontSize: 12,
                            color: KartColors.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
              child: Align(
                alignment: Alignment.centerLeft,
                child: KartStatusBadge(
                  label: workspaceLabel,
                  tone: KartTone.neutral,
                ),
              ),
            ),
            const Divider(),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 12,
                ),
                children: [
                  for (var s = 0; s < sections.length; s++) ...[
                    if (s > 0) ...[
                      const SizedBox(height: 8),
                      const Divider(indent: 8, endIndent: 8),
                      const SizedBox(height: 12),
                    ],
                    if (sections[s].heading != null)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(12, 0, 12, 6),
                        child: Text(
                          sections[s].heading!.toUpperCase(),
                          style: const TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.7,
                            color: KartColors.muted,
                          ),
                        ),
                      ),
                    for (final item in sections[s].items)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 2),
                        child: Material(
                          color: item.selected
                              ? KartColors.primarySoft
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(KartRadii.pill),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(KartRadii.pill),
                            onTap: item.onTap,
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 11,
                              ),
                              child: Row(
                                children: [
                                  Icon(
                                    item.icon,
                                    size: 20,
                                    color: item.selected
                                        ? KartColors.primary
                                        : KartColors.inkSoft,
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          item.label,
                                          style: TextStyle(
                                            fontSize: 14,
                                            fontWeight: item.selected
                                                ? FontWeight.w800
                                                : FontWeight.w600,
                                            color: item.selected
                                                ? KartColors.primaryDark
                                                : KartColors.ink,
                                          ),
                                        ),
                                        if (item.subtitle != null)
                                          Text(
                                            item.subtitle!,
                                            style: const TextStyle(
                                              fontSize: 11.5,
                                              color: KartColors.muted,
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ],
              ),
            ),
            if (footer != null) ...[
              const Divider(),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                child: footer!,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Consistent key-value line used inside summary and detail cards.
class KartInfoRow extends StatelessWidget {
  const KartInfoRow({
    super.key,
    required this.label,
    required this.value,
    this.bold = false,
  });

  final String label;
  final String value;
  final bool bold;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisAlignment: MainAxisAlignment.spaceBetween,
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Expanded(
        child: Text(
          label,
          style: TextStyle(
            color: bold ? KartColors.ink : KartColors.muted,
            fontSize: bold ? 15 : 13.5,
            fontWeight: bold ? FontWeight.w800 : FontWeight.w500,
          ),
        ),
      ),
      const SizedBox(width: 12),
      Flexible(
        child: Text(
          value,
          textAlign: TextAlign.end,
          style: TextStyle(
            color: KartColors.ink,
            fontSize: bold ? 17 : 14,
            fontWeight: bold ? FontWeight.w800 : FontWeight.w600,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ),
    ],
  );
}

/// Docked bottom action bar with hairline top border.
class KartBottomDock extends StatelessWidget {
  const KartBottomDock({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.fromLTRB(16, 12, 16, 14),
  });

  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: KartColors.surface,
        border: Border(top: BorderSide(color: KartColors.line, width: 0.75)),
      ),
      child: SafeArea(
        child: Padding(padding: padding, child: child),
      ),
    );
  }
}

/// Circular soft-tinted app-bar icon button (minimal iOS/Android commerce feel).
class KartIconCircleButton extends StatelessWidget {
  const KartIconCircleButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.background = KartColors.subtle,
    this.foreground = KartColors.ink,
    this.size = 40,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;
  final Color background;
  final Color foreground;
  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: IconButton(
        tooltip: tooltip,
        onPressed: onPressed,
        padding: EdgeInsets.zero,
        style: IconButton.styleFrom(
          backgroundColor: background,
          foregroundColor: foreground,
          shape: const CircleBorder(),
        ),
        icon: Icon(icon, size: 20),
      ),
    );
  }
}
