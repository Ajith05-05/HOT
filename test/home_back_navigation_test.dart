import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:house_of_talent/utils/home_back_navigation.dart';

void main() {
  group('resolveHomeBackAction', () {
    final now = DateTime(2026, 12, 29, 12, 0, 0);

    for (final tabIndex in [1, 2, 3]) {
      test('non-home tab $tabIndex always returns to Home tab first', () {
        expect(
          resolveHomeBackAction(
            selectedIndex: tabIndex,
            isScrolledDown: true,
            lastBackPressedAt: now,
            now: now,
          ),
          HomeBackAction.goToHomeTab,
        );
        expect(
          resolveHomeBackAction(
            selectedIndex: tabIndex,
            isScrolledDown: false,
            lastBackPressedAt: now.subtract(const Duration(milliseconds: 500)),
            now: now,
          ),
          HomeBackAction.goToHomeTab,
        );
      });
    }

    test('home tab scrolled down scrolls to top before prompting exit', () {
      expect(
        resolveHomeBackAction(
          selectedIndex: 0,
          isScrolledDown: true,
          lastBackPressedAt: null,
          now: now,
        ),
        HomeBackAction.scrollToTop,
      );
    });

    test('home tab at top prompts on first back and exits on second within 2s',
        () {
      expect(
        resolveHomeBackAction(
          selectedIndex: 0,
          isScrolledDown: false,
          lastBackPressedAt: null,
          now: now,
        ),
        HomeBackAction.promptExit,
      );

      expect(
        resolveHomeBackAction(
          selectedIndex: 0,
          isScrolledDown: false,
          lastBackPressedAt: now.subtract(const Duration(seconds: 3)),
          now: now,
        ),
        HomeBackAction.promptExit,
      );

      expect(
        resolveHomeBackAction(
          selectedIndex: 0,
          isScrolledDown: false,
          lastBackPressedAt: now.subtract(const Duration(seconds: 1)),
          now: now,
        ),
        HomeBackAction.exitApp,
      );
    });
  });

  testWidgets('PopScope intercepts back gesture to return to Home tab first',
      (tester) async {
    int selectedIndex = 2;
    DateTime? lastBackPressedAt;
    int exitCalls = 0;

    Future<void> pumpHarness(StateSetter setState) async {
      await tester.pumpWidget(
        MaterialApp(
          home: StatefulBuilder(
            builder: (context, innerSetState) {
              return PopScope(
                canPop: false,
                onPopInvokedWithResult: (didPop, _) {
                  if (didPop) return;
                  final now = DateTime.now();
                  final action = resolveHomeBackAction(
                    selectedIndex: selectedIndex,
                    isScrolledDown: false,
                    lastBackPressedAt: lastBackPressedAt,
                    now: now,
                  );
                  switch (action) {
                    case HomeBackAction.goToHomeTab:
                      lastBackPressedAt = null;
                      innerSetState(() => selectedIndex = 0);
                      break;
                    case HomeBackAction.scrollToTop:
                      lastBackPressedAt = null;
                      break;
                    case HomeBackAction.promptExit:
                      lastBackPressedAt = now;
                      break;
                    case HomeBackAction.exitApp:
                      exitCalls++;
                      break;
                  }
                },
                child: Scaffold(
                  body: Text('tab:$selectedIndex'),
                ),
              );
            },
          ),
        ),
      );
    }

    await pumpHarness((_) {});
    expect(find.text('tab:2'), findsOneWidget);

    // 1st back from non-home tab goes to Home tab (does not prompt or exit).
    await tester.binding.handlePopRoute();
    await tester.pump();
    expect(find.text('tab:0'), findsOneWidget);
    expect(exitCalls, 0);
    expect(lastBackPressedAt, isNull);

    // 2nd back on Home tab prompts exit.
    await tester.binding.handlePopRoute();
    await tester.pump();
    expect(exitCalls, 0);
    expect(lastBackPressedAt, isNotNull);

    // 3rd back within 2s exits.
    await tester.binding.handlePopRoute();
    await tester.pump();
    expect(exitCalls, 1);
  });
}
