class ChatMessageModel {
  final String id;
  final String conversationId;
  final String senderId;
  final String messageType; // text, image, system
  final String messageText;
  final String? attachmentUrl;
  final bool isRead;
  final DateTime createdAt;
  final String? senderName;

  const ChatMessageModel({
    required this.id,
    required this.conversationId,
    required this.senderId,
    this.messageType = 'text',
    required this.messageText,
    this.attachmentUrl,
    this.isRead = false,
    required this.createdAt,
    this.senderName,
  });

  factory ChatMessageModel.fromJson(Map<String, dynamic> json) {
    final senderObj = json['sender'];
    return ChatMessageModel(
      id: json['id']?.toString() ?? '',
      conversationId: json['conversation_id']?.toString() ?? '',
      senderId: json['sender_id']?.toString() ?? '',
      messageType: json['message_type']?.toString() ?? 'text',
      messageText: json['message_text']?.toString() ?? '',
      attachmentUrl: json['attachment_url']?.toString(),
      isRead: json['is_read'] == true,
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'].toString()) ?? DateTime.now()
          : DateTime.now(),
      senderName: senderObj is Map
          ? senderObj['full_name']?.toString()
          : json['sender_name']?.toString(),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'conversation_id': conversationId,
        'sender_id': senderId,
        'message_type': messageType,
        'message_text': messageText,
        'attachment_url': attachmentUrl,
        'is_read': isRead,
        'created_at': createdAt.toIso8601String(),
      };

  ChatMessageModel copyWith({bool? isRead}) {
    return ChatMessageModel(
      id: id,
      conversationId: conversationId,
      senderId: senderId,
      messageType: messageType,
      messageText: messageText,
      attachmentUrl: attachmentUrl,
      isRead: isRead ?? this.isRead,
      createdAt: createdAt,
      senderName: senderName,
    );
  }
}
