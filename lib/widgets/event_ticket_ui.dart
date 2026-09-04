import 'package:flutter/material.dart';
import 'package:house_of_talent/main.dart';
import 'package:house_of_talent/models/org_event_model.dart';
import 'package:house_of_talent/screens/events/user_org_event_detail_screen.dart';
import 'dart:convert';

import 'package:house_of_talent/utils/event_ticket_qr_crypto.dart';
import 'package:house_of_talent/utils/org_event_seat_utils.dart';
import 'package:house_of_talent/utils/user_org_event_display.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:house_of_talent/utils/app_messenger.dart';

const _cardSurface = Color(0xFF1A1A1A);
const _cardBorder = Color(0xFF3A3A3A);
const _muted = Color(0xFF9A9A9A);

/// Compact stub in My Tickets list.
class EventTicketListCard extends StatelessWidget {
  final String title;
  final String venue;
  final String dateLabel;
  final int ticketCount;
  final String? bannerUrl;
  final VoidCallback onTap;
  final VoidCallback onBannerTap;

  const EventTicketListCard({
    super.key,
    required this.title,
    required this.venue,
    required this.dateLabel,
    required this.ticketCount,
    this.bannerUrl,
    required this.onTap,
    required this.onBannerTap,
  });

  @override
  Widget build(BuildContext context) {
    final hasBanner = (bannerUrl ?? '').trim().isNotEmpty;

    return AspectRatio(
      aspectRatio: 21 / 9,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(18),
          child: Ink(
            decoration: BoxDecoration(
              color: _cardSurface,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: _cardBorder),
              boxShadow: [
                BoxShadow(
                  color: AppColors.notice.withValues(alpha: 0.08),
                  blurRadius: 16,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(17),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  InkWell(
                    onTap: onBannerTap,
                    child: _TicketListBannerThumb(
                      bannerUrl: hasBanner ? bannerUrl : null,
                    ),
                  ),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color:
                                      AppColors.notice.withValues(alpha: 0.18),
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(
                                    color: AppColors.notice
                                        .withValues(alpha: 0.45),
                                  ),
                                ),
                                child: const Text(
                                  'BOOKED',
                                  style: TextStyle(
                                    color: AppColors.notice,
                                    fontSize: 10,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 0.8,
                                  ),
                                ),
                              ),
                              const Spacer(),
                              Icon(
                                Icons.confirmation_number_rounded,
                                size: 18,
                                color: AppColors.notice.withValues(alpha: 0.9),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(
                            title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              height: 1.2,
                            ),
                          ),
                          const SizedBox(height: 6),
                          _metaRow(Icons.location_on_outlined, venue),
                          const SizedBox(height: 4),
                          _metaRow(Icons.calendar_today_outlined, dateLabel),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              Text(
                                '$ticketCount ticket${ticketCount == 1 ? '' : 's'}',
                                style: const TextStyle(
                                  color: Colors.white70,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const Spacer(),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 5,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.notice,
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: const Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      'View',
                                      style: TextStyle(
                                        color: Colors.white,
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    SizedBox(width: 2),
                                    Icon(
                                      Icons.arrow_forward_ios_rounded,
                                      size: 10,
                                      color: Colors.white,
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _metaRow(IconData icon, String text) {
    return Row(
      children: [
        Icon(icon, size: 13, color: _muted),
        const SizedBox(width: 4),
        Expanded(
          child: Text(
            text.isEmpty ? '—' : text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: _muted, fontSize: 11),
          ),
        ),
      ],
    );
  }
}

class _TicketListBannerThumb extends StatelessWidget {
  final String? bannerUrl;

  const _TicketListBannerThumb({this.bannerUrl});

  @override
  Widget build(BuildContext context) {
    final hasBanner = (bannerUrl ?? '').trim().isNotEmpty;

    return ClipRect(
      child: RotatedBox(
        quarterTurns: 3,
        child: hasBanner
            ? Image.network(
                bannerUrl!,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => _fallback(),
              )
            : _fallback(),
      ),
    );
  }

  Widget _fallback() {
    return ColoredBox(
      color: AppColors.brandBlue.withValues(alpha: 0.35),
      child: RotatedBox(
        quarterTurns: -1,
        child: const Center(
          child: Icon(
            Icons.event_rounded,
            color: Colors.white38,
            size: 32,
          ),
        ),
      ),
    );
  }
}

/// QR map: `seat_number` and `tier` are always lists (single seat → one element each).
Map<String, dynamic> buildEventTicketQrMap({
  required dynamic eventId,
  required String? eventDate,
  required List<Ticket> tickets,
}) {
  final sorted = [...tickets]
    ..sort((a, b) => (a.seatNumber ?? 0).compareTo(b.seatNumber ?? 0));
  final booked = sorted.where((t) => t.seatNumber != null).toList();
  if (booked.isEmpty) {
    throw ArgumentError('Tickets must have seat_number for QR');
  }

  final parsedEventId = parseOrgEventId(eventId) ?? eventId;
  final date = (eventDate ?? '').trim();
  final seatNumbers = booked.map((t) => t.seatNumber!).toList();
  final tiers = booked.map((t) => (t.tierName ?? '').trim()).toList();

  final map = <String, dynamic>{
    'event_id': parsedEventId,
    'event_date': date.isEmpty ? '' : normalizeEventDateKey(date),
    'seat_number': seatNumbers,
  };
  if (tiers.any((t) => t.isNotEmpty)) {
    map['tier'] = tiers;
  }
  return map;
}

String buildEventTicketQrPayload({
  required dynamic eventId,
  required String? eventDate,
  required List<Ticket> tickets,
}) {
  return EventTicketQrCrypto.encryptJson(
    jsonEncode(
      buildEventTicketQrMap(
        eventId: eventId,
        eventDate: eventDate,
        tickets: tickets,
      ),
    ),
  );
}

/// Full pass shown on ticket detail — gate / admit style.
class EventTicketPassCard extends StatefulWidget {
  final String title;
  final String venue;
  final String? eventId;
  final String? eventDate;
  final List<Ticket> tickets;

  const EventTicketPassCard({
    super.key,
    required this.title,
    required this.venue,
    this.eventId,
    required this.eventDate,
    required this.tickets,
  });

  @override
  State<EventTicketPassCard> createState() => _EventTicketPassCardState();
}

class _EventTicketPassCardState extends State<EventTicketPassCard> {
  bool _showAll = false;

  @override
  Widget build(BuildContext context) {
    final sorted = [...widget.tickets]
      ..sort((a, b) => (a.seatNumber ?? 0).compareTo(b.seatNumber ?? 0));
    final resolvedEventId = widget.eventId ?? sorted.first.eventId;
    final resolvedDate = widget.eventDate ?? sorted.first.eventDate;
    final dateLabel = _formatDate(resolvedDate);
    final booked = sorted.where((t) => t.seatNumber != null).toList();

    final allSeatsQrPayload = booked.isEmpty
        ? null
        : buildEventTicketQrPayload(
            eventId: resolvedEventId,
            eventDate: resolvedDate,
            tickets: booked,
          );

    final seatsWithQr = booked
        .map(
          (t) => (
            ticket: t,
            qrPayload: buildEventTicketQrPayload(
              eventId: resolvedEventId,
              eventDate: resolvedDate,
              tickets: [t],
            ),
          ),
        )
        .toList();

    final seatText =
        booked.map((t) => '${t.seatNumber} (${t.tierName ?? '—'})').join('\n');

    final width = MediaQuery.sizeOf(context).width;

    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: AppColors.brandBlue.withValues(alpha: 0.35),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(22),
        child: Column(
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 18),
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    AppColors.brandBlue,
                    Color(0xFF1A2570),
                    Color(0xFF141414),
                  ],
                ),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.title,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                            height: 1.15,
                          ),
                        ),
                        if (widget.venue.trim().isNotEmpty) ...[
                          const SizedBox(height: 8),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Icon(
                                Icons.location_on_rounded,
                                size: 16,
                                color: AppColors.notice,
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: InkWell(
                                  onTap: () async {
                                    final uri = Uri.parse(
                                      'https://www.google.com/maps/search/?api=1&query=${Uri.encodeComponent(widget.venue)}',
                                    );
                                    if (await canLaunchUrl(uri)) {
                                      await launchUrl(uri,
                                          mode: LaunchMode.externalApplication);
                                    }
                                  },
                                  child: Text(
                                    widget.venue,
                                    style: const TextStyle(
                                      decoration: TextDecoration.underline,
                                      color: Colors.white70,
                                      fontSize: 13,
                                      height: 1.35,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        const Icon(
                          Icons.verified_rounded,
                          color: AppColors.notice,
                          size: 22,
                        ),
                        Align(
                          alignment: Alignment.centerRight,
                          child: TextButton(
                            onPressed: booked.length < 2
                                ? null
                                : () => setState(() => _showAll = !_showAll),
                            child: Text(
                              booked.length < 2
                                  ? ''
                                  : _showAll
                                      ? 'One at a time'
                                      : 'Show all',
                              style: TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w700,
                                fontSize: 13,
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
            const _TicketPerforation(),
            Container(
              width: double.infinity,
              color: const Color(0xFFF5F5F5),
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 20),
              child: Column(
                spacing: 4,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: _passField('SHOW DATE', dateLabel),
                      ),
                      _passField('TICKETS', '${sorted.length}'),
                    ],
                  ),
                  if (booked.isEmpty) ...[
                    const SizedBox(height: 12),
                    Text(
                      'No seat QR available',
                      style: TextStyle(
                        color: Colors.black.withValues(alpha: 0.5),
                        fontSize: 13,
                      ),
                    ),
                  ] else ...[
                    const SizedBox(height: 6),
                    if (_showAll) ...[
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                _passField(
                                  'SEAT${booked.length > 1 ? 'S' : ''}',
                                  seatText,
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 14),
                          if (allSeatsQrPayload != null)
                            EventTicketQrCode(
                              data: allSeatsQrPayload,
                              size: width * 0.4,
                            ),
                        ],
                      ),
                    ] else ...[
                      _EventSeatQrPager(seats: seatsWithQr),
                    ],
                  ],

                  // const SizedBox(height: 12),
                  // Align(
                  //   alignment: Alignment.centerLeft,
                  //   child: Text(
                  //     'Ref: ${ticketIds.join(', ')}',
                  //     style: TextStyle(
                  //       color: Colors.black.withValues(alpha: 0.45),
                  //       fontSize: 10,
                  //     ),
                  //   ),
                  // ),

                  // const SizedBox(height: 14),
                  // Container(
                  //   width: double.infinity,
                  //   padding: const EdgeInsets.symmetric(vertical: 10),
                  //   decoration: BoxDecoration(
                  //     color: AppColors.notice.withValues(alpha: 0.12),
                  //     borderRadius: BorderRadius.circular(10),
                  //     border: Border.all(
                  //       color: AppColors.notice.withValues(alpha: 0.35),
                  //     ),
                  //   ),
                  //   child: const Text(
                  //     'Present this ticket at the venue entrance',
                  //     textAlign: TextAlign.center,
                  //     style: TextStyle(
                  //       color: Color(0xFF5A3A1A),
                  //       fontSize: 11,
                  //       fontWeight: FontWeight.w600,
                  //     ),
                  //   ),
                  // ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _passField(String label, String value) {
    return EventTicketPassField(label: label, value: value);
  }

  String _formatDate(String? raw) {
    if (raw == null || raw.trim().isEmpty) return '—';
    return formatEventDateChipLabel(raw);
  }
}

class EventTicketPassField extends StatelessWidget {
  final String label;
  final String value;

  const EventTicketPassField({
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            color: Colors.black.withValues(alpha: 0.45),
            fontSize: 10,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.8,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: const TextStyle(
            color: Color(0xFF1A1A1A),
            fontSize: 16,
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    );
  }
}

/// One QR per page — swipe horizontally for the next seat (avoids mis-scan).
class _EventSeatQrPager extends StatefulWidget {
  final List<({Ticket ticket, String qrPayload})> seats;

  const _EventSeatQrPager({required this.seats});

  @override
  State<_EventSeatQrPager> createState() => _EventSeatQrPagerState();
}

class _EventSeatQrPagerState extends State<_EventSeatQrPager> {
  late final PageController _pageController;
  int _index = 0;

  @override
  void initState() {
    super.initState();
    _pageController = PageController();
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _goTo(int page) {
    if (page < 0 || page >= widget.seats.length) return;
    _pageController.animateToPage(
      page,
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    final count = widget.seats.length;
    final width = MediaQuery.sizeOf(context).width;
    final qrSize = (width - 72).clamp(200.0, 280.0);

    return Column(
      spacing: 2,
      children: [
        // Text(
        //   count > 1
        //       ? 'ONE QR ON SCREEN — SWIPE FOR NEXT SEAT'
        //       : 'PRESENT THIS QR AT THE GATE',
        //   textAlign: TextAlign.center,
        //   style: TextStyle(
        //     color: Colors.black.withValues(alpha: 0.45),
        //     fontSize: 10,
        //     fontWeight: FontWeight.w700,
        //     letterSpacing: 0.8,
        //   ),
        // ),
        // const SizedBox(height: 12),
        SizedBox(
          height: qrSize + 72,
          child: PageView.builder(
            controller: _pageController,
            itemCount: count,
            onPageChanged: (i) => setState(() => _index = i),
            itemBuilder: (context, index) {
              final entry = widget.seats[index];
              return _EventSeatQrPage(
                seatNumber: entry.ticket.seatNumber!,
                tierName: entry.ticket.tierName,
                qrPayload: entry.qrPayload,
                qrSize: qrSize,
              );
            },
          ),
        ),

        Text(
          formatTicketBookedTimeLabel(
            widget.seats[_index].ticket.bookedTime,
          ),
          style: const TextStyle(
            color: Color(0xFF1A1A1A),
            fontSize: 14,
            fontWeight: FontWeight.w800,
          ),
        ),

        if (count > 1) ...[
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              IconButton(
                onPressed: _index > 0 ? () => _goTo(_index - 1) : null,
                icon: const Icon(Icons.chevron_left_rounded),
                color: const Color(0xFF1A1A1A),
              ),
              Text(
                '${_index + 1} of $count',
                style: const TextStyle(
                  color: Color(0xFF1A1A1A),
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
              IconButton(
                onPressed: _index < count - 1 ? () => _goTo(_index + 1) : null,
                icon: const Icon(Icons.chevron_right_rounded),
                color: const Color(0xFF1A1A1A),
              ),
            ],
          ),
          CarouselIndicator(
            count: count,
            currentIndex: _index,
            onTap: (i) => _goTo(i),
          )
        ],
      ],
    );
  }
}

class CarouselIndicator extends StatelessWidget {
  final int count;
  final int currentIndex;
  final void Function(int) onTap;

  const CarouselIndicator({
    super.key,
    required this.count,
    required this.currentIndex,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 12,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: List.generate(count, (i) {
          final active = i == currentIndex;

          return GestureDetector(
            onTap: () => onTap(i),
            behavior: HitTestBehavior.opaque,
            child: Container(
              color: const Color(0xFFF5F5F5),
              height: 12,
              alignment: Alignment.center,
              // padding: const EdgeInsets.symmetric(horizontal: 3),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                margin: const EdgeInsets.symmetric(horizontal: 3),
                width: active ? 12 : 6,
                height: active ? 12 : 6,
                decoration: BoxDecoration(
                  color: active
                      ? AppColors.brandBlue
                      : Colors.black.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(20),
                ),
              ),
            ),
          );
        }),
      ),
    );
  }
}

class _EventSeatQrPage extends StatelessWidget {
  final int seatNumber;
  final String? tierName;
  final String qrPayload;
  final double qrSize;

  const _EventSeatQrPage({
    required this.seatNumber,
    required this.tierName,
    required this.qrPayload,
    required this.qrSize,
  });

  @override
  Widget build(BuildContext context) {
    final tier = (tierName ?? '').trim();
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            'SEAT $seatNumber',
            style: const TextStyle(
              color: Color(0xFF1A1A1A),
              fontSize: 18,
              fontWeight: FontWeight.w800,
            ),
          ),
          if (tier.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              tier,
              style: TextStyle(
                color: Colors.black.withValues(alpha: 0.55),
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
          const SizedBox(height: 12),
          EventTicketQrCode(data: qrPayload, size: qrSize),
        ],
      ),
    );
  }
}

class _TicketPerforation extends StatelessWidget {
  const _TicketPerforation();

  @override
  Widget build(BuildContext context) {
    return Container(
      // height: 24,
      color: const Color(0xFFF5F5F5),
      child: Stack(
        alignment: Alignment.center,
        children: [
          CustomPaint(
            size: const Size(double.infinity, 24),
            painter: _DashedLinePainter(),
          ),
          Positioned(
            left: -12,
            child: _notch(context, AppColors.primary),
          ),
          Positioned(
            right: -12,
            child: _notch(context, AppColors.primary),
          ),
        ],
      ),
    );
  }

  Widget _notch(BuildContext context, Color color) {
    return Container(
      width: 24,
      height: 24,
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
    );
  }
}

class _DashedLinePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color.fromARGB(255, 18, 18, 18)
      ..strokeWidth = 1.2;
    const dash = 6.0;
    const gap = 5.0;
    double x = 16;
    final y = size.height / 2;
    while (x < size.width - 16) {
      canvas.drawLine(Offset(x, y), Offset(x + dash, y), paint);
      x += dash + gap;
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class EventTicketQrCode extends StatelessWidget {
  final String data;
  final double size;

  /// Called after a successful decrypt (e.g. gate validation).
  final void Function(Map<String, dynamic> decoded)? onDecoded;

  const EventTicketQrCode({
    super.key,
    required this.data,
    this.size = 96,
    this.onDecoded,
  });

  /// Same flow as scanner: base64 from QR → JSON + map (prints to console).
  static void handleScannedPayload(String scannedBase64) {
    final trimmed = scannedBase64.trim();
    try {
      final json = EventTicketQrCrypto.decodeQrPayload(trimmed);
      final map = EventTicketQrCrypto.decryptToMap(trimmed);
      debugPrint(json);
      // debugPrint('$map');
    } catch (e) {
      debugPrint('Decrypt failed: $e');
    }
  }

  void _onTap(BuildContext context) {
    try {
      final json = EventTicketQrCrypto.decodeQrPayload(data);
      final map = EventTicketQrCrypto.decryptToMap(data);
      debugPrint(json);
      // debugPrint('$map');
      onDecoded?.call(map);
    } catch (e) {
      debugPrint('Decrypt failed: $e');
      if (context.mounted) {
        AppMessenger.showSnackBar(context, 
          const SnackBar(
            content: Text(
              'This ticket QR code is not valid. Please scan again.',
            ),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final inner = size - 12;
    return GestureDetector(
      onTap: () => _onTap(context),
      child: Container(
        width: size,
        height: size,
        padding: const EdgeInsets.all(6),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: const Color(0xFFE0E0E0)),
        ),
        child: QrImageView(
          data: data,
          version: QrVersions.auto,
          size: inner,
          backgroundColor: Colors.white,
          eyeStyle: const QrEyeStyle(
            eyeShape: QrEyeShape.square,
            color: Color(0xFF1A1A1A),
          ),
          dataModuleStyle: const QrDataModuleStyle(
            dataModuleShape: QrDataModuleShape.square,
            color: Color(0xFF1A1A1A),
          ),
        ),
      ),
    );
  }
}

/// Shimmer placeholder for ticket list loading.
class EventTicketListShimmer extends StatelessWidget {
  const EventTicketListShimmer({super.key});

  @override
  Widget build(BuildContext context) {
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      itemCount: 4,
      separatorBuilder: (_, __) => const SizedBox(height: 14),
      itemBuilder: (_, __) => Container(
        height: 104,
        decoration: BoxDecoration(
          color: const Color(0xFF242424),
          borderRadius: BorderRadius.circular(18),
        ),
      ),
    );
  }
}
