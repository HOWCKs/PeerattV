/// Sistema de configuração de add-ons Kodi (`resources/settings.xml`)
/// + construtor de URLs Xtream (M3U/EPG/player_api).
///
/// Estratégia "arquitetura Kodi, implementação própria": interpretamos o
/// formato declarativo do settings.xml (v1 e o essencial do v2) e
/// renderizamos um formulário nativo Flutter. Com os valores preenchidos
/// (servidor/usuário/senha), construímos as URLs de playlist Xtream e
/// importamos no Gerenciador de M3U — sem executar Python.
library;

import 'package:xml/xml.dart';

import 'kodi_repo_service.dart';

/// Um campo declarado no settings.xml.
class KodiSettingField {
  final String id;
  final String type; // text, bool, enum, labelenum, number, lsep, sep, action...
  final String label;
  final String? defaultValue;
  final List<String> values; // opções de enum/labelenum
  final bool hidden; // option="hidden" → campo de senha

  const KodiSettingField({
    required this.id,
    required this.type,
    required this.label,
    this.defaultValue,
    this.values = const [],
    this.hidden = false,
  });

  bool get isEditable =>
      type != 'lsep' && type != 'sep' && type != 'action' && id.isNotEmpty;

  bool get isChoice => type == 'enum' || type == 'labelenum';
}

/// Conjunto de campos de um settings.xml.
class KodiSettingsTemplate {
  final List<KodiSettingField> fields;

  const KodiSettingsTemplate({required this.fields});

  bool get hasEditable => fields.any((f) => f.isEditable);

  KodiSettingField? field(String id) {
    for (final f in fields) {
      if (f.id == id) return f;
    }
    return null;
  }
}

/// Heurísticas de rótulos usados por add-ons IPTV brasileiros.
class _FieldHints {
  static final user = RegExp(r'user|usu[áa]rio|login|client', caseSensitive: false);
  static final password =
      RegExp(r'pass|senha', caseSensitive: false);
  static final host = RegExp(
      r'host|server|servidor|dns|url|site|endere|portal|painel|dns',
      caseSensitive: false);
  static final port = RegExp(r'port|porta', caseSensitive: false);
  static final domain = RegExp(
      r'^[a-z0-9]([a-z0-9-]*[a-z0-9])?(\.[a-z0-9]([a-z0-9-]*[a-z0-9])?)+(:\d{2,5})?$',
      caseSensitive: false);
}

/// Candidato Xtream detectado nas configurações.
class XtreamCandidate {
  final String scheme;
  final String host;
  final String port;
  final String username;
  final String password;

  const XtreamCandidate({
    required this.scheme,
    required this.host,
    required this.port,
    required this.username,
    required this.password,
  });

  String get base {
    final p = port.isNotEmpty && port != '80' ? ':$port' : '';
    return '$scheme://$host$p';
  }

  String m3uUrl() => Uri.parse('$base/get.php').replace(queryParameters: {
        'username': username,
        'password': password,
        'type': 'm3u_plus',
        'output': 'ts',
      }).toString();

  String playerApiUrl() => Uri.parse('$base/player_api.php')
      .replace(queryParameters: {
        'username': username,
        'password': password,
      }).toString();

  String epgUrl() => Uri.parse('$base/xmltv.php')
      .replace(queryParameters: {
        'username': username,
        'password': password,
      }).toString();
}

/// Resultado da detecção: candidatos Xtream + URLs prontas (get.php direto).
class XtreamDetection {
  final List<XtreamCandidate> candidates;
  final List<Uri> directUrls;

  const XtreamDetection({
    required this.candidates,
    required this.directUrls,
  });

  bool get isEmpty => candidates.isEmpty && directUrls.isEmpty;
}

/// Faz o parse de um settings.xml (formato Kodi v1; essencial do v2).
KodiSettingsTemplate parseKodiSettingsXml(String xml) {
  final fields = <KodiSettingField>[];
  XmlDocument doc;
  try {
    doc = XmlDocument.parse(xml);
  } catch (_) {
    return KodiSettingsTemplate(fields: const []);
  }

  final version = doc.rootElement.getAttribute('version') ?? '1';

  if (version == '2') {
    for (final el in doc.findAllElements('setting')) {
      final id = el.getAttribute('id')?.trim() ?? '';
      final type = el.getAttribute('type')?.trim() ?? 'text';
      if (id.isEmpty) continue;
      if (el.getAttribute('visible') == 'false') continue;

      final labelEl = el.findElements('label').isNotEmpty
          ? el.findElements('label').first.innerText.trim()
          : '';
      final defaultEl = el.findElements('default').isNotEmpty
          ? el.findElements('default').first.innerText.trim()
          : null;

      final options = <String>[];
      for (final opt in el.findAllElements('option')) {
        final v = opt.findElements('value').isNotEmpty
            ? opt.findElements('value').first.innerText.trim()
            : opt.innerText.trim();
        if (v.isNotEmpty) options.add(v);
      }

      fields.add(KodiSettingField(
        id: id,
        type: type,
        label: _resolveLabel(labelEl, id),
        defaultValue: defaultEl,
        values: options,
        hidden: el.getAttribute('secret') == 'true' ||
            (el.getAttribute('option') ?? '').contains('hidden'),
      ));
    }
    return KodiSettingsTemplate(fields: fields);
  }

  // Formato v1 (o dominante nos add-ons IPTV BR).
  for (final el in doc.findAllElements('setting')) {
    final id = el.getAttribute('id')?.trim() ?? '';
    final type = el.getAttribute('type')?.trim() ?? 'text';
    if (el.getAttribute('visible') == 'false') continue;

    final rawLabel = el.getAttribute('label')?.trim() ?? '';
    String? defaultValue = el.getAttribute('default')?.trim();
    if (defaultValue != null && defaultValue.isEmpty) defaultValue = null;

    var values = <String>[];
    final valuesAttr = el.getAttribute('values')?.trim() ?? '';
    if (valuesAttr.isNotEmpty) {
      values = valuesAttr.split('|').map((v) => v.trim()).toList();
    }

    // Em `enum` o default é o ÍNDICE da opção; convertemos para o valor.
    if (type == 'enum' && values.isNotEmpty && defaultValue != null) {
      final idx = int.tryParse(defaultValue);
      if (idx != null && idx >= 0 && idx < values.length) {
        defaultValue = values[idx];
      }
    }

    fields.add(KodiSettingField(
      id: id,
      type: type,
      label: _resolveLabel(rawLabel, id),
      defaultValue: defaultValue,
      values: values,
      hidden: (el.getAttribute('option') ?? '').contains('hidden'),
    ));
  }

  return KodiSettingsTemplate(fields: fields);
}

/// Remove BBCode; rótulos vazios ou que são id de localização ("30000")
/// viram o id do campo formatado.
String _resolveLabel(String rawLabel, String id) {
  var label = KodiRepoService.stripBbCode(rawLabel);
  if (label.isEmpty || RegExp(r'^\d+$').hasMatch(label)) {
    final pretty = id
        .replaceAll(RegExp(r'[_\-]+'), ' ')
        .trim();
    label = pretty.isEmpty ? id : pretty[0].toUpperCase() + pretty.substring(1);
  }
  return label;
}

/// Detecta candidatos Xtream a partir dos valores preenchidos.
XtreamDetection findXtreamCandidates(
  Map<String, String> values,
  List<KodiSettingField> fields,
) {
  final directUrls = <Uri>[];
  final candidates = <XtreamCandidate>[];

  String? username;
  String? password;
  final hosts = <({String scheme, String host, String port})>[];
  String? explicitPort;

  for (final field in fields) {
    if (!field.isEditable) continue;
    final value = (values[field.id] ?? field.defaultValue ?? '').trim();
    if (value.isEmpty) continue;

    final probe = '${field.id} ${field.label}';

    if (value.contains('get.php') || value.contains('player_api')) {
      final uri = Uri.tryParse(value);
      if (uri != null && (uri.scheme == 'http' || uri.scheme == 'https')) {
        directUrls.add(uri);
      }
      continue;
    }

    if (_FieldHints.user.hasMatch(probe) && !_FieldHints.password.hasMatch(probe)) {
      username ??= value;
      continue;
    }
    if (_FieldHints.password.hasMatch(probe)) {
      password ??= value;
      continue;
    }
    if (_FieldHints.port.hasMatch(probe) && RegExp(r'^\d{2,5}$').hasMatch(value)) {
      explicitPort ??= value;
      continue;
    }

    // Host por URL completa?
    if (value.contains('://')) {
      final uri = Uri.tryParse(value);
      if (uri != null &&
          (uri.scheme == 'http' || uri.scheme == 'https') &&
          uri.host.isNotEmpty) {
        hosts.add((
          scheme: uri.scheme,
          host: uri.host,
          port: uri.hasPort ? uri.port.toString() : (explicitPort ?? '')
        ));
        continue;
      }
    }

    // Host por domínio solto?
    if (_FieldHints.domain.hasMatch(value)) {
      String scheme = 'http';
      String host = value;
      String port = '';
      if (value.contains(':')) {
        final parts = value.split(':');
        host = parts.first;
        port = parts.last;
      }
      if (host.toLowerCase().endsWith('.onion')) scheme = 'http';
      hosts.add((scheme: scheme, host: host, port: port));
    }
  }

  // Varredura adicional: qualquer valor que pareça domínio e não foi role.
  if (hosts.isEmpty) {
    for (final field in fields) {
      if (!field.isEditable) continue;
      final value = (values[field.id] ?? '').trim();
      if (value.isEmpty) continue;
      if (_FieldHints.domain.hasMatch(value)) {
        String port = '';
        var host = value;
        if (value.contains(':')) {
          final parts = value.split(':');
          host = parts.first;
          port = parts.last;
        }
        hosts.add((scheme: 'http', host: host, port: port));
      }
    }
  }

  if (username != null && password != null) {
    final seen = <String>{};
    for (final h in hosts) {
      final port = h.port.isNotEmpty ? h.port : (explicitPort ?? '');
      final key = '${h.scheme}://${h.host}:$port/$username';
      if (seen.contains(key)) continue;
      seen.add(key);
      candidates.add(XtreamCandidate(
        scheme: h.scheme,
        host: h.host,
        port: port,
        username: username,
        password: password,
      ));
    }
  }

  return XtreamDetection(candidates: candidates, directUrls: directUrls);
}
