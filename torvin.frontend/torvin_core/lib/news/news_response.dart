/// Obavijest administracije (`NewsResponse` na backendu), ista za korisnika i administratora.
class NewsResponse {
  const NewsResponse({
    required this.id,
    required this.title,
    required this.content,
    required this.imageUrl,
    required this.publishedAt,
    required this.isPublished,
    required this.authorName,
  });

  factory NewsResponse.fromJson(Map<String, dynamic> json) => NewsResponse(
    id: json['id'] as int,
    title: json['title'] as String,
    content: json['content'] as String,
    imageUrl: json['imageUrl'] as String,
    publishedAt: DateTime.parse(json['publishedAt'] as String).toUtc(),
    isPublished: json['isPublished'] as bool,
    authorName: json['authorName'] as String,
  );

  final int id;
  final String title;
  final String content;

  /// Putanja slike na API-ju. Mijenja se sa svakom izmjenom obavijesti, pa se nova slika ne zamijeni starom.
  final String imageUrl;
  final DateTime publishedAt;

  /// `false` dok je objava zakazana.
  final bool isPublished;
  final String authorName;
}
