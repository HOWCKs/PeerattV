/// Portão de licença: enquanto o trial estiver ativo ou houver licença
/// válida, mostra o app; senão, mostra a tela de ativação.
library;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/license_provider.dart';
import '../screens/activation_screen.dart';

class LicenseGate extends StatefulWidget {
  final Widget child;

  const LicenseGate({super.key, required this.child});

  @override
  State<LicenseGate> createState() => _LicenseGateState();
}

class _LicenseGateState extends State<LicenseGate> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<LicenseProvider>().load();
    });
  }

  @override
  Widget build(BuildContext context) {
    final status = context.watch<LicenseProvider>().status;
    switch (status) {
      case LicenseStatus.checking:
        return const Scaffold(
          backgroundColor: Color(0xFF121212),
          body: Center(child: CircularProgressIndicator()),
        );
      case LicenseStatus.locked:
        return const ActivationScreen();
      case LicenseStatus.unlocked:
        return widget.child;
    }
  }
}
