import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:peerattv/screens/kodi_host_screen.dart';
import 'package:peerattv/services/kodi/kodi_bridge.dart';

class _FakeKodiBridge implements KodiBridgeContract {
  bool available = false;
  Object? startError;
  Object? listError;
  Object? stopError;
  int availabilityCalls = 0;
  int listCalls = 0;
  int stopCalls = 0;
  final List<String> openedAddons = <String>[];

  @override
  Future<void> start() async {
    final error = startError;
    if (error != null) throw error;
    available = true;
  }

  @override
  Future<bool> isAvailable() async {
    availabilityCalls++;
    return available;
  }

  @override
  Future<List<KodiAddon>> listVideoAddons() async {
    listCalls++;
    final error = listError;
    if (error != null) throw error;
    return <KodiAddon>[
      const KodiAddon(
        id: 'plugin.video.Exemplo',
        name: 'Exemplo Kodi',
        version: '1.0.0',
      ),
    ];
  }

  @override
  Future<void> openAddon(String addonId) async {
    openedAddons.add(addonId);
  }

  @override
  Future<bool> stopVideoPlayback() async {
    stopCalls++;
    final error = stopError;
    if (error != null) throw error;
    return true;
  }

  @override
  void dispose() {}
}

void main() {
  testWidgets('tela executa verificar, listar, abrir add-on e parar player',
      (tester) async {
    final bridge = _FakeKodiBridge();
    await tester.pumpWidget(
      MaterialApp(home: KodiHostScreen(bridge: bridge)),
    );

    await tester.tap(find.text('Verificar runtime'));
    await tester.pumpAndSettle();
    expect(bridge.availabilityCalls, 1);
    expect(find.textContaining('não respondeu'), findsOneWidget);

    bridge.available = true;
    await tester.tap(find.text('Verificar runtime'));
    await tester.pumpAndSettle();
    expect(find.textContaining('respondendo'), findsOneWidget);

    await tester.ensureVisible(find.text('Listar add-ons instalados'));
    await tester.tap(find.text('Listar add-ons instalados'));
    await tester.pumpAndSettle();

    expect(bridge.listCalls, 1);
    expect(find.text('Exemplo Kodi'), findsOneWidget);

    await tester.ensureVisible(find.text('Exemplo Kodi'));
    await tester.tap(find.text('Exemplo Kodi'));
    await tester.pumpAndSettle();
    expect(bridge.openedAddons, <String>['plugin.video.Exemplo']);

    await tester.ensureVisible(find.text('Parar player'));
    await tester.tap(find.text('Parar player'));
    await tester.pumpAndSettle();
    expect(bridge.stopCalls, 1);
    expect(
      find.text('Comando de parada enviado ao player de vídeo.'),
      findsOneWidget,
    );
  });

  testWidgets('ações exibem erros reais quando o runtime está ausente',
      (tester) async {
    const error = KodiBridgeException(
      'network',
      'O runtime Kodi não respondeu.',
    );
    final bridge = _FakeKodiBridge()
      ..listError = error
      ..stopError = error;
    await tester.pumpWidget(
      MaterialApp(home: KodiHostScreen(bridge: bridge)),
    );

    await tester.ensureVisible(find.text('Listar add-ons instalados'));
    await tester.tap(find.text('Listar add-ons instalados'));
    await tester.pumpAndSettle();
    expect(bridge.listCalls, 1);
    expect(
      find.textContaining('network: O runtime Kodi não respondeu.'),
      findsWidgets,
    );

    await tester.ensureVisible(find.text('Parar player'));
    await tester.tap(find.text('Parar player'));
    await tester.pumpAndSettle();
    expect(bridge.stopCalls, 1);
    expect(
      find.textContaining('network: O runtime Kodi não respondeu.'),
      findsWidgets,
    );
  });

  testWidgets('tela mostra erro real quando o runtime está ausente',
      (tester) async {
    final bridge = _FakeKodiBridge()
      ..startError = const KodiBridgeException(
        'kodi_runtime_missing',
        'O runtime Kodi oficial não está empacotado neste APK.',
      );
    await tester.pumpWidget(
      MaterialApp(home: KodiHostScreen(bridge: bridge)),
    );

    await tester.tap(find.text('Abrir Kodi'));
    await tester.pumpAndSettle();

    expect(
      find.textContaining('kodi_runtime_missing'),
      findsWidgets,
    );
    expect(find.textContaining('não está empacotado'), findsWidgets);
  });
}
