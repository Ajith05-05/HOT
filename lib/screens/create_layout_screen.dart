import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/material.dart';

class CurvedLayoutBuilder extends StatefulWidget {
  const CurvedLayoutBuilder({super.key});

  @override
  State<CurvedLayoutBuilder> createState() => _CurvedLayoutBuilderState();
}

class _CurvedLayoutBuilderState extends State<CurvedLayoutBuilder> {
  // Configurable layout parameters controlled by sliders
  double _stageX = 250.0;
  double _stageY = 60.0;
  double _radius = 180.0;
  double _spreadAngle = 80.0; // In degrees
  int _seatCount = 12;

  // Compiles and logs the exact sparse matrix JSON string to the terminal console
  void _exportLayoutToJSON() {
    List<Map<String, dynamic>> seatsList = [];

    double startAngle = 90.0 - (_spreadAngle / 2.0);
    double angleStep = _seatCount > 1 ? _spreadAngle / (_seatCount - 1) : 0;

    for (int i = 0; i < _seatCount; i++) {
      double currentAngleDeg = startAngle + (i * angleStep);
      double currentAngleRad = currentAngleDeg * math.pi / 180.0;

      // Coordinate calculations
      double x = _stageX + _radius * math.cos(currentAngleRad);
      double y = _stageY + _radius * math.sin(currentAngleRad);
      double rotation = currentAngleDeg - 90.0;

      seatsList.add({
        "seat_number": i + 1,
        "seat_id": "gen_seat_${i + 1}",
        "row": 0,
        "col": i,
        "ticket_tier_index": 1,
        "row_label": "R1",
        "col_label": "S${i + 1}",
        "is_booked": false,
        "is_blocked": false,
        "blocked_time": "",
        "x_pos": double.parse(x.toStringAsFixed(1)),
        "y_pos": double.parse(y.toStringAsFixed(1)),
        "rotation_deg": double.parse(rotation.toStringAsFixed(1)),
      });
    }

    Map<String, dynamic> finalPayload = {
      "ticket_selection": {
        "type": "seat",
        "seat_structure": {
          "grid_rows": 20,
          "grid_cols": 36,
          "stage_side": "top",
          "total_seats": seatsList.length,
          "seats": seatsList
        }
      }
    };

    // Prints perfectly formatted JSON into your terminal console code window
    debugPrint(const JsonEncoder.withIndent('    ').convert(finalPayload));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF111827),
      appBar: AppBar(
        title: const Text("Curved Layout Blueprint UI Tool"),
        backgroundColor: const Color(0xFF1F2937),
      ),
      body: Row(
        children: [
          // Left Sidebar Panels containing setup slider controls
          Container(
            width: 300,
            color: const Color(0xFF1F2937),
            padding: const EdgeInsets.all(16.0),
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text("Curve Map Modifiers",
                      style: TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.bold)),
                  const Divider(color: Colors.grey),
                  Text("Radius Depth: ${_radius.toInt()}px",
                      style: const TextStyle(color: Colors.white)),
                  Slider(
                      min: 80,
                      max: 400,
                      value: _radius,
                      onChanged: (v) => setState(() => _radius = v)),
                  Text("Arc Fan Width: ${_spreadAngle.toInt()}°",
                      style: const TextStyle(color: Colors.white)),
                  Slider(
                      min: 20,
                      max: 160,
                      value: _spreadAngle,
                      onChanged: (v) => setState(() => _spreadAngle = v)),
                  Text(
                    "Seat Density Quantity: $_seatCount",
                    style: TextStyle(
                      color: Theme.of(context).textTheme.bodyMedium?.color ??
                          Colors.white,
                    ),
                  ),
                  Slider(
                      min: 4,
                      max: 30,
                      divisions: 26,
                      value: _seatCount.toDouble(),
                      onChanged: (v) => setState(() => _seatCount = v.toInt())),
                  Text("Stage Center X Pivot: ${_stageX.toInt()}",
                      style: const TextStyle(color: Colors.white)),
                  Slider(
                      min: 50,
                      max: 450,
                      value: _stageX,
                      onChanged: (v) => setState(() => _stageX = v)),
                  const SizedBox(height: 30),
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.blueAccent,
                      minimumSize: const Size.fromHeight(50),
                    ),
                    onPressed: _exportLayoutToJSON,
                    child: const Text("Export JSON to Console",
                        style: TextStyle(
                            color: Colors.white, fontWeight: FontWeight.bold)),
                  )
                ],
              ),
            ),
          ),

          // Right Play Area Canvas to see updates inside your canvas instantly
          Expanded(
            child: Center(
              child: Container(
                width: 500,
                height: 500,
                decoration: BoxDecoration(
                  border: Border.all(
                      color: Colors.blueGrey.shade700,
                      width: 2,
                      style: BorderStyle.solid),
                  color: const Color(0xFF1F2937),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: CustomPaint(
                  painter: SeatLayoutPainter(
                    stageX: _stageX,
                    stageY: _stageY,
                    radius: _radius,
                    spreadAngle: _spreadAngle,
                    seatCount: _seatCount,
                  ),
                ),
              ),
            ),
          )
        ],
      ),
    );
  }
}

// Low-level Canvas Vector Painter
class SeatLayoutPainter extends CustomPainter {
  final double stageX;
  final double stageY;
  final double radius;
  final double spreadAngle;
  final int seatCount;

  SeatLayoutPainter({
    required this.stageX,
    required this.stageY,
    required this.radius,
    required this.spreadAngle,
    required this.seatCount,
  });

  @override
  void paint(Canvas canvas, Size size) {
    // 1. Draw the Target Stage Focal Vector
    final paintStage = Paint()
      ..color = const Color(0xFFFF3366)
      ..style = PaintingStyle.fill;
    canvas.drawCircle(Offset(stageX, stageY), 10, paintStage);

    // 2. Trigonometric Math Loop to Paint the Rotated Chairs on screen
    double startAngle = 90.0 - (spreadAngle / 2.0);
    double angleStep = seatCount > 1 ? spreadAngle / (seatCount - 1) : 0;

    final seatPaint = Paint()
      ..color = const Color(0xFF10B981)
      ..style = PaintingStyle.fill;
    final backrestPaint = Paint()
      ..color = const Color(0xFF047857)
      ..style = PaintingStyle.fill;

    for (int i = 0; i < seatCount; i++) {
      double currentAngleDeg = startAngle + (i * angleStep);
      double currentAngleRad = currentAngleDeg * math.pi / 180.0;

      // Absolute geometric mapping point
      double x = stageX + radius * math.cos(currentAngleRad);
      double y = stageY + radius * math.sin(currentAngleRad);
      double rotationRad = (currentAngleDeg - 90.0) * math.pi / 180.0;

      // Save Canvas State to isolate individual translations
      canvas.save();

      // Move matrix focal anchor to target seat center position coordinate
      canvas.translate(x, y);
      canvas.rotate(rotationRad);

      // Draw the main chair square geometry container box
      Rect seatRect =
          Rect.fromCenter(center: Offset.zero, width: 22, height: 22);
      canvas.drawRRect(
          RRect.fromRectAndRadius(seatRect, const Radius.circular(4)),
          seatPaint);

      // Draw backrest directional orientation accent line
      Rect backrestRect = Rect.fromLTRB(-11, 7, 11, 11);
      canvas.drawRect(backrestRect, backrestPaint);

      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant SeatLayoutPainter oldDelegate) => true;
}
