import 'dart:convert';

import 'package:flutter/services.dart';

import '../models/rede_canais_channel.dart';

const String redeCanaisSnapshotAsset = 'assets/rede_canais_catalog.json';

Future<List<RedeCanaisChannel>> loadRedeCanaisSnapshot() async {
  final source = await rootBundle.loadString(redeCanaisSnapshotAsset);
  return parseRedeCanaisSnapshot(source);
}

List<RedeCanaisChannel> parseRedeCanaisSnapshot(String source) {
  final data = jsonDecode(source) as List<dynamic>;
  return data.map((item) {
    final json = item as Map<String, dynamic>;
    return RedeCanaisChannel(
      id: json['id'] as String? ?? '',
      name: json['name'] as String? ?? '',
      number: json['number'] as String?,
      category: json['category'] as String?,
      description: json['description'] as String?,
      logoUrl: json['logoUrl'] as String?,
      pageUrl: json['pageUrl'] as String? ?? '',
      etv: json['etv'] as String?,
      iframeUrl: json['iframeUrl'] as String?,
      authorizedHlsUrl: json['authorizedHlsUrl'] as String?,
      verified: json['verified'] as bool?,
    );
  }).where((channel) {
    return channel.id.isNotEmpty && channel.name.isNotEmpty && channel.pageUrl.isNotEmpty;
  }).toList();
}
