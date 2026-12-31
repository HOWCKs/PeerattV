class RedeCanaisChannel {
  final String id;
  final String name;
  final String? logoUrl;
  final String pageUrl;
  final String? number;
  /// Category explicitly supplied by the source catalog, when available.
  final String? category;

  const RedeCanaisChannel({
    required this.id,
    required this.name,
    required this.pageUrl,
    this.logoUrl,
    this.number,
    this.category,
  });

  bool get hasKnownCategory => category != null && category!.trim().isNotEmpty;

  String get searchableText =>
      '$name ${number ?? ''} ${category ?? ''}'.toLowerCase();
}
