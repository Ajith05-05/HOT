/// Decision helper for root back / predictive swipe-back handling across
/// all four user roles (customer, talent, pr, org) inside `HomeScreen`.
enum HomeBackAction {
  goToHomeTab,
  scrollToTop,
  promptExit,
  exitApp,
}

/// Determines what a system back press or predictive swipe-back gesture on
/// `HomeScreen` should do.
///
/// Order of precedence (for all 4 roles):
/// 1. Any non-Home tab (`selectedIndex != 0`) -> switch to Home tab (0).
/// 2. Home tab scrolled past threshold -> smoothly scroll to top.
/// 3. Home tab at top, no recent back press -> show exit prompt.
/// 4. Home tab at top, second back within [exitWindow] -> close the app.
HomeBackAction resolveHomeBackAction({
  required int selectedIndex,
  required bool isScrolledDown,
  required DateTime? lastBackPressedAt,
  required DateTime now,
  Duration exitWindow = const Duration(seconds: 2),
}) {
  if (selectedIndex != 0) {
    return HomeBackAction.goToHomeTab;
  }
  if (isScrolledDown) {
    return HomeBackAction.scrollToTop;
  }
  if (lastBackPressedAt == null || now.difference(lastBackPressedAt) > exitWindow) {
    return HomeBackAction.promptExit;
  }
  return HomeBackAction.exitApp;
}
