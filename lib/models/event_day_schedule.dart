import 'package:flutter/material.dart';

/// Start/end times for one event date (multi-day schedule).
class EventDaySchedule {
  final DateTime date;
  TimeOfDay? startTime;
  TimeOfDay? endTime;

  EventDaySchedule({
    required this.date,
    this.startTime,
    this.endTime,
  });

  static String dateKey(DateTime date) {
    final y = date.year;
    final m = date.month.toString().padLeft(2, '0');
    final d = date.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  EventDaySchedule copyWith({
    TimeOfDay? startTime,
    TimeOfDay? endTime,
  }) {
    return EventDaySchedule(
      date: date,
      startTime: startTime ?? this.startTime,
      endTime: endTime ?? this.endTime,
    );
  }

  Map<String, dynamic> toJson({
    required String Function(TimeOfDay) formatTime24,
    required String Function(TimeOfDay) formatTimeDisplay,
  }) {
    return {
      'date': dateKey(date),
      'start_time': startTime == null ? null : formatTime24(startTime!),
      'end_time': endTime == null ? null : formatTime24(endTime!),
      'start_time_display':
          startTime == null ? null : formatTimeDisplay(startTime!),
      'end_time_display': endTime == null ? null : formatTimeDisplay(endTime!),
    };
  }
}
