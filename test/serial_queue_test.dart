import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:house_of_talent/utils/serial_queue.dart';

void main() {
  test('a task starts only after the previous one has finished', () async {
    final queue = SerialQueue();
    final events = <String>[];
    final firstGate = Completer<void>();

    final first = queue.run(() async {
      events.add('first:start');
      await firstGate.future;
      events.add('first:end');
    });
    final second = queue.run(() async {
      events.add('second:start');
    });

    await Future<void>.delayed(Duration.zero);
    expect(events, ['first:start']);

    firstGate.complete();
    await Future.wait([first, second]);
    expect(events, ['first:start', 'first:end', 'second:start']);
  });

  test('a later task sees state updated by an earlier one', () async {
    // Mirrors two overlapping saves diffing against the "previous" roles.
    final queue = SerialQueue();
    var saved = <String>[];
    final sentFor = <String>[];

    Future<void> save(List<String> next) => queue.run(() async {
          final previous = saved;
          await Future<void>.delayed(const Duration(milliseconds: 5));
          saved = next;
          for (final item in next) {
            if (!previous.contains(item)) sentFor.add(item);
          }
        });

    await Future.wait([save(['asha']), save(['asha'])]);
    expect(sentFor, ['asha']);
  });

  test('without the queue the same overlap notifies twice', () async {
    var saved = <String>[];
    final sentFor = <String>[];

    Future<void> save(List<String> next) async {
      final previous = saved;
      await Future<void>.delayed(const Duration(milliseconds: 5));
      saved = next;
      for (final item in next) {
        if (!previous.contains(item)) sentFor.add(item);
      }
    }

    await Future.wait([save(['asha']), save(['asha'])]);
    expect(sentFor, ['asha', 'asha']);
  });

  test('a failing task does not block the ones queued behind it', () async {
    final queue = SerialQueue();
    final failing = queue.run<void>(() async => throw StateError('boom'));
    final after = queue.run(() async => 42);

    await expectLater(failing, throwsStateError);
    expect(await after, 42);
  });

  test('returns each task\'s own result', () async {
    final queue = SerialQueue();
    final results = await Future.wait([
      queue.run(() async => 1),
      queue.run(() async => 2),
    ]);
    expect(results, [1, 2]);
  });
}
