/// Configurable tick rate presets for the mock market-data feed.
enum FeedSpeed {
  paused,
  normal,
  fast,
  stress,
  extreme,
}

extension FeedSpeedConfig on FeedSpeed {
  String get label {
    switch (this) {
      case FeedSpeed.paused:
        return 'Paused';
      case FeedSpeed.normal:
        return 'Normal (1.5/s)';
      case FeedSpeed.fast:
        return 'Fast (3/s)';
      case FeedSpeed.stress:
        return 'Stress (6/s)';
      case FeedSpeed.extreme:
        return 'Extreme (10/s)';
    }
  }

  String get shortLabel {
    switch (this) {
      case FeedSpeed.paused:
        return 'PAUSED';
      case FeedSpeed.normal:
        return '1.5x';
      case FeedSpeed.fast:
        return '3x';
      case FeedSpeed.stress:
        return '60/s';
      case FeedSpeed.extreme:
        return '100/s';
    }
  }

  String get description {
    switch (this) {
      case FeedSpeed.paused:
        return '0 ticks/sec — market feed paused';
      case FeedSpeed.normal:
        return '~15 ticks/sec total (~1.5 ticks/sec per stock)';
      case FeedSpeed.fast:
        return '~30 ticks/sec total (~3 ticks/sec per stock)';
      case FeedSpeed.stress:
        return '~60 ticks/sec total (~6 ticks/sec per stock)';
      case FeedSpeed.extreme:
        return '~100 ticks/sec total (~10 ticks/sec per stock)';
    }
  }

  /// Timer interval used to emit [ticksPerBatch] updates.
  Duration get timerInterval {
    switch (this) {
      case FeedSpeed.paused:
        return Duration.zero;
      case FeedSpeed.normal:
        return const Duration(milliseconds: 66); // ~15 ticks/sec
      case FeedSpeed.fast:
        return const Duration(milliseconds: 33); // ~30 ticks/sec
      case FeedSpeed.stress:
        return const Duration(milliseconds: 16); // ~62 ticks/sec
      case FeedSpeed.extreme:
        return const Duration(milliseconds: 20); // 2 ticks = 100 ticks/sec
    }
  }

  int get ticksPerBatch {
    switch (this) {
      case FeedSpeed.paused:
        return 0;
      case FeedSpeed.normal:
      case FeedSpeed.fast:
      case FeedSpeed.stress:
        return 1;
      case FeedSpeed.extreme:
        return 2;
    }
  }
}
