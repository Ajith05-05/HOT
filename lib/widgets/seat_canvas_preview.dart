import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:house_of_talent/models/org_event_model.dart';
import 'package:house_of_talent/utils/ticket_status_utils.dart';

const _seatTierColors = <Color>[
  Color(0xFFFF7A1A),
  Color(0xFF3B82F6),
  Color(0xFFEC4899),
  Color(0xFFEF4444),
  Color(0xFFA855F7),
  Color(0xFFF59E0B),
];

class SeatCanvasPreview extends StatelessWidget {
  final List<Ticket> seats;
  final double height;

  const SeatCanvasPreview({
    super.key,
    required this.seats,
    this.height = 280,
  });

  @override
  Widget build(BuildContext context) {
    final positioned = seats
        .where((s) => s.xPos != null && s.yPos != null)
        .toList(growable: false);
    if (positioned.isEmpty) {
      return const SizedBox.shrink();
    }

    double minX = positioned.first.xPos!;
    double maxX = positioned.first.xPos!;
    double minY = positioned.first.yPos!;
    double maxY = positioned.first.yPos!;
    for (final s in positioned) {
      minX = math.min(minX, s.xPos!);
      maxX = math.max(maxX, s.xPos!);
      minY = math.min(minY, s.yPos!);
      maxY = math.max(maxY, s.yPos!);
    }
    final contentW = (maxX - minX).abs().clamp(1.0, double.infinity);
    final contentH = (maxY - minY).abs().clamp(1.0, double.infinity);

    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: Container(
        height: height,
        color: const Color(0xFF171717),
        child: LayoutBuilder(
          builder: (context, c) {
            const pad = 12.0;
            final sx = (c.maxWidth - pad * 2) / contentW;
            final sy = (c.maxHeight - pad * 2) / contentH;
            final scale = math.min(sx, sy);
            final xOffset =
                (c.maxWidth - contentW * scale) / 2 - minX * scale;
            final yOffset =
                (c.maxHeight - contentH * scale) / 2 - minY * scale;

            return Stack(
              children: [
                for (final s in positioned)
                  Positioned(
                    left: xOffset + s.xPos! * scale,
                    top: yOffset + s.yPos! * scale,
                    child: Transform.rotate(
                      angle: (s.rotationDeg ?? 0) * math.pi / 180,
                      child: _SeatGlyph(ticket: s),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _SeatGlyph extends StatelessWidget {
  final Ticket ticket;

  const _SeatGlyph({required this.ticket});

  @override
  Widget build(BuildContext context) {
    final color = _seatColor(ticket);
    return Container(
      width: 11,
      height: 11,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: color.withValues(alpha: 0.18),
        border: Border.all(color: color, width: 1.4),
      ),
    );
  }

  Color _seatColor(Ticket t) {
    if (isTicketStatusBooked(t)) return const Color(0xFF5B5B5B);
    if (isTicketStatusBlocked(t)) return const Color(0xFF7A5A2A);
    final tier = (t.ticketTierIndex ?? 0) % _seatTierColors.length;
    return _seatTierColors[tier];
  }
}
