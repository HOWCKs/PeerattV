class RedeCanaisChannel {
  final String id;
  final String name;
  final String? logoUrl;
  final String pageUrl;
  final String? number;

  const RedeCanaisChannel({
    required this.id,
    required this.name,
    required this.pageUrl,
    this.logoUrl,
    this.number,
  });

  String get searchableText => '$name ${number ?? ''}'.toLowerCase();
}
