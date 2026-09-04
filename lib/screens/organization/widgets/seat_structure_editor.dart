import 'package:flutter/material.dart';
import 'package:house_of_talent/main.dart';
import 'package:house_of_talent/models/org_event_model.dart';
import 'package:house_of_talent/models/seat_structure_config.dart';
import 'package:house_of_talent/utils/org_event_seat_utils.dart';
import 'package:house_of_talent/utils/ticket_tier_utils.dart';

class SeatStageIndicator extends StatelessWidget {
  final String stageSide;

  const SeatStageIndicator({super.key, required this.stageSide});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
      decoration: BoxDecoration(
        color: AppColors.notice.withValues(alpha: 0.2),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.notice),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            'Screen — ${_stageLabel(stageSide)}',
            style: const TextStyle(
              color: AppColors.notice,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  static String _stageLabel(String side) {
    switch (side) {
      case 'bottom':
        return 'Bottom';
      case 'left':
        return 'Left';
      case 'right':
        return 'Right';
      default:
        return 'Top';
    }
  }
}

class SeatGridEditor extends StatefulWidget {
  final SeatStructureConfig config;
  final VoidCallback? onChanged;
  final bool readOnly;

  /// Read-only detail view: only seat cells are visible; empty grid cells are spacing.
  final bool readonlySeatsOnly;

  /// Org detail / booking preview: tier border only when available; fill when booked.
  final bool showBookingStatus;

  /// Org event detail: booked (red) and blocked/hold (amber) use separate colors.
  final bool showBookedHeldBreakdown;

  /// User booking: seats the current user has selected (hold).
  final Set<String>? selectedSeatKeys;

  /// User booking: tap handler when [readOnly] (available seats only).
  final void Function(int row, int col)? onSeatTap;

  /// When set, overrides internal booked/blocked checks (e.g. API + 5 min window).
  final bool Function(int row, int col)? isSeatUnavailable;

  /// When set, only seats matching this `ticket_tier_index` can be tapped.
  final int? bookingActiveTierIndex;

  /// Customer booking: used for `sale_start` / `sale_end` per tier.
  final OrgEventModel? bookingEvent;

  final int activeTierIndex;
  final List<Color> tierColors;

  const SeatGridEditor({
    super.key,
    required this.config,
    this.onChanged,
    this.readOnly = false,
    this.readonlySeatsOnly = false,
    this.showBookingStatus = false,
    this.showBookedHeldBreakdown = false,
    this.selectedSeatKeys,
    this.onSeatTap,
    this.isSeatUnavailable,
    this.bookingActiveTierIndex,
    this.bookingEvent,
    this.activeTierIndex = 0,
    this.tierColors = kOrgEventTicketTierColors,
  });

  @override
  State<SeatGridEditor> createState() => _SeatGridEditorState();
}

class _SeatGridEditorState extends State<SeatGridEditor> {
  static const double _cellSize = 28;

  int? _anchorR1;
  int? _anchorC1;
  int? _anchorR2;
  int? _anchorC2;

  SeatStructureConfig get _config => widget.config;

  bool get _hasPendingFill {
    if (_anchorR1 == null ||
        _anchorC1 == null ||
        _anchorR2 == null ||
        _anchorC2 == null) {
      return false;
    }
    return _config
        .gapCellsBetween(
          _anchorR1!,
          _anchorC1!,
          _anchorR2!,
          _anchorC2!,
        )
        .isNotEmpty;
  }

  List<SeatCell> get _gapCells {
    if (!_hasPendingFill) return const [];
    return _config.gapCellsBetween(
      _anchorR1!,
      _anchorC1!,
      _anchorR2!,
      _anchorC2!,
    );
  }

  bool _isGapHighlight(int row, int col) {
    return _gapCells.any((c) => c.row == row && c.col == col);
  }

  void _clearAnchors() {
    _anchorR1 = null;
    _anchorC1 = null;
    _anchorR2 = null;
    _anchorC2 = null;
  }

  void _registerAnchor(int row, int col) {
    if (_anchorR1 == null) {
      _anchorR1 = row;
      _anchorC1 = col;
      _anchorR2 = null;
      _anchorC2 = null;
      return;
    }

    if (_anchorR2 == null) {
      final sameRow = row == _anchorR1;
      final sameCol = col == _anchorC1;
      if (sameRow || sameCol) {
        _anchorR2 = row;
        _anchorC2 = col;
        return;
      }
      _anchorR1 = row;
      _anchorC1 = col;
      return;
    }

    // Third anchor: restart from this seat.
    _anchorR1 = row;
    _anchorC1 = col;
    _anchorR2 = null;
    _anchorC2 = null;
  }

  void _applyFillBetween() {
    if (!_hasPendingFill) return;
    final r1 = _anchorR1!;
    final c1 = _anchorC1!;
    final r2 = _anchorR2!;
    final c2 = _anchorC2!;
    _config.fillStraightLine(
      r1,
      c1,
      r2,
      c2,
    );
    if (r1 == r2) {
      final minC = c1 < c2 ? c1 : c2;
      final maxC = c1 < c2 ? c2 : c1;
      for (var c = minC; c <= maxC; c++) {
        _config.setSeatTier(r1, c, widget.activeTierIndex);
      }
    } else if (c1 == c2) {
      final minR = r1 < r2 ? r1 : r2;
      final maxR = r1 < r2 ? r2 : r1;
      for (var r = minR; r <= maxR; r++) {
        _config.setSeatTier(r, c1, widget.activeTierIndex);
      }
    }
    _clearAnchors();
    widget.onChanged?.call();
    setState(() {});
  }

  void _onCellTap(int row, int col) {
    if (widget.readOnly) return;

    if (_isGapHighlight(row, col) && _hasPendingFill) {
      _applyFillBetween();
      return;
    }

    if (_config.isSeat(row, col)) {
      final currentTier = _config.seatTierIndex(row, col);
      if (currentTier != widget.activeTierIndex) {
        _config.setSeatTier(row, col, widget.activeTierIndex);
        widget.onChanged?.call();
        setState(() {});
        return;
      }
    }

    _config.toggleSeat(row, col, tierIndex: widget.activeTierIndex);
    widget.onChanged?.call();

    if (_config.isSeat(row, col)) {
      _config.setSeatTier(row, col, widget.activeTierIndex);
      _registerAnchor(row, col);
    } else {
      if ((row == _anchorR1 && col == _anchorC1) ||
          (row == _anchorR2 && col == _anchorC2)) {
        _clearAnchors();
      }
    }
    setState(() {});
  }

  bool get _seatsOnlyView => widget.readOnly && widget.readonlySeatsOnly;

  bool get _bookingStatusView => _seatsOnlyView && widget.showBookingStatus;

  bool get _bookingTapMode =>
      widget.readOnly && widget.onSeatTap != null && _bookingStatusView;

  bool _isUserSelected(int row, int col) {
    final keys = widget.selectedSeatKeys;
    if (keys == null) return false;
    return keys.contains(_config.keyFor(row, col));
  }

  bool _isWrongTierForBooking(int row, int col) {
    final active = widget.bookingActiveTierIndex;
    if (active == null) return false;
    return _config.seatTierIndex(row, col) != active;
  }

  bool _isOutsideTierSaleWindow(int row, int col) {
    final event = widget.bookingEvent;
    if (event == null || !_config.isSeat(row, col)) return false;
    final tierIndex = _config.seatTierIndex(row, col);
    return !isBookingsOpenForTier(event, tierIndex);
  }

  /// Booked, blocked (active hold), outside locked tier, or outside sale window.
  bool _isUnavailableSeat(int row, int col) {
    if (_isWrongTierForBooking(row, col)) return true;
    if (_isOutsideTierSaleWindow(row, col)) return true;
    if (widget.isSeatUnavailable != null) {
      return widget.isSeatUnavailable!(row, col);
    }
    if (_config.isBooked(row, col)) return true;
    if (_config.isBlocked(row, col) && !_isUserSelected(row, col)) {
      return true;
    }
    return false;
  }

  void _onBookingTap(int row, int col) {
    if (!_config.isSeat(row, col)) return;
    if (_isWrongTierForBooking(row, col)) return;
    if (_isUnavailableSeat(row, col) && !_isUserSelected(row, col)) return;
    widget.onSeatTap?.call(row, col);
  }

  bool _rowHasSeat(int row) {
    for (var c = 0; c < _config.cols; c++) {
      if (_config.isSeat(row, c)) return true;
    }
    return false;
  }

  List<int> get _visibleRows {
    if (!_seatsOnlyView) {
      return List.generate(_config.rows, (i) => i);
    }
    return List.generate(_config.rows, (i) => i).where(_rowHasSeat).toList();
  }

  List<int> get _visibleCols => List.generate(_config.cols, (i) => i);

  Color _cellColor(int row, int col) {
    final isSeat = _config.isSeat(row, col);
    if (_seatsOnlyView && !isSeat) return Colors.transparent;

    final isGap = !_seatsOnlyView && _isGapHighlight(row, col);

    if (isSeat && _bookingStatusView) {
      if (_isUserSelected(row, col)) {
        return kOrgEventSelectedSeatFill.withValues(alpha: 0.55);
      }
      if (widget.showBookedHeldBreakdown) {
        if (_config.isBooked(row, col)) return kOrgEventBookedSeatFill;
        if (_config.isBlocked(row, col)) return kOrgEventBlockedSeatFill;
      } else if (_isUnavailableSeat(row, col)) {
        return kOrgEventUnavailableSeatFill;
      }
      final tierIndex = _config.seatTierIndex(row, col);
      return widget.tierColors[tierIndex % widget.tierColors.length]
          .withValues(alpha: 0.35);
    }

    if (isSeat) {
      final tierIndex = _config.seatTierIndex(row, col);
      return widget.tierColors[tierIndex % widget.tierColors.length];
    }
    if (isGap) return AppColors.notice.withValues(alpha: 0.35);
    return const Color(0xFF1E1E1E);
  }

  Color _cellBorderColor(int row, int col) {
    if (_seatsOnlyView && !_config.isSeat(row, col)) {
      return Colors.transparent;
    }
    if (_isGapHighlight(row, col)) return AppColors.notice;
    if (_config.isSeat(row, col)) {
      if (_bookingStatusView) {
        if (_isUserSelected(row, col)) {
          return kOrgEventSelectedSeatBorder;
        }
        if (widget.showBookedHeldBreakdown) {
          if (_config.isBooked(row, col)) return kOrgEventBookedSeatBorder;
          if (_config.isBlocked(row, col)) return kOrgEventBlockedSeatBorder;
        } else if (_isUnavailableSeat(row, col)) {
          return kOrgEventUnavailableSeatBorder;
        }
        final tierIndex = _config.seatTierIndex(row, col);
        return widget.tierColors[tierIndex % widget.tierColors.length];
      }
      final tierIndex = _config.seatTierIndex(row, col);
      return widget.tierColors[tierIndex % widget.tierColors.length];
    }
    return const Color(0xFF3F4248);
  }

  double _cellBorderWidth(int row, int col) {
    if (_bookingStatusView && _config.isSeat(row, col)) {
      return 2;
    }
    if (_isGapHighlight(row, col)) return 1.5;
    return 1;
  }

  @override
  Widget build(BuildContext context) {
    if (!_config.hasGrid) {
      return const SizedBox.shrink();
    }

    final showStageTop = _config.stageSide == 'top';
    final showStageBottom = _config.stageSide == 'bottom';
    final seatNumbers = _config.seatNumbersByKey;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (!widget.readOnly) ...[
          Row(
            children: [
              TextButton.icon(
                onPressed: () {
                  _config.selectAllSeats();
                  for (var r = 0; r < _config.rows; r++) {
                    for (var c = 0; c < _config.cols; c++) {
                      _config.setSeatTier(r, c, widget.activeTierIndex);
                    }
                  }
                  _clearAnchors();
                  widget.onChanged?.call();
                  setState(() {});
                },
                icon: const Icon(Icons.select_all, size: 18),
                label: const Text('Select all'),
                style: TextButton.styleFrom(
                  foregroundColor: AppColors.notice,
                ),
              ),
              TextButton.icon(
                onPressed: () {
                  _config.clearSelection();
                  _clearAnchors();
                  widget.onChanged?.call();
                  setState(() {});
                },
                icon: const Icon(Icons.deselect, size: 18),
                label: const Text('Clear all'),
                style: TextButton.styleFrom(
                  foregroundColor: Colors.white54,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
        ],

        Text(
          _seatsOnlyView
              ? '${_config.totalSeats} seat(s)'
              : '${_config.totalSeats} seat(s) selected',
          style: const TextStyle(
            color: AppColors.notice,
            fontWeight: FontWeight.w600,
            fontSize: 13,
          ),
        ),
        if (showStageTop) ...[
          const SizedBox(height: 12),
          const SeatStageIndicator(stageSide: 'top'),
        ],
        const SizedBox(height: 10),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (_config.stageSide == 'left') ...[
                const Padding(
                  padding: EdgeInsets.only(top: 24, right: 8),
                  child: RotatedBox(
                    quarterTurns: 3,
                    child: SeatStageIndicator(stageSide: 'left'),
                  ),
                ),
              ],
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const SizedBox(width: 32),
                      ..._visibleCols.map(
                        (col) {
                          return SizedBox(
                            width: _cellSize,
                            child: Center(
                              child: Text(
                                'C${col + 1}',
                                style: const TextStyle(
                                  color: Colors.white38,
                                  fontSize: 9,
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  ..._visibleRows.map((row) {
                    return Row(
                      children: [
                        SizedBox(
                          width: 32,
                          child: Text(
                            'R${row + 1}',
                            style: const TextStyle(
                              color: Colors.white38,
                              fontSize: 10,
                            ),
                          ),
                        ),
                        ..._visibleCols.map((col) {
                          final isSeat = _config.isSeat(row, col);
                          final isGap =
                              !_seatsOnlyView && _isGapHighlight(row, col);
                          final seatNumber =
                              seatNumbers[_config.keyFor(row, col)];

                          if (_seatsOnlyView && !isSeat) {
                            return SizedBox(
                              width: _cellSize,
                              height: _cellSize,
                            );
                          }

                          return GestureDetector(
                            onTap: _bookingTapMode
                                ? () => _onBookingTap(row, col)
                                : widget.readOnly
                                    ? null
                                    : () => _onCellTap(row, col),
                            child: Container(
                              width: _cellSize - 2,
                              height: _cellSize - 2,
                              margin: const EdgeInsets.all(1),
                              decoration: BoxDecoration(
                                color: _cellColor(row, col),
                                borderRadius: BorderRadius.circular(4),
                                border: Border.all(
                                  color: _cellBorderColor(row, col),
                                  width: _cellBorderWidth(row, col),
                                ),
                              ),
                              child: isSeat && seatNumber != null
                                  ? Center(
                                      child: Text(
                                        '$seatNumber',
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 9,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    )
                                  : isGap
                                      ? Icon(
                                          Icons.more_horiz,
                                          size: 12,
                                          color: AppColors.notice
                                              .withValues(alpha: 0.9),
                                        )
                                      : null,
                            ),
                          );
                        }),
                      ],
                    );
                  }),
                ],
              ),
              if (_config.stageSide == 'right') ...[
                const Padding(
                  padding: EdgeInsets.only(top: 24, left: 8),
                  child: RotatedBox(
                    quarterTurns: 1,
                    child: SeatStageIndicator(stageSide: 'right'),
                  ),
                ),
              ],
            ],
          ),
        ),
        if (showStageBottom) ...[
          const SizedBox(height: 12),
          const SeatStageIndicator(stageSide: 'bottom'),
        ],
        // if (_hasPendingFill && !widget.readOnly) ...[
        //   const SizedBox(height: 14),
        //   Container(
        //     width: double.infinity,
        //     padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        //     decoration: BoxDecoration(
        //       color: AppColors.notice.withValues(alpha: 0.15),
        //       borderRadius: BorderRadius.circular(12),
        //       border: Border.all(color: AppColors.notice),
        //     ),
        //     child: Column(
        //       crossAxisAlignment: CrossAxisAlignment.start,
        //       children: [
        //         Text(
        //           _fillPromptLabel,
        //           style: const TextStyle(
        //             color: Colors.white,
        //             fontSize: 13,
        //             fontWeight: FontWeight.w500,
        //           ),
        //         ),
        //         const SizedBox(height: 10),
        //         Row(
        //           children: [
        //             Expanded(
        //               child: TextButton(
        //                 onPressed: _dismissFillPrompt,
        //                 child: const Text(
        //                   'No',
        //                   style: TextStyle(color: Colors.white54),
        //                 ),
        //               ),
        //             ),
        //             const SizedBox(width: 8),
        //             Expanded(
        //               flex: 2,
        //               child: ElevatedButton(
        //                 onPressed: _applyFillBetween,
        //                 style: ElevatedButton.styleFrom(
        //                   backgroundColor: AppColors.notice,
        //                   foregroundColor: Colors.white,
        //                   shape: RoundedRectangleBorder(
        //                     borderRadius: BorderRadius.circular(10),
        //                   ),
        //                 ),
        //                 child: const Text('Yes — select between'),
        //               ),
        //             ),
        //           ],
        //         ),
        //       ],
        //     ),
        //   ),
        // ],
      ],
    );
  }
}

class SeatStructurePreview extends StatelessWidget {
  final SeatStructureConfig config;

  const SeatStructurePreview({super.key, required this.config});

  @override
  Widget build(BuildContext context) {
    if (!config.hasGrid) {
      return const Text(
        'No seat structure defined.',
        style: TextStyle(color: Colors.white54),
      );
    }

    final seats = config.buildSeatsList();
    final byRow = <int, List<Map<String, dynamic>>>{};
    for (final seat in seats) {
      final row = seat['row'] as int;
      byRow.putIfAbsent(row, () => []).add(seat);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: const Color(0xFF1A1A1A),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFF3F4248)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Grid ${config.rows} × ${config.cols}',
                style: const TextStyle(color: Colors.white70),
              ),
              const SizedBox(height: 4),
              Text(
                'Total bookable seats: ${config.totalSeats}',
                style: const TextStyle(
                  color: AppColors.notice,
                  fontWeight: FontWeight.w700,
                  fontSize: 16,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Stage side: ${config.stageSide}',
                style: const TextStyle(color: Colors.white54, fontSize: 13),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        const Text(
          'Seat layout preview',
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 8),
        SeatGridEditor(config: config, readOnly: true),
        const SizedBox(height: 14),
        // const Text(
        //   'Seats by row',
        //   style: TextStyle(color: Colors.white70, fontWeight: FontWeight.w600),
        // ),
        // const SizedBox(height: 8),
        // for (final row in (byRow.keys.toList()..sort()))
        //   Padding(
        //     padding: const EdgeInsets.only(bottom: 6),
        //     child: Text(
        //       'Row ${row + 1}: ${byRow[row]!.map((s) => s['seat_id']).join(', ')}',
        //       style: const TextStyle(color: Colors.white54, fontSize: 12),
        //     ),
        //   ),
      ],
    );
  }
}
