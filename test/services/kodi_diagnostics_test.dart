import 'package:flutter_test/flutter_test.dart';
import 'package:peerattv/services/kodi/kodi_diagnostics.dart';
import 'package:peerattv/services/kodi/kodi_types.dart';

void main() {
  test('registrar runtime, causa e exportação com tempo determinístico', () {
    var now = DateTime.utc(2026, 1, 1, 12);
    final store = KodiDiagnosticStore(clock: () => now);

    store.runtimeStarted();
    now = now.add(const Duration(seconds: 65));
    store.runtimeStatus(true);
    store.recordError(
      const KodiBridgeException(
        'network',
        'O Kodi não respondeu.',
        <String, dynamic>{'status': 503},
      ),
      operation: 'listVideoAddons',
    );

    expect(store.runtimeStatusLabel, 'Respondendo');
    expect(store.runtimeUptime, const Duration(seconds: 65));
    expect(store.lastError, 'network: O Kodi não respondeu.');
    expect(store.entries.last.operation, 'listVideoAddons');

    final exported = store.toExportText();
    expect(exported, contains('Status: Respondendo'));
    expect(exported, contains('00:01:05'));
    expect(exported, contains('network: O Kodi não respondeu.'));
    expect(exported, contains('503'));

    store.clear();
    expect(store.entries, isEmpty);
    expect(store.lastError, isNull);
  });

  test('mescla eventos nativos uma única vez e exporta a causa do crash', () {
    final store = KodiDiagnosticStore();
    final event = <String, dynamic>{
      'id': 'crash-10-1-11.log',
      'timestamp': 1767225600000,
      'severity': 'crash',
      'operation': 'native_signal',
      'message': 'Crash nativo: SIGSEGV (sinal 11)',
      'details': 'signal=SIGSEGV\npc=0x1234',
      'source': 'native',
    };

    store.mergeNativeEvents(<dynamic>[event]);
    store.mergeNativeEvents(<dynamic>[event]);

    expect(store.entries, hasLength(1));
    expect(store.entries.single.severity, KodiDiagnosticSeverity.crash);
    expect(store.lastError, contains('SIGSEGV'));
    expect(store.toExportText(), contains('pc=0x1234'));
  });

  test('limita a quantidade de eventos para não crescer sem controle', () {
    final store = KodiDiagnosticStore(maxEntries: 2);
    store.recordInfo('one', 'primeiro');
    store.recordInfo('two', 'segundo');
    store.recordInfo('three', 'terceiro');

    expect(store.entries, hasLength(2));
    expect(store.entries.first.operation, 'two');
    expect(store.entries.last.operation, 'three');
  });
}
