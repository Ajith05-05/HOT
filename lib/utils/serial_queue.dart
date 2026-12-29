/// Runs async tasks one at a time, in the order they were submitted.
///
/// A task only starts once every earlier task has finished (successfully or
/// not), so it can safely read state the earlier tasks updated.
class SerialQueue {
  Future<void> _tail = Future<void>.value();

  Future<T> run<T>(Future<T> Function() task) {
    final result = _tail.then((_) => task());
    // A failing task must not block the ones queued behind it.
    _tail = result.then<void>((_) {}, onError: (_) {});
    return result;
  }
}
