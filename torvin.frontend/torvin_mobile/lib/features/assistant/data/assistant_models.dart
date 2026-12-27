/// Vrste izvora, iste kao `AssistantSourceTypes` na serveru.
abstract final class AssistantSourceTypes {
  static const String card = 'Kartica';
  static const String transaction = 'Transakcija';
  static const String recipient = 'Primalac';
}

/// Podatak korisnika na osnovu kojeg je odgovor nastao. `id` je zapis koji dugme otvara i nikad se ne prikazuje.
class AssistantSource {
  const AssistantSource({required this.type, required this.description, this.id});

  final String type;
  final String description;
  final int? id;

  factory AssistantSource.fromJson(Map<String, dynamic> json) => AssistantSource(
        type: json['type'] as String,
        description: json['description'] as String,
        id: json['id'] as int?,
      );
}

/// Poruka aktivnog razgovora.
class ChatMessage {
  const ChatMessage({required this.fromUser, required this.content, required this.sources});

  final bool fromUser;
  final String content;
  final List<AssistantSource> sources;

  factory ChatMessage.fromJson(Map<String, dynamic> json) => ChatMessage(
        fromUser: json['role'] == 'User',
        content: json['content'] as String,
        sources: [
          for (final source in json['sources'] as List<dynamic>)
            AssistantSource.fromJson(source as Map<String, dynamic>),
        ],
      );
}
