/// Um add-on de vídeo instalado e habilitado no runtime Kodi.
class KodiAddon {
  const KodiAddon({
    required this.id,
    required this.name,
    this.version = '',
    this.enabled = true,
    this.installed = true,
  });

  final String id;
  final String name;
  final String version;
  final bool enabled;
  final bool installed;

  factory KodiAddon.fromJson(Map<String, dynamic> json) {
    final rawId = json['addonid'] ?? json['id'];
    if (rawId is! String || rawId.trim().isEmpty) {
      throw const FormatException('Resposta Kodi sem addonid.');
    }

    final rawName = json['name'] ?? json['label'];
    final rawVersion = json['version'];
    return KodiAddon(
      id: rawId as String,
      name: rawName is String && rawName.isNotEmpty ? rawName : rawId,
      version: rawVersion is String ? rawVersion : '',
      enabled: json['enabled'] is bool ? json['enabled'] as bool : true,
      installed: json['installed'] is bool
          ? json['installed'] as bool
          : true,
    );
  }
}

/// Erro de comunicação, runtime ou validação da ponte Kodi.
class KodiBridgeException implements Exception {
  const KodiBridgeException(this.code, this.message, [this.data]);

  final String code;
  final String message;
  final Object? data;

  @override
  String toString() => 'Kodi ($code): $message';
}
