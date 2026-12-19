/// Lifecycle phase of application bootstrap before entering the main app.
enum BootPhase {
  loading,
  done,
  failed,
}

/// Real sequential stages reported while [BootPhase.loading] is active.
enum BootStage {
  connecting(progress: 0.28, label: 'بررسی اتصال'),
  initializingServices(progress: 0.64, label: 'آماده‌سازی سرویس‌ها'),
  restoringSession(progress: 0.92, label: 'بارگذاری فضای تمرینی');

  new({
    required this.progress,
    required this.label,
  });

  final double progress;
  final String label;
}

/// Classified startup failure reasons surfaced on the splash recovery state.
enum BootFailureReason {
  noNetwork,
  serverUnreachable,
  initError,
  missingConfig,
}
