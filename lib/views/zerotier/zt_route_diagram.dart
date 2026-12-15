import 'dart:math' as math;

import 'package:fl_clash/views/zerotier/zt_route_mode.dart';
import 'package:fl_clash/views/zerotier/zt_strings.dart';
import 'package:flutter/material.dart';

class ZtRouteDiagram extends StatefulWidget {
  final ZtRouteMode mode;
  final bool large;

  const ZtRouteDiagram({
    super.key,
    required this.mode,
    this.large = false,
  });

  @override
  State<ZtRouteDiagram> createState() => _ZtRouteDiagramState();
}

class _ZtRouteDiagramState extends State<ZtRouteDiagram>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2400),
    )..repeat();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final disableAnimations =
        MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    if (disableAnimations) {
      _controller
        ..stop()
        ..value = 0.35;
    } else if (!_controller.isAnimating) {
      _controller.repeat();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textDirection = Directionality.of(context);
    final height = widget.large ? 196.0 : 112.0;
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.hasBoundedWidth
            ? constraints.maxWidth
            : 280.0;
        return SizedBox(
          width: width,
          height: height,
          child: AnimatedBuilder(
            animation: _controller,
            builder: (context, child) {
              return CustomPaint(
                painter: ZtRouteDiagramPainter(
                  mode: widget.mode,
                  progress: _controller.value,
                  colorScheme: colorScheme,
                  textDirection: textDirection,
                  large: widget.large,
                ),
              );
            },
          ),
        );
      },
    );
  }
}

class ZtRouteDiagramPainter extends CustomPainter {
  final ZtRouteMode mode;
  final double progress;
  final ColorScheme colorScheme;
  final TextDirection textDirection;
  final bool large;

  const ZtRouteDiagramPainter({
    required this.mode,
    required this.progress,
    required this.colorScheme,
    required this.textDirection,
    required this.large,
  });

  static const Map<ZtDiagramNode, Offset> _normalizedCenters = {
    ZtDiagramNode.phone: Offset(0.12, 0.5),
    ZtDiagramNode.clash: Offset(0.43, 0.27),
    ZtDiagramNode.zerotier: Offset(0.43, 0.73),
    ZtDiagramNode.internet: Offset(0.87, 0.27),
    ZtDiagramNode.intranet: Offset(0.87, 0.73),
  };

  static const Map<ZtDiagramNode, String> _nodeLabels = {
    ZtDiagramNode.phone: ZtStrings.diagramNodePhone,
    ZtDiagramNode.clash: ZtStrings.diagramNodeClash,
    ZtDiagramNode.zerotier: ZtStrings.diagramNodeZeroTier,
    ZtDiagramNode.internet: ZtStrings.diagramNodeInternet,
    ZtDiagramNode.intranet: ZtStrings.diagramNodeIntranet,
  };

  Offset _centerOf(ZtDiagramNode node, Size size) {
    final normalized = _normalizedCenters[node]!;
    return Offset(normalized.dx * size.width, normalized.dy * size.height);
  }

  Color _accentOf(ZtDiagramNode node) {
    switch (node) {
      case ZtDiagramNode.clash:
        return colorScheme.primary;
      case ZtDiagramNode.zerotier:
        return colorScheme.tertiary;
      case ZtDiagramNode.phone:
      case ZtDiagramNode.internet:
      case ZtDiagramNode.intranet:
        return colorScheme.secondary;
    }
  }

  Color _linkColorOf(ZtDiagramLink link) {
    if (link.from == ZtDiagramNode.zerotier ||
        link.to == ZtDiagramNode.zerotier) {
      return colorScheme.tertiary;
    }
    return colorScheme.primary;
  }

  Path _buildLinkPath(Offset start, Offset end) {
    final dx = end.dx - start.dx;
    final dy = end.dy - start.dy;
    final path = Path()..moveTo(start.dx, start.dy);
    if (dx.abs() < 1) {
      final controlOffset = math.max(dy.abs() * 0.18, 12.0);
      path.cubicTo(
        start.dx - controlOffset,
        start.dy + dy * 0.35,
        end.dx + controlOffset,
        end.dy - dy * 0.35,
        end.dx,
        end.dy,
      );
      return path;
    }
    path.cubicTo(
      start.dx + dx * 0.45,
      start.dy,
      end.dx - dx * 0.45,
      end.dy,
      end.dx,
      end.dy,
    );
    return path;
  }

  void _drawDashedPath(
    Canvas canvas,
    Path path,
    Paint paint, {
    required double dash,
    required double gap,
  }) {
    for (final metric in path.computeMetrics()) {
      var distance = 0.0;
      while (distance < metric.length) {
        final next = math.min(distance + dash, metric.length);
        canvas.drawPath(metric.extractPath(distance, next), paint);
        distance += dash + gap;
      }
    }
  }

  void _drawAnimatedDots(
    Canvas canvas,
    Path path,
    Color color, {
    required double radius,
    required int dotCount,
  }) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;
    for (final metric in path.computeMetrics()) {
      if (metric.length <= 0) {
        continue;
      }
      for (var index = 0; index < dotCount; index++) {
        final fraction = (progress + index / dotCount) % 1.0;
        final tangent = metric.getTangentForOffset(metric.length * fraction);
        if (tangent == null) {
          continue;
        }
        canvas.drawCircle(tangent.position, radius, paint);
      }
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    final links = buildZtDiagramLinks(mode);
    final activeNodes = activeZtDiagramNodes(mode);
    final baseStrokeWidth = large ? 2.4 : 1.7;

    for (final link in links) {
      final path = _buildLinkPath(
        _centerOf(link.from, size),
        _centerOf(link.to, size),
      );
      if (link.kind == ZtDiagramLinkKind.inactive) {
        final inactivePaint = Paint()
          ..color = colorScheme.outline.withValues(alpha: 0.35)
          ..style = PaintingStyle.stroke
          ..strokeWidth = baseStrokeWidth * 0.75
          ..strokeCap = StrokeCap.round;
        _drawDashedPath(
          canvas,
          path,
          inactivePaint,
          dash: large ? 6 : 4,
          gap: large ? 5 : 4,
        );
        continue;
      }
      final color = _linkColorOf(link);
      final isSecondary = link.kind == ZtDiagramLinkKind.secondary;
      final glowPaint = Paint()
        ..color = color.withValues(alpha: isSecondary ? 0.08 : 0.14)
        ..style = PaintingStyle.stroke
        ..strokeWidth = baseStrokeWidth * 2.8
        ..strokeCap = StrokeCap.round;
      canvas.drawPath(path, glowPaint);
      final corePaint = Paint()
        ..color = color.withValues(alpha: isSecondary ? 0.55 : 0.85)
        ..style = PaintingStyle.stroke
        ..strokeWidth = baseStrokeWidth
        ..strokeCap = StrokeCap.round;
      if (link.dashed || isSecondary) {
        _drawDashedPath(
          canvas,
          path,
          corePaint,
          dash: large ? 7 : 5,
          gap: large ? 5 : 4,
        );
      } else {
        canvas.drawPath(path, corePaint);
      }
      _drawAnimatedDots(
        canvas,
        path,
        color,
        radius: large ? 3.2 : 2.4,
        dotCount: isSecondary ? 2 : 3,
      );
    }

    final fontSize = large ? 13.0 : (size.width < 250 ? 9.5 : 10.5);
    final horizontalPadding = large ? 10.0 : 7.0;
    final verticalPadding = large ? 6.0 : 4.0;
    final cornerRadius = large ? 11.0 : 8.0;
    for (final node in ZtDiagramNode.values) {
      final isActive = activeNodes.contains(node);
      final accent = _accentOf(node);
      final label = _nodeLabels[node]!;
      final textColor = isActive
          ? colorScheme.onSurface
          : colorScheme.onSurfaceVariant.withValues(alpha: 0.6);
      final textPainter = TextPainter(
        text: TextSpan(
          text: label,
          style: TextStyle(
            color: textColor,
            fontSize: fontSize,
            fontWeight: isActive ? FontWeight.w600 : FontWeight.w400,
          ),
        ),
        textDirection: textDirection,
        maxLines: 1,
        textScaler: TextScaler.noScaling,
      )..layout();
      final width = textPainter.width + horizontalPadding * 2;
      final height = textPainter.height + verticalPadding * 2;
      final rawCenter = _centerOf(node, size);
      final minX = width / 2 + 2;
      final maxX = math.max(minX, size.width - width / 2 - 2);
      final minY = height / 2 + 2;
      final maxY = math.max(minY, size.height - height / 2 - 2);
      final center = Offset(
        rawCenter.dx.clamp(minX, maxX).toDouble(),
        rawCenter.dy.clamp(minY, maxY).toDouble(),
      );
      final rect = Rect.fromCenter(
        center: center,
        width: width,
        height: height,
      );
      final rrect = RRect.fromRectAndRadius(
        rect,
        Radius.circular(cornerRadius),
      );
      final fillPaint = Paint()
        ..color = (isActive
            ? accent.withValues(alpha: 0.15)
            : colorScheme.surfaceContainerHighest.withValues(alpha: 0.55));
      final borderPaint = Paint()
        ..color = (isActive
            ? accent.withValues(alpha: 0.8)
            : colorScheme.outlineVariant)
        ..style = PaintingStyle.stroke
        ..strokeWidth = isActive ? 1.4 : 1;
      canvas.drawRRect(rrect, fillPaint);
      canvas.drawRRect(rrect, borderPaint);
      textPainter.paint(
        canvas,
        Offset(
          center.dx - textPainter.width / 2,
          center.dy - textPainter.height / 2,
        ),
      );
    }
  }

  @override
  bool shouldRepaint(covariant ZtRouteDiagramPainter oldDelegate) {
    return oldDelegate.mode != mode ||
        oldDelegate.progress != progress ||
        oldDelegate.large != large ||
        oldDelegate.textDirection != textDirection ||
        oldDelegate.colorScheme != colorScheme;
  }
}
