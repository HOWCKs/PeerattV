import 'package:flutter_test/flutter_test.dart';
import 'package:peerattv/services/license_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('LicenseService — device ID', () {
    test('gera uma vez e mantém estável', () async {
      final svc = LicenseService();
      final id1 = await svc.getOrCreateDeviceId();
      final id2 = await svc.getOrCreateDeviceId();
      expect(id1, isNotEmpty);
      expect(id1, id2);
      expect(id1.length, 36); // formato uuid
    });
  });

  group('LicenseService — trial de 3 horas', () {
    test('não iniciado → inativo; após iniciar → ativo por 3h', () async {
      final svc = LicenseService();
      // Sem 'now' passado antes do início: o getOrCreateDeviceId dentro de
      // startTrial cria um lead com DateTime.now(), e o isTrialActive usa o
      // trialStarted real. O cenário "não iniciado" é verificado apenas
      // por isTrialStarted.
      expect(await svc.isTrialStarted(), isFalse);

      final start = await svc.startTrial();
      expect(start.isAfter(
              DateTime.now().subtract(const Duration(seconds: 5))),
          isTrue);
      expect(await svc.isTrialStarted(), isTrue);
      expect(await svc.isTrialActive(DateTime.now()), isTrue);

      // +2h59m ainda ativo (dentro da janela de 3h)
      expect(
          await svc
              .isTrialActive(DateTime.now().add(const Duration(minutes: 179))),
          isTrue);
      // +3h01m encerrado
      expect(
          await svc
              .isTrialActive(DateTime.now().add(const Duration(minutes: 181))),
          isFalse);
    });

    test('startTrial é idempotente (não renova)', () async {
      final svc = LicenseService();
      final t1 = await svc.startTrial();
      final t2 = await svc.startTrial();
      expect(t1, t2);
    });

    test('trialRemaining cessa em zero', () async {
      final svc = LicenseService();
      final start = await svc.startTrial();
      final remaining = await svc
          .trialRemaining(start.add(const Duration(hours: 5)));
      expect(remaining, Duration.zero);
    });
  });

  group('LicenseService — código de ativação', () {
    test('generate/verify roundtrip com device válido', () {
      const device = 'abcd1234-5678-90ef-ghij-klmnopqrstuv';
      final code = LicenseService.generateCode(device, 30);
      expect(code.length, 14); // 12 + 2 traços
      expect(LicenseService.verifyCode(code, device), 30);
    });

    test('dias diferentes geram códigos diferentes', () {
      const device = 'device-x';
      final c30 = LicenseService.generateCode(device, 30);
      final c90 = LicenseService.generateCode(device, 90);
      expect(c30, isNot(c90));
      expect(LicenseService.verifyCode(c90, device), 90);
    });

    test('código de outro aparelho não valida', () {
      const deviceA = 'device-aaaa';
      const deviceB = 'device-bbbb';
      final code = LicenseService.generateCode(deviceA, 30);
      expect(LicenseService.verifyCode(code, deviceB), isNull);
    });

    test('código adulterado não valida', () {
      const device = 'device-x';
      final valid = LicenseService.generateCode(device, 30);
      final broken = valid.endsWith('9')
          ? '${valid.substring(0, valid.length - 1)}8'
          : '${valid.substring(0, valid.length - 1)}9';
      expect(broken, isNot(valid));
      expect(LicenseService.verifyCode(broken, device), isNull);
    });

    test('normalizeCode aceita com/sem traços e minúsculas', () {
      const device = 'device-x';
      final code = LicenseService.generateCode(device, 7);
      final loose = code.toLowerCase().replaceAll('-', ' ');
      expect(LicenseService.verifyCode(loose, device), 7);
      expect(LicenseService.normalizeCode(loose), code);
    });
  });

  group('LicenseService — ativação e expiração', () {
    test('activate persiste e isLicensed respeita expiração', () async {
      final svc = LicenseService();
      final device = await svc.getOrCreateDeviceId();
      final code = LicenseService.generateCode(device, 30);

      final now = DateTime(2026, 9, 1, 12);
      final lic = await svc.activate(code, nowAt: now);
      expect(lic, isNotNull);
      expect(lic!.days, 30);

      expect(await svc.isLicensed(now), isTrue);
      expect(
          await svc.isLicensed(now.add(const Duration(days: 29))), isTrue);
      expect(
          await svc.isLicensed(now.add(const Duration(days: 31))), isFalse);
    });

    test('activate com código inválido retorna null', () async {
      final svc = LicenseService();
      await svc.getOrCreateDeviceId();
      final lic = await svc.activate('AAAA-BBBB-CCCC');
      expect(lic, isNull);
    });

    test('resetAll zera trial e licença', () async {
      final svc = LicenseService();
      await svc.startTrial();
      final device = await svc.getOrCreateDeviceId();
      await svc.activate(LicenseService.generateCode(device, 30));
      expect(await svc.isTrialStarted(), isTrue);

      await svc.resetAll();
      expect(await svc.isTrialStarted(), isFalse);
      expect(await svc.loadLicense(), isNull);
    });
  });

  group('LicenseService — LEADS', () {
    test('lead criado no primeiro acesso e marcado no trial', () async {
      final svc = LicenseService();
      await svc.getOrCreateDeviceId();
      var leads = await svc.leads();
      expect(leads.length, 1);
      expect(leads.first.trialStartedAt, isNull);

      await svc.startTrial();
      leads = await svc.leads();
      expect(leads.first.trialStartedAt, isNotNull);
    });
  });
}
