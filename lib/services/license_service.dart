/// Licenciamento do PeerattV: teste grátis de 3 horas + ativação manual
/// por código vinculada ao aparelho + gestão de LEADS.
///
/// Fluxo do operador (sem backend):
/// 1. Cliente instala o app → tela de ativação mostra o **ID do aparelho**
///    e um botão de WhatsApp com mensagem pré-preenchida (lead capturado).
/// 2. Cliente inicia o **teste grátis de 3 horas** (acesso completo).
/// 3. Terminou? O app é bloqueado até o cliente pagar.
/// 4. Operador abre o painel admin (7 toques no título da tela de ativação
///    + PIN), cola o ID do cliente, escolhe o plano e **gera o código**.
/// 5. Cliente digita o código → licença válida por N dias.
///
/// O código é HMAC-SHA256(SEGREDO, "deviceId|dias") — impossível adivinhar
/// sem o segredo, e verifica offline (sem servidor).
library;

import 'dart:convert';
import 'dart:math' as math;

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// ⚠️ TROQUE pelo WhatsApp do operador (com DDI, só números).
const String kSupportWhatsApp = '5511999999999';

/// PIN do painel administrativo (troque em produção).
const String kAdminPin = '2026';

const String _kSecret = 'PeerattV#Lic#v1#2026#Davidona-free';

/// Duração do teste grátis.
const Duration kTrialDuration = Duration(hours: 3);

class LicenseInfo {
  final String deviceId;
  final int days;
  final String code;
  final DateTime activatedAt;

  const LicenseInfo({
    required this.deviceId,
    required this.days,
    required this.code,
    required this.activatedAt,
  });

  DateTime expiresAt() =>
      activatedAt.add(Duration(days: days));

  Map<String, dynamic> toJson() => {
        'device_id': deviceId,
        'days': days,
        'code': code,
        'activated_at': activatedAt.toIso8601String(),
      };

  static LicenseInfo fromJson(Map<String, dynamic> j) => LicenseInfo(
        deviceId: j['device_id'] as String? ?? '',
        days: j['days'] as int? ?? 0,
        code: j['code'] as String? ?? '',
        activatedAt:
            DateTime.tryParse(j['activated_at'] as String? ?? '') ??
                DateTime.now(),
      );
}

class LeadEntry {
  final String deviceId;
  final DateTime firstSeen;
  final DateTime lastSeen;
  final DateTime? trialStartedAt;

  const LeadEntry({
    required this.deviceId,
    required this.firstSeen,
    required this.lastSeen,
    this.trialStartedAt,
  });

  Map<String, dynamic> toJson() => {
        'device_id': deviceId,
        'first_seen': firstSeen.toIso8601String(),
        'last_seen': lastSeen.toIso8601String(),
        'trial_started_at': trialStartedAt?.toIso8601String(),
      };

  static LeadEntry fromJson(Map<String, dynamic> j) => LeadEntry(
        deviceId: j['device_id'] as String? ?? '',
        firstSeen:
            DateTime.tryParse(j['first_seen'] as String? ?? '') ??
                DateTime.now(),
        lastSeen:
            DateTime.tryParse(j['last_seen'] as String? ?? '') ??
                DateTime.now(),
        trialStartedAt:
            DateTime.tryParse(j['trial_started_at'] as String? ?? ''),
      );
}

class LicenseService {
  static const String _deviceIdKey = 'lic_device_id';
  static const String _trialKey = 'lic_trial_start';
  static const String _licenseKey = 'lic_license_json';
  static const String _leadsKey = 'lic_leads_json';

  final math.Random _rnd = math.Random.secure();

  // ---------------------------------------------------------------------------
  // ID do aparelho
  // ---------------------------------------------------------------------------

  Future<String> getOrCreateDeviceId() async {
    final prefs = await SharedPreferences.getInstance();
    var id = prefs.getString(_deviceIdKey);
    if (id == null || id.isEmpty) {
      id = _generateUuid();
      await prefs.setString(_deviceIdKey, id);
    }
    await _touchLead(id);
    return id;
  }

  String _generateUuid() {
    final b = List<int>.generate(16, (_) => _rnd.nextInt(256));
    b[6] = (b[6] & 0x0f) | 0x40;
    b[8] = (b[8] & 0x3f) | 0x80;
    final hex = b.map((x) => x.toRadixString(16).padLeft(2, '0')).join();
    return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-'
        '${hex.substring(12, 16)}-${hex.substring(16, 20)}-'
        '${hex.substring(20, 32)}';
  }

  // ---------------------------------------------------------------------------
  // Trial de 3 horas
  // ---------------------------------------------------------------------------

  Future<bool> isTrialStarted() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_trialKey) != null;
  }

  Future<DateTime?> trialStartedAt() async {
    final prefs = await SharedPreferences.getInstance();
    return DateTime.tryParse(prefs.getString(_trialKey) ?? '');
  }

  /// Inicia o teste (idempotente) e registra o lead.
  Future<DateTime> startTrial() async {
    final prefs = await SharedPreferences.getInstance();
    final existing = prefs.getString(_trialKey);
    if (existing != null) {
      return DateTime.parse(existing);
    }
    final now = DateTime.now();
    await prefs.setString(_trialKey, now.toIso8601String());
    final deviceId = await getOrCreateDeviceId();
    await _markLeadTrial(deviceId, now);
    return now;
  }

  Future<Duration> trialRemaining(DateTime now) async {
    final start = await trialStartedAt();
    if (start == null) return kTrialDuration;
    final remaining =
        kTrialDuration - now.difference(start);
    return remaining.isNegative ? Duration.zero : remaining;
  }

  Future<bool> isTrialActive(DateTime now) async {
    final remaining = await trialRemaining(now);
    return remaining > Duration.zero;
  }

  // ---------------------------------------------------------------------------
  // Licença (código de ativação)
  // ---------------------------------------------------------------------------

  Future<LicenseInfo?> loadLicense() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_licenseKey);
      if (raw == null) return null;
      return LicenseInfo.fromJson(
          jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }

  /// Licença válida = código confere com ESTE aparelho e não expirou.
  Future<bool> isLicensed(DateTime now) async {
    final lic = await loadLicense();
    if (lic == null) return false;
    if (verifyCode(lic.code, lic.deviceId) != lic.days) return false;
    return now.isBefore(lic.expiresAt());
  }

  /// Ativa com o código recebido do operador. Retorna a licença ou null.
  Future<LicenseInfo?> activate(String code, {DateTime? nowAt}) async {
    final deviceId = await getOrCreateDeviceId();
    final days = verifyCode(code, deviceId);
    if (days == null) return null;
    final now = nowAt ?? DateTime.now();
    final lic = LicenseInfo(
      deviceId: deviceId,
      days: days,
      code: normalizeCode(code),
      activatedAt: now,
    );
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
        _licenseKey, jsonEncode(lic.toJson()));
    await _touchLead(deviceId);
    return lic;
  }

  // ---------------------------------------------------------------------------
  // Código de ativação (gerado no painel admin do operador)
  // ---------------------------------------------------------------------------

  static String _mac(String deviceId, int days) {
    final key = utf8.encode(_kSecret);
    final payload = utf8.encode('$deviceId|$days');
    final h = Hmac(sha256, key).convert(payload).bytes;
    var n = BigInt.zero;
    for (final b in h.take(6)) {
      n = (n << 8) | BigInt.from(b);
    }
    var s = n.toRadixString(36).toUpperCase();
    if (s.length > 10) s = s.substring(0, 10);
    return s.padLeft(10, '0');
  }

  /// Código no formato XXXX-XXXX-XXXX (12 chars base36).
  /// Os 2 primeiros caracteres codificam os dias.
  static String generateCode(String deviceId, int days) {
    final d = days.clamp(1, 1295);
    final daysPart = d.toRadixString(36).toUpperCase().padLeft(2, '0');
    final mac = _mac(deviceId, d);
    final raw = daysPart + mac;
    return '${raw.substring(0, 4)}-${raw.substring(4, 8)}-'
        '${raw.substring(8, 12)}';
  }

  static String normalizeCode(String code) => code
      .replaceAll(RegExp(r'[\s-]'), '')
      .toUpperCase()
      .replaceAllMapped(
          RegExp(r'(.{4})(?=.)'), (m) => '${m.group(1)}-');

  /// Retorna os dias se o código for válido para o aparelho; senão null.
  static int? verifyCode(String code, String deviceId) {
    final clean =
        code.replaceAll(RegExp(r'[\s-]'), '').toUpperCase();
    if (clean.length != 12) return null;
    final days = int.tryParse(clean.substring(0, 2), radix: 36);
    if (days == null || days < 1) return null;
    final expected = _mac(deviceId, days);
    if (expected != clean.substring(2)) return null;
    return days;
  }

  // ---------------------------------------------------------------------------
  // LEADS
  // ---------------------------------------------------------------------------

  Future<List<LeadEntry>> leads() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_leadsKey);
      if (raw == null) return [];
      return (jsonDecode(raw) as List)
          .whereType<Map<String, dynamic>>()
          .map(LeadEntry.fromJson)
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> _touchLead(String deviceId) async {
    final prefs = await SharedPreferences.getInstance();
    final leads = await leads();
    final now = DateTime.now();
    final idx = leads.indexWhere((l) => l.deviceId == deviceId);
    if (idx >= 0) {
      leads[idx] = LeadEntry(
        deviceId: deviceId,
        firstSeen: leads[idx].firstSeen,
        lastSeen: now,
        trialStartedAt: leads[idx].trialStartedAt,
      );
    } else {
      leads.insert(
          0,
          LeadEntry(
              deviceId: deviceId,
              firstSeen: now,
              lastSeen: now));
      if (leads.length > 500) leads.removeLast();
    }
    await prefs.setString(_leadsKey,
        jsonEncode(leads.map((l) => l.toJson()).toList()));
  }

  Future<void> _markLeadTrial(String deviceId, DateTime at) async {
    final prefs = await SharedPreferences.getInstance();
    final leads = await leads();
    final idx = leads.indexWhere((l) => l.deviceId == deviceId);
    if (idx >= 0) {
      leads[idx] = LeadEntry(
        deviceId: deviceId,
        firstSeen: leads[idx].firstSeen,
        lastSeen: at,
        trialStartedAt: at,
      );
      await prefs.setString(_leadsKey,
          jsonEncode(leads.map((l) => l.toJson()).toList()));
    }
  }

  // ---------------------------------------------------------------------------
  // Admin
  // ---------------------------------------------------------------------------

  /// Zera teste e licença deste aparelho (uso do admin/testes).
  Future<void> resetAll() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_trialKey);
    await prefs.remove(_licenseKey);
  }
}
