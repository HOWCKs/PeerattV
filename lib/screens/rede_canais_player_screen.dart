import 'package:flutter/material.dart';

import '../models/rede_canais_channel.dart';
import '../services/rede_canais_service.dart';
import 'grade_canais_player_screen.dart';

/// Compatibility wrapper for callers of the previous player name.
class RedeCanaisPlayerScreen extends StatelessWidget {
  final RedeCanaisChannel channel;
  final RedeCanaisService? service;

  const RedeCanaisPlayerScreen({
    super.key,
    required this.channel,
    this.service,
  });

  @override
  Widget build(BuildContext context) => GradeCanaisPlayerScreen(
        channel: channel,
        service: service,
      );
}
