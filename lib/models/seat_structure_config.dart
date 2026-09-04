class SeatCell {
  final int row;
  final int col;

  const SeatCell(this.row, this.col);
}

class SeatStructureConfig {
  int rows = 0;
  int cols = 0;
  String stageSide = 'top';
  final Set<String> selectedKeys = {};
  final Map<String, int> tierBySeatKey = {};
  /// Live booking state from event `tickets` / seat `status`.
  final Set<String> bookedKeys = {};
  final Set<String> blockedKeys = {};

  bool get hasGrid => rows > 0 && cols > 0;

  int get totalSeats => selectedKeys.length;

  void clearSelection() {
    selectedKeys.clear();
    tierBySeatKey.clear();
    bookedKeys.clear();
    blockedKeys.clear();
  }

  bool isBooked(int row, int col) => bookedKeys.contains(keyFor(row, col));

  bool isBlocked(int row, int col) => blockedKeys.contains(keyFor(row, col));

  void selectAllSeats() {
    for (var r = 0; r < rows; r++) {
      for (var c = 0; c < cols; c++) {
        final key = keyFor(r, c);
        selectedKeys.add(key);
        tierBySeatKey.putIfAbsent(key, () => 0);
      }
    }
  }

  void reset() {
    rows = 0;
    cols = 0;
    stageSide = 'top';
    clearSelection();
  }

  String keyFor(int row, int col) => '$row,$col';

  bool isSeat(int row, int col) => selectedKeys.contains(keyFor(row, col));

  void toggleSeat(int row, int col, {int? tierIndex}) {
    final key = keyFor(row, col);
    if (selectedKeys.contains(key)) {
      selectedKeys.remove(key);
      tierBySeatKey.remove(key);
    } else {
      selectedKeys.add(key);
      tierBySeatKey[key] = tierIndex ?? 0;
    }
  }

  int seatTierIndex(int row, int col) {
    return tierBySeatKey[keyFor(row, col)] ?? 0;
  }

  void setSeatTier(int row, int col, int tierIndex) {
    final key = keyFor(row, col);
    if (!selectedKeys.contains(key)) return;
    tierBySeatKey[key] = tierIndex;
  }

  Map<int, int> seatCountsByTier() {
    final result = <int, int>{};
    for (final key in selectedKeys) {
      final tier = tierBySeatKey[key] ?? 0;
      result[tier] = (result[tier] ?? 0) + 1;
    }
    return result;
  }

  /// Straight line only: same row or same column.
  bool isStraightLine(int r1, int c1, int r2, int c2) => r1 == r2 || c1 == c2;

  /// Cells strictly between two endpoints on a row or column (not including endpoints).
  List<SeatCell> cellsStrictlyBetween(int r1, int c1, int r2, int c2) {
    if (!isStraightLine(r1, c1, r2, c2)) return const [];

    if (r1 == r2) {
      final minC = c1 < c2 ? c1 : c2;
      final maxC = c1 < c2 ? c2 : c1;
      if (maxC - minC <= 1) return const [];
      return [
        for (var c = minC + 1; c < maxC; c++) SeatCell(r1, c),
      ];
    }

    final minR = r1 < r2 ? r1 : r2;
    final maxR = r1 < r2 ? r2 : r1;
    if (maxR - minR <= 1) return const [];
    return [
      for (var r = minR + 1; r < maxR; r++) SeatCell(r, c1),
    ];
  }

  /// Unselected gap cells between two endpoints on a straight line.
  List<SeatCell> gapCellsBetween(int r1, int c1, int r2, int c2) {
    return cellsStrictlyBetween(r1, c1, r2, c2)
        .where((cell) => !isSeat(cell.row, cell.col))
        .toList();
  }

  /// Select every cell on the straight segment between endpoints (inclusive).
  void fillStraightLine(int r1, int c1, int r2, int c2) {
    if (!isStraightLine(r1, c1, r2, c2)) return;

    if (r1 == r2) {
      final minC = c1 < c2 ? c1 : c2;
      final maxC = c1 < c2 ? c2 : c1;
      for (var c = minC; c <= maxC; c++) {
        selectedKeys.add(keyFor(r1, c));
      }
      return;
    }

    final minR = r1 < r2 ? r1 : r2;
    final maxR = r1 < r2 ? r2 : r1;
    for (var r = minR; r <= maxR; r++) {
      selectedKeys.add(keyFor(r, c1));
    }
  }

  /// Selected cells ordered from stage side, left to right (audience view).
  List<({int row, int col})> orderedSelectedCells() {
    final cells = selectedKeys.map((key) {
      final parts = key.split(',');
      return (row: int.parse(parts[0]), col: int.parse(parts[1]));
    }).toList();
    cells.sort(_compareCellsForNumbering);
    return cells;
  }

  int _compareCellsForNumbering(
    ({int row, int col}) a,
    ({int row, int col}) b,
  ) {
    switch (stageSide) {
      case 'bottom':
        final rowCmp = b.row.compareTo(a.row);
        if (rowCmp != 0) return rowCmp;
        return a.col.compareTo(b.col);
      case 'left':
        final colCmp = a.col.compareTo(b.col);
        if (colCmp != 0) return colCmp;
        return a.row.compareTo(b.row);
      case 'right':
        final colCmp = b.col.compareTo(a.col);
        if (colCmp != 0) return colCmp;
        return a.row.compareTo(b.row);
      case 'top':
      default:
        final rowCmp = a.row.compareTo(b.row);
        if (rowCmp != 0) return rowCmp;
        return a.col.compareTo(b.col);
    }
  }

  /// 1-based seat numbers keyed by [keyFor] (row,col), stage side → left to right.
  Map<String, int> get seatNumbersByKey {
    final map = <String, int>{};
    var number = 1;
    for (final cell in orderedSelectedCells()) {
      map[keyFor(cell.row, cell.col)] = number++;
    }
    return map;
  }

  /// 1-based seat number from stage side, left to right; null if cell is not a seat.
  int? seatNumberFor(int row, int col) {
    return seatNumbersByKey[keyFor(row, col)];
  }

  List<Map<String, dynamic>> buildSeatsList() {
    final numbers = seatNumbersByKey;
    return orderedSelectedCells().map((cell) {
      final number = numbers[keyFor(cell.row, cell.col)]!;
      return {
        'seat_number': number,
        'seat_id': '$number',
        'row': cell.row,
        'col': cell.col,
        'ticket_tier_index': tierBySeatKey[keyFor(cell.row, cell.col)] ?? 0,
        'row_label': 'R${cell.row + 1}',
        'col_label': 'C${cell.col + 1}',
        'status': 'open',
        'blocked_time': '',
      };
    }).toList();
  }

  Map<String, dynamic> toJson() => {
        'grid_rows': rows,
        'grid_cols': cols,
        'stage_side': stageSide,
        'total_seats': totalSeats,
        'seats': buildSeatsList(),
      };
}
