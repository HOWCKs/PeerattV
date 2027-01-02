import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:peerattv/models/channel.dart';
import 'package:peerattv/models/epg_program.dart';
import 'package:peerattv/models/enriched_channel.dart';
import 'package:peerattv/providers/epg_provider.dart';
import 'package:peerattv/services/epg_service.dart';
import 'package:peerattv/widgets/epg_timeline_sheet.dart';
import 'package:provider/provider.dart';

class _StubEpgService extends EpgService {
  _StubEpgService(this._result)
      : super(
          client: MockClient(
            (request) async => http.Response('[]', 200),
          ),
        );

  final Future<List<EpgProgram>> Function() _result;

  @override
  Future<List<EpgProgram>> getEpgForChannel(
    String channelId, {
    String? channelName,
    List<String>? categories,
  }) {
    return _result();
  }
}

void main() {
  testWidgets('empty EPG result stops showing the loading state',
      (WidgetTester tester) async {
    final channel = Channel(
      id: 'channel.test',
      name: 'Canal Teste',
      altNames: const [],
      owners: const [],
      country: 'BR',
      broadcastArea: const [],
      languages: const [],
      categories: const [],
      isNsfw: false,
    );
    final enrichedChannel = EnrichedChannel(
      channel: channel,
      streams: const [],
    );
    final result = Completer<List<EpgProgram>>();
    final provider = EpgProvider(
      service: _StubEpgService(() => result.future),
    );

    try {
      final loading = provider.loadEpgForChannel(channel.id);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ChangeNotifierProvider.value(
              value: provider,
              child: SizedBox(
                width: 400,
                height: 600,
                child: EpgTimelineSheet(enrichedChannel: enrichedChannel),
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.text('Carregando grade de programação...'), findsOneWidget);

      result.complete(const []);
      await loading;
      await tester.pump();

      expect(find.text('Carregando grade de programação...'), findsNothing);
      expect(
        find.text('Nenhuma programação disponível para este canal.'),
        findsOneWidget,
      );
    } finally {
      provider.dispose();
    }
  });
}
