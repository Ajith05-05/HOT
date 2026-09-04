import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:house_of_talent/main.dart';
import 'package:house_of_talent/widgets/gradient_button.dart';
import 'package:house_of_talent/models/org_event_model.dart';
import 'package:house_of_talent/services/org_event_service.dart';
import 'package:house_of_talent/widgets/seat_canvas_preview.dart';
import 'package:house_of_talent/utils/app_messenger.dart';

class CurvedLayoutBuilderScreen extends StatefulWidget {
  const CurvedLayoutBuilderScreen({super.key});

  @override
  State<CurvedLayoutBuilderScreen> createState() =>
      _CurvedLayoutBuilderScreenState();
}

class _CurvedLayoutBuilderScreenState extends State<CurvedLayoutBuilderScreen> {
  final TextEditingController _eventIdController = TextEditingController();
  static const double _seatGapPx = 20;

  int _rows = 6;
  int _seatsPerRow = 18;
  double _radiusStart = 180;
  double _rowGap = 24;
  double _centerX = 500;
  double _centerY = 340;
  int _tierIndex = 1;
  late List<int> _rowSeatCounts;
  bool _isLoadingSavedLayout = false;
  String? _savedLayoutError;
  List<Ticket> _savedLayoutSeats = const <Ticket>[];

  @override
  void initState() {
    super.initState();
    _rowSeatCounts = List<int>.filled(_rows, _seatsPerRow);
  }

  List<Ticket> _buildSeats() {
    final out = <Ticket>[];
    var seatNumber = 1;
    for (var r = 0; r < _rows; r++) {
      final radius = _radiusStart + r * _rowGap;
      final count = _rowSeatCounts[r].clamp(1, 60);
      final safeRadius = radius <= 0 ? 1.0 : radius;
      final seatStepRad = _seatGapPx / safeRadius;
      final totalSpreadRad = (count - 1) * seatStepRad;
      final startRad = -totalSpreadRad / 2;
      for (var i = 0; i < count; i++) {
        final aRad = startRad + i * seatStepRad;
        final x = _centerX + radius * math.sin(aRad);
        final y = _centerY - radius * math.cos(aRad);
        // Face seat toward the screen center for natural oval alignment.
        final dxToCenter = _centerX - x;
        final dyToCenter = _centerY - y;
        final facingDeg = math.atan2(dyToCenter, dxToCenter) * 180 / math.pi;
        out.add(
          Ticket(
            seatNumber: seatNumber,
            seatId: seatNumber.toString(),
            row: r,
            col: i,
            ticketTierIndex: _tierIndex,
            rowLabel: '${r + 1}',
            colLabel: '${i + 1}',
            status: 'open',
            blockedTime: '',
            xPos: double.parse(x.toStringAsFixed(1)),
            yPos: double.parse(y.toStringAsFixed(1)),
            rotationDeg: double.parse((facingDeg + 90).toStringAsFixed(1)),
          ),
        );
        seatNumber++;
      }
    }
    return out;
  }

  String _jsonOutput(List<Ticket> seats) {
    final jsonSeats = seats
        .map(
          (t) => {
            'seat_number': t.seatNumber,
            'seat_id': t.seatId,
            'row': t.row,
            'col': t.col,
            'ticket_tier_index': t.ticketTierIndex,
            'row_label': t.rowLabel,
            'col_label': t.colLabel,
            'status': t.status ?? 'open',
            // Legacy flags if backend still expects them for create-event storage:
            'is_booked': false,
            'is_blocked': false,
            'blocked_time': t.blockedTime ?? '',
            'x_pos': t.xPos,
            'y_pos': t.yPos,
            'rotation_deg': t.rotationDeg,
          },
        )
        .toList(growable: false);
    return const JsonEncoder.withIndent('  ').convert(jsonSeats);
  }

  @override
  void dispose() {
    _eventIdController.dispose();
    super.dispose();
  }

  void _syncRowSeatCounts({int? defaultValue}) {
    final fallback = defaultValue ?? _seatsPerRow;
    if (_rowSeatCounts.length < _rows) {
      _rowSeatCounts = <int>[
        ..._rowSeatCounts,
        ...List<int>.filled(_rows - _rowSeatCounts.length, fallback),
      ];
      return;
    }
    if (_rowSeatCounts.length > _rows) {
      _rowSeatCounts = _rowSeatCounts.sublist(0, _rows);
    }
  }

  Future<void> _loadSavedLayoutFromService(BuildContext context) async {
    final raw = _eventIdController.text.trim();
    final eventId = int.tryParse(raw);
    if (eventId == null) {
      AppMessenger.showSnackBar(context, 
        const SnackBar(content: Text('Enter valid Event ID')),
      );
      return;
    }

    setState(() {
      _isLoadingSavedLayout = true;
      _savedLayoutError = null;
    });

    try {
      final res = await OrgEventService.getAll(
        find: <String, dynamic>{'id': eventId},
      );
      final body = jsonDecode(res.body);
      final payload = body is Map<String, dynamic> ? body : <String, dynamic>{};
      final rows = _extractRows(payload);
      if (rows.isEmpty) {
        setState(() {
          _savedLayoutSeats = const <Ticket>[];
          _savedLayoutError = 'Event not found';
        });
        return;
      }

      final event = OrgEventModel.fromJson(rows.first);
      final allNewLayoutSeats = event.newLayoutSeats ?? const <Ticket>[];
      final positioned = allNewLayoutSeats
          .where((s) => s.xPos != null && s.yPos != null)
          .toList(growable: false);
      setState(() {
        _savedLayoutSeats = positioned;
        _savedLayoutError =
            positioned.isEmpty ? 'No positioned seats in new_layout' : null;
      });
    } catch (e) {
      setState(() => _savedLayoutError = 'Failed to load: $e');
    } finally {
      if (mounted) setState(() => _isLoadingSavedLayout = false);
    }
  }

  List<Map<String, dynamic>> _extractRows(Map<String, dynamic> body) {
    if (body['result'] is List) {
      return List<Map<String, dynamic>>.from(body['result']);
    }
    if (body['result'] is Map && body['result']['data'] is List) {
      return List<Map<String, dynamic>>.from(body['result']['data']);
    }
    if (body['result'] is Map && body['result']['data'] is Map) {
      return <Map<String, dynamic>>[
        Map<String, dynamic>.from(body['result']['data']),
      ];
    }
    return const <Map<String, dynamic>>[];
  }

  @override
  Widget build(BuildContext context) {
    final seats = _buildSeats();
    final jsonText = _jsonOutput(seats);

    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        title: const Text('CurvedLayoutBuilder'),
      ),
      body: Container(
        decoration:
            const BoxDecoration(gradient: AppColors.screenScaffoldGradient),
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Curved layout preview',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                    fontSize: 16,
                  ),
                ),
                const SizedBox(height: 10),
                SeatCanvasPreview(seats: seats, height: 320),
                const SizedBox(height: 12),
                _slider('Rows', _rows.toDouble(), 2, 12, (v) {
                  setState(() {
                    _rows = v.round();
                    _syncRowSeatCounts();
                  });
                }),
                _slider('Seats / first row', _seatsPerRow.toDouble(), 8, 30,
                    (v) {
                  setState(() {
                    _seatsPerRow = v.round();
                    if (_rowSeatCounts.isNotEmpty) {
                      _rowSeatCounts[0] = _seatsPerRow;
                    }
                  });
                }),
                const SizedBox(height: 6),
                const Text(
                  'Seats in each row',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 8),
                ...List.generate(_rows, (index) {
                  final value = _rowSeatCounts[index].clamp(1, 60);
                  return Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                    decoration: BoxDecoration(
                      color: const Color(0xFF101010),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: const Color(0xFF2B2B2B)),
                    ),
                    child: Row(
                      children: [
                        Text(
                          'Row ${index + 1}',
                          style: const TextStyle(
                            color: Colors.white70,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const Spacer(),
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          onPressed: value <= 1
                              ? null
                              : () {
                                  setState(() {
                                    _rowSeatCounts[index] = value - 1;
                                  });
                                },
                          icon: const Icon(Icons.remove_circle_outline),
                        ),
                        SizedBox(
                          width: 42,
                          child: Text(
                            '$value',
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          onPressed: value >= 60
                              ? null
                              : () {
                                  setState(() {
                                    _rowSeatCounts[index] = value + 1;
                                  });
                                },
                          icon: const Icon(Icons.add_circle_outline),
                        ),
                      ],
                    ),
                  );
                }),
                _slider('Start radius', _radiusStart, 100, 300, (v) {
                  setState(() => _radiusStart = v);
                }),
                _slider('Row gap', _rowGap, 14, 40, (v) {
                  setState(() => _rowGap = v);
                }),
                const SizedBox(height: 6),
                const Text(
                  'Seat gap is fixed at 1m (auto constant for all rows)',
                  style: TextStyle(color: Colors.white70, fontSize: 12),
                ),
                _slider('Center X', _centerX, 250, 800, (v) {
                  setState(() => _centerX = v);
                }),
                _slider('Center Y', _centerY, 180, 650, (v) {
                  setState(() => _centerY = v);
                }),
                _slider('Tier index', _tierIndex.toDouble(), 0, 5, (v) {
                  setState(() => _tierIndex = v.round());
                }),
                const SizedBox(height: 10),
                Row(
                  children: [
                    FilledButton.icon(
                      onPressed: () async {
                        await Clipboard.setData(ClipboardData(text: jsonText));
                        debugPrint((jsonText));
                      },
                      icon: const Icon(Icons.copy_rounded),
                      label: const Text('Copy / Save'),
                    ),
                    const SizedBox(width: 12),
                    Text(
                      '${seats.length} seats',
                      style: const TextStyle(color: Colors.white70),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Container(
                  height: 200,
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFF101010),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: const Color(0xFF2B2B2B)),
                  ),
                  child: SelectableText(
                    jsonText,
                    style: const TextStyle(
                      color: Colors.white70,
                      fontSize: 11.5,
                      height: 1.4,
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                const Text(
                  'Saved layout from service (new_layout)',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _eventIdController,
                        keyboardType: TextInputType.number,
                        style: const TextStyle(color: Colors.white),
                        decoration: const InputDecoration(
                          hintText: 'Event ID',
                          hintStyle: TextStyle(color: Colors.white54),
                          filled: true,
                          fillColor: Color(0xFF101010),
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    FilledButton(
                      onPressed: _isLoadingSavedLayout
                          ? null
                          : () => _loadSavedLayoutFromService(context),
                      child: _isLoadingSavedLayout
                          ? const SizedBox(
                              height: 16,
                              width: 16,
                              child: GradientCircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Text('Load'),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                if (_savedLayoutSeats.isNotEmpty)
                  SeatCanvasPreview(seats: _savedLayoutSeats, height: 260)
                else
                  Container(
                    height: 80,
                    width: double.infinity,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: const Color(0xFF101010),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: const Color(0xFF2B2B2B)),
                    ),
                    child: Text(
                      _savedLayoutError ?? 'Enter Event ID and tap Load',
                      style: const TextStyle(color: Colors.white60),
                    ),
                  ),
                if (_savedLayoutSeats.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(
                    'Loaded ${_savedLayoutSeats.length} positioned seats',
                    style: const TextStyle(color: Colors.white70, fontSize: 12),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _slider(
    String label,
    double value,
    double min,
    double max,
    ValueChanged<double> onChanged,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '$label: ${value.toStringAsFixed(1)}',
          style: const TextStyle(color: Colors.white70, fontSize: 12),
        ),
        Slider(
          value: value.clamp(min, max),
          min: min,
          max: max,
          onChanged: onChanged,
          activeColor: AppColors.notice,
        ),
      ],
    );
  }
}
