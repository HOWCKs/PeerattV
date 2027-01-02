import 'package:flutter/foundation.dart';

import 'kodi_types.dart';

/// Severidade de um evento registrado no diagnóstico do Kodi.
enum KodiDiagnosticSeverity { info, error, crash }

/// Um evento imutável do runtime ou da ponte Kodi.
class KodiDiagnosticEntry {
  const KodiDiagnosticEntry({
    required this.timestamp,
    required this.severity,
    required this.operation,
    required this.code,
    required this.message,
    this.details,
  });

  final DateTime timestamp;
  final KodiDiagnosticSeverity severity;
  final String operation;
  final String code;
  final String message;
  final String? details;

  String get severityLabel => switch (severity) {
        KodiDiagnosticSeverity.info => 'INFO',
        KodiDiagnosticSeverity.error => 'ERRO',
        KodiDiagnosticSeverity.crash => 'CRASH',
      };

  String toText() {
    final suffix = details == null || details!.isEmpty ? '' : '\n  Detalhes: $details';
    return '${timestamp.toIso8601String()} [${severityLabel}] '
        '$operation ($code): $message$suffix';
  }
}

/// Armazena eventos em memória, com limite para não crescer sem controle.
///
/// O store é propositalmente síncrono: a tela Flutter pode usá-lo sem uma carga
/// assíncrona adicional e os testes podem fornecer um relógio determinístico.
class KodiDiagnosticStore extends ChangeNotifier {
  KodiDiagnosticStore({
    int maxEntries = 200,
    DateTime Function()? clock,
  })  : _maxEntries = maxEntries < 1 ? 1 : maxEntries,
        _clock = clock ?? DateTime.now;

  final int _maxEntries;
  final DateTime Function() _clock;
  final List<KodiDiagnosticEntry> _entries = <KodiDiagnosticEntry>[];
  final Set<String> _nativeEventIds = <String>{};

  DateTime? _runtimeStartedAt;
  bool _runtimeAvailable = false;
  String? _lastError;
  bool _disposed = false;

  List<KodiDiagnosticEntry> get entries => List.unmodifiable(_entries);
  DateTime? get runtimeStartedAt => _runtimeStartedAt;
  bool get runtimeAvailable => _runtimeAvailable;
  String? get lastError => _lastError;

  Duration get runtimeUptime {
    final startedAt = _runtimeStartedAt;
    if (startedAt == null) return Duration.zero;
    final elapsed = _clock().difference(startedAt);
    return elapsed.isNegative ? Duration.zero : elapsed;
  }

  String get runtimeStatusLabel {
    if (_runtimeStartedAt == null) return 'Não iniciado';
    return _runtimeAvailable ? 'Respondendo' : 'Inativo ou não verificado';
  }

  void runtimeStarted() {
    _runtimeStartedAt = _clock();
    _runtimeAvailable = false;
    _addEntry(
      severity: KodiDiagnosticSeverity.info,
      operation: 'runtime',
      code: 'runtime_started',
      message: 'Runtime Kodi iniciado.',
    );
    _notifyListeners();
  }

  void runtimeStatus(bool available, {String? message}) {
    final changed = _runtimeAvailable != available;
    _runtimeAvailable = available;
    if (changed || message != null) {
      _addEntry(
        severity: KodiDiagnosticSeverity.info,
        operation: 'runtime',
        code: available ? 'runtime_available' : 'runtime_unavailable',
        message: message ??
            (available
                ? 'JSON-RPC do Kodi respondeu.'
                : 'JSON-RPC do Kodi não respondeu.'),
      );
    }
    _notifyListeners();
  }

  KodiDiagnosticEntry recordError(
    Object error, {
    required String operation,
    Object? details,
  }) {
    final bridgeError = error is KodiBridgeException ? error : null;
    final code = bridgeError?.code ?? error.runtimeType.toString();
    final message = bridgeError?.message ?? error.toString();
    final isCrash = code.toLowerCase().contains('crash') ||
        code.toLowerCase().contains('fatal') ||
        error is Error;
    final severity = isCrash
        ? KodiDiagnosticSeverity.crash
        : KodiDiagnosticSeverity.error;
    _lastError = '$code: $message';
    final detailsText = details?.toString() ?? bridgeError?.data?.toString();
    if (_entries.isNotEmpty) {
      final previous = _entries.last;
      if (previous.operation == operation &&
          previous.code == code &&
          previous.message == message &&
          previous.details == detailsText &&
          previous.severity == severity) {
        return previous;
      }
    }
    final entry = _addEntry(
      severity: severity,
      operation: operation,
      code: code,
      message: message,
      details: detailsText,
      timestamp: _clock(),
    );
    _notifyListeners();
    return entry;
  }

  void recordInfo(
    String operation,
    String message, {
    String code = 'info',
  }) {
    _addEntry(
      severity: KodiDiagnosticSeverity.info,
      operation: operation,
      code: code,
      message: message,
    );
    _notifyListeners();
  }

  /// Merge events persisted by Java/native code in the Android processes.
  ///
  /// Native reports are read non-destructively. The file name is the stable
  /// id, preventing duplicates on every poll and after a process restart.
  void mergeNativeEvents(List<dynamic> events) {
    var changed = false;
    for (final dynamic raw in events) {
      if (raw is! Map) continue;
      final id = raw['id']?.toString();
      if (id == null || id.isEmpty || !_nativeEventIds.add(id)) continue;

      final rawSeverity = raw['severity']?.toString() ?? 'error';
      final severity = rawSeverity == 'crash'
          ? KodiDiagnosticSeverity.crash
          : rawSeverity == 'info'
              ? KodiDiagnosticSeverity.info
              : KodiDiagnosticSeverity.error;
      final timestampValue = raw['timestamp'];
      final timestamp = timestampValue is num
          ? DateTime.fromMillisecondsSinceEpoch(
              timestampValue.toInt(),
              isUtc: true,
            )
          : _clock();
      final operation = raw['operation']?.toString() ?? 'native';
      final message = raw['message']?.toString() ?? 'Evento nativo sem mensagem.';
      final details = raw['details']?.toString();
      _addEntry(
        severity: severity,
        operation: operation,
        code: raw['code']?.toString() ?? operation,
        message: message,
        details: details == null || details.isEmpty ? null : details,
        timestamp: timestamp,
      );
      if (severity != KodiDiagnosticSeverity.info) {
        _lastError = '$operation: $message';
      }
      changed = true;
    }
    if (changed) _notifyListeners();
  }

  String toExportText() {
    final buffer = StringBuffer()
      ..writeln('PeerattV — Diagnóstico Kodi')
      ..writeln('Status: $runtimeStatusLabel')
      ..writeln(
        'Tempo desde a inicialização: ${_formatDuration(runtimeUptime)}',
      )
      ..writeln('Último erro: ${_lastError ?? 'Nenhum erro registrado.'}')
      ..writeln('Eventos: ${_entries.length}');
    for (final entry in _entries) {
      buffer
        ..writeln()
        ..writeln(entry.toText());
    }
    return buffer.toString();
  }

  void clear() {
    _entries.clear();
    _lastError = null;
    _notifyListeners();
  }

  void refresh() {
    _notifyListeners();
  }

  void _notifyListeners() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  KodiDiagnosticEntry _addEntry({
    required KodiDiagnosticSeverity severity,
    required String operation,
    required String code,
    required String message,
    String? details,
    DateTime? timestamp,
  }) {
    final entry = KodiDiagnosticEntry(
      timestamp: timestamp ?? _clock(),
      severity: severity,
      operation: operation,
      code: code,
      message: message,
      details: details,
    );
    _entries.add(entry);
    if (_entries.length > _maxEntries) {
      _entries.removeRange(0, _entries.length - _maxEntries);
    }
    return entry;
  }

  static String _formatDuration(Duration duration) {
    final totalSeconds = duration.inSeconds;
    final hours = totalSeconds ~/ 3600;
    final minutes = (totalSeconds % 3600) ~/ 60;
    final seconds = totalSeconds % 60;
    return '${hours.toString().padLeft(2, '0')}:'
        '${minutes.toString().padLeft(2, '0')}:'
        '${seconds.toString().padLeft(2, '0')}';
  }
}
