class Channel {
  final String id;
  final String name;
  final List<String> altNames;
  final String? network;
  final List<String> owners;
  final String country;
  final String? subdivision;
  final String? city;
  final List<String> broadcastArea;
  final List<String> languages;
  final List<String> categories;
  final bool isNsfw;
  final String? launched;
  final String? closed;
  final String? replacedBy;
  final String? website;

  Channel({
    required this.id,
    required this.name,
    required this.altNames,
    this.network,
    required this.owners,
    required this.country,
    this.subdivision,
    this.city,
    required this.broadcastArea,
    required this.languages,
    required this.categories,
    required this.isNsfw,
    this.launched,
    this.closed,
    this.replacedBy,
    this.website,
  });

  factory Channel.fromJson(Map<String, dynamic> json) {
    return Channel(
      id: json['id'] as String? ?? '',
      name: json['name'] as String? ?? 'Unknown',
      altNames: (json['alt_names'] as List?)?.map((e) => e.toString()).toList() ?? [],
      network: json['network'] as String?,
      owners: (json['owners'] as List?)?.map((e) => e.toString()).toList() ?? [],
      country: json['country'] as String? ?? 'XX',
      subdivision: json['subdivision'] as String?,
      city: json['city'] as String?,
      broadcastArea: (json['broadcast_area'] as List?)?.map((e) => e.toString()).toList() ?? [],
      languages: (json['languages'] as List?)?.map((e) => e.toString()).toList() ?? [],
      categories: (json['categories'] as List?)?.map((e) => e.toString()).toList() ?? [],
      isNsfw: json['is_nsfw'] as bool? ?? false,
      launched: json['launched'] as String?,
      closed: json['closed'] as String?,
      replacedBy: json['replaced_by'] as String?,
      website: json['website'] as String?,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'alt_names': altNames,
        'network': network,
        'owners': owners,
        'country': country,
        'subdivision': subdivision,
        'city': city,
        'broadcast_area': broadcastArea,
        'languages': languages,
        'categories': categories,
        'is_nsfw': isNsfw,
        'launched': launched,
        'closed': closed,
        'replaced_by': replacedBy,
        'website': website,
      };

  /// Helper for search
  String get searchableText {
    final buffer = StringBuffer();
    buffer.write(name);
    buffer.write(' ');
    buffer.write(id);
    buffer.write(' ');
    buffer.write(altNames.join(' '));
    buffer.write(' ');
    buffer.write(network ?? '');
    buffer.write(' ');
    buffer.write(country);
    return buffer.toString().toLowerCase();
  }
}
