const _searchAccentMap = <String, String>{
  'á': 'a',
  'à': 'a',
  'â': 'a',
  'ä': 'a',
  'ã': 'a',
  'é': 'e',
  'è': 'e',
  'ê': 'e',
  'ë': 'e',
  'í': 'i',
  'ì': 'i',
  'î': 'i',
  'ï': 'i',
  'ó': 'o',
  'ò': 'o',
  'ô': 'o',
  'ö': 'o',
  'õ': 'o',
  'ú': 'u',
  'ù': 'u',
  'û': 'u',
  'ü': 'u',
  'ç': 'c',
  'ñ': 'n',
};

String normalizeRedeCanaisSearchText(String value) {
  final normalized = value.toLowerCase().replaceAllMapped(
        RegExp(r'[à-ÿ]'),
        (match) => _searchAccentMap[match.group(0)] ?? match.group(0)!,
      );
  return normalized.replaceAll(RegExp(r'\s+'), ' ').trim();
}

class RedeCanaisChannel {
  final String id;
  final String name;
  final String? logoUrl;
  final String pageUrl;
  final String? number;
  /// Category explicitly supplied by the source catalog or metadata snapshot.
  final String? category;
  final String? description;
  final String? etv;
  final String? iframeUrl;
  /// Explicitly authorized HLS source. Metadata snapshots never invent this.
  final String? authorizedHlsUrl;
  final bool? verified;

  const RedeCanaisChannel({
    required this.id,
    required this.name,
    required this.pageUrl,
    this.logoUrl,
    this.number,
    this.category,
    this.description,
    this.etv,
    this.iframeUrl,
    this.authorizedHlsUrl,
    this.verified,
  });

  bool get hasKnownCategory => category != null && category!.trim().isNotEmpty;

  String get searchableText => normalizeRedeCanaisSearchText(
        '$name ${number ?? ''} ${category ?? ''} ${description ?? ''} ${etv ?? ''}',
      );

  RedeCanaisChannel copyWith({
    String? id,
    String? name,
    String? logoUrl,
    String? pageUrl,
    String? number,
    String? category,
    String? description,
    String? etv,
    String? iframeUrl,
    String? authorizedHlsUrl,
    bool? verified,
  }) {
    return RedeCanaisChannel(
      id: id ?? this.id,
      name: name ?? this.name,
      logoUrl: logoUrl ?? this.logoUrl,
      pageUrl: pageUrl ?? this.pageUrl,
      number: number ?? this.number,
      category: category ?? this.category,
      description: description ?? this.description,
      etv: etv ?? this.etv,
      iframeUrl: iframeUrl ?? this.iframeUrl,
      authorizedHlsUrl: authorizedHlsUrl ?? this.authorizedHlsUrl,
      verified: verified ?? this.verified,
    );
  }
}
