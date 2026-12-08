class HiddenTapSequence {
  HiddenTapSequence({
    this.requiredTapCount = 5,
    this.timeout = const Duration(seconds: 4),
  }) : assert(requiredTapCount > 0);

  final int requiredTapCount;
  final Duration timeout;

  int _tapCount = 0;
  DateTime? _lastTapAt;

  bool registerTap({DateTime? at}) {
    final now = at ?? DateTime.now();
    final lastTapAt = _lastTapAt;
    if (lastTapAt == null || now.difference(lastTapAt) > timeout) {
      _tapCount = 0;
    }

    _lastTapAt = now;
    _tapCount++;
    if (_tapCount < requiredTapCount) return false;

    reset();
    return true;
  }

  void reset() {
    _tapCount = 0;
    _lastTapAt = null;
  }
}
