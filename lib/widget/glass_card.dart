import 'package:flutter/material.dart';

class GlassCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final double borderRadius;
  final double? width;
  final bool flat;

  const GlassCard({
    super.key,
    required this.child,
    this.padding,
    this.margin,
    this.borderRadius = 24,
    this.width,
    this.flat = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    return Padding(
      padding: margin ?? EdgeInsets.zero,
      child: Container(
        width: width,
        decoration: BoxDecoration(
          color: theme.colorScheme.surface,
          borderRadius: BorderRadius.circular(borderRadius),
          border: flat
              ? null
              : Border.all(
                  color: theme.colorScheme.outline.withValues(
                    alpha: isDark ? 0.8 : 0.7,
                  ),
                ),
          boxShadow: flat
              ? null
              : [
                  BoxShadow(
                    color: (isDark ? Colors.black : const Color(0xFF2E1F9E))
                        .withValues(alpha: isDark ? 0.35 : 0.07),
                    blurRadius: 28,
                    spreadRadius: -6,
                    offset: const Offset(0, 12),
                  ),
                ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(borderRadius),
          child: Padding(
            padding: padding ?? const EdgeInsets.all(16),
            child: child,
          ),
        ),
      ),
    );
  }
}
