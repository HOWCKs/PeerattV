class EpgProgram {
  final String channelId;
  final String title;
  final String? description;
  final String? category;
  final DateTime start;
  final DateTime end;
  final String? icon;

  const EpgProgram({
    required this.channelId,
    required this.title,
    this.description,
    this.category,
    required this.start,
    required this.end,
    this.icon,
  });

  bool get isLive {
    final now = DateTime.now();
    return now.isAfter(start) && now.isBefore(end);
  }

  bool get isUpcoming {
    return DateTime.now().isBefore(start);
  }

  bool get isPast {
    return DateTime.now().isAfter(end);
  }

  /// Progress from 0.0 to 1.0 of the current program
  double get progress {
    final now = DateTime.now();
    if (now.isBefore(start)) return 0.0;
    if (now.isAfter(end)) return 1.0;
    final totalDuration = end.difference(start).inSeconds;
    if (totalDuration <= 0) return 0.0;
    final elapsed = now.difference(start).inSeconds;
    return (elapsed / totalDuration).clamp(0.0, 1.0);
  }

  int get durationMinutes => end.difference(start).inMinutes;

  int get remainingMinutes {
    final now = DateTime.now();
    if (now.isAfter(end)) return 0;
    if (now.isBefore(start)) return durationMinutes;
    return end.difference(now).inMinutes;
  }

  String get timeRangeFormatted {
    final startHour = start.hour.toString().padLeft(2, '0');
    final startMin = start.minute.toString().padLeft(2, '0');
    final endHour = end.hour.toString().padLeft(2, '0');
    final endMin = end.minute.toString().padLeft(2, '0');
    return '$startHour:$startMin - $endHour:$endMin';
  }

  String get remainingFormatted {
    final rem = remainingMinutes;
    if (rem <= 0) return 'Encerrado';
    if (rem < 60) return 'Restam $rem min';
    final hours = rem ~/ 60;
    final mins = rem % 60;
    return mins > 0 ? 'Restam ${hours}h ${mins}min' : 'Restam ${hours}h';
  }

  factory EpgProgram.fromJson(Map<String, dynamic> json) {
    return EpgProgram(
      channelId: json['channel_id'] as String? ?? json['channel'] as String? ?? '',
      title: json['title'] as String? ?? 'Programação',
      description: json['description'] as String? ?? json['desc'] as String?,
      category: json['category'] as String?,
      start: DateTime.tryParse(json['start'] as String? ?? '') ?? DateTime.now(),
      end: DateTime.tryParse(json['end'] as String? ?? '') ?? DateTime.now().add(const Duration(hours: 1)),
      icon: json['icon'] as String?,
    );
  }

  Map<String, dynamic> toJson() => {
        'channel_id': channelId,
        'title': title,
        'description': description,
        'category': category,
        'start': start.toIso8601String(),
        'end': end.toIso8601String(),
        'icon': icon,
      };
}
