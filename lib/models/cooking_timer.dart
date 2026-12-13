/// A timer's remaining time is derived from its deadline while running.
class CookingTimer {
  static int _nextId =
      DateTime.now().microsecondsSinceEpoch % 1000000000 + 10000;
  static int nextNotificationId() => _nextId++;

  CookingTimer stopped() => CookingTimer(
    notificationId: notificationId,
    label: label,
    totalSeconds: totalSeconds,
    pausedSeconds: 0,
  );

  final int notificationId;
  final String label;
  final int totalSeconds;
  final int pausedSeconds;
  final DateTime? deadline;

  const CookingTimer({
    required this.notificationId,
    required this.label,
    required this.totalSeconds,
    required this.pausedSeconds,
    this.deadline,
  });

  int remainingAt(DateTime now) {
    final end = deadline;
    if (end == null) return pausedSeconds;
    final milliseconds = end.difference(now).inMilliseconds;
    return milliseconds <= 0 ? 0 : (milliseconds + 999) ~/ 1000;
  }

  Map<String, dynamic> toJson() => {
    'notification_id': notificationId,
    'label': label,
    'total_seconds': totalSeconds,
    'paused_seconds': pausedSeconds,
    'deadline': deadline?.toUtc().toIso8601String(),
  };

  factory CookingTimer.fromJson(Map<String, dynamic> json) => CookingTimer(
    notificationId: json['notification_id'] as int,
    label: json['label'] as String,
    totalSeconds: json['total_seconds'] as int,
    pausedSeconds: json['paused_seconds'] as int,
    deadline: DateTime.tryParse(json['deadline']?.toString() ?? ''),
  );
}
