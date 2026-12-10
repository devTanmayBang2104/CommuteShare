class ChatMessageModel {
  final String messageId;
  final String chatRoomId; // rideId or bookingId based
  final String senderId;
  final String senderName;
  final String receiverId;
  final String receiverName;
  final String content;
  final String messageType; // 'text', 'location', 'system', 'sos'
  final DateTime sentAt;
  final bool isRead;
  final Map<String, dynamic>? metadata; // for location coords, etc.

  ChatMessageModel({
    required this.messageId,
    required this.chatRoomId,
    required this.senderId,
    required this.senderName,
    required this.receiverId,
    required this.receiverName,
    required this.content,
    this.messageType = 'text',
    required this.sentAt,
    this.isRead = false,
    this.metadata,
  });

  Map<String, dynamic> toMap() {
    final map = <String, dynamic>{
      'messageId': messageId,
      'chatRoomId': chatRoomId,
      'senderId': senderId,
      'senderName': senderName,
      'receiverId': receiverId,
      'receiverName': receiverName,
      'content': content,
      'messageType': messageType,
      'sentAt': sentAt.toIso8601String(),
      'isRead': isRead,
    };
    if (metadata != null) {
      map['metadata'] = metadata;
    }
    return map;
  }

  factory ChatMessageModel.fromMap(Map<String, dynamic> map, {String? docId}) {
    return ChatMessageModel(
      messageId: docId ?? map['messageId'] ?? '',
      chatRoomId: map['chatRoomId'] ?? '',
      senderId: map['senderId'] ?? '',
      senderName: map['senderName'] ?? '',
      receiverId: map['receiverId'] ?? '',
      receiverName: map['receiverName'] ?? '',
      content: map['content'] ?? '',
      messageType: map['messageType'] ?? 'text',
      sentAt: map['sentAt'] != null
          ? DateTime.tryParse(map['sentAt']) ?? DateTime.now()
          : DateTime.now(),
      isRead: map['isRead'] == true,
      metadata: map['metadata'] is Map
          ? Map<String, dynamic>.from(map['metadata'])
          : null,
    );
  }

  ChatMessageModel copyWith({
    String? messageId,
    String? chatRoomId,
    String? senderId,
    String? senderName,
    String? receiverId,
    String? receiverName,
    String? content,
    String? messageType,
    DateTime? sentAt,
    bool? isRead,
    Map<String, dynamic>? metadata,
  }) {
    return ChatMessageModel(
      messageId: messageId ?? this.messageId,
      chatRoomId: chatRoomId ?? this.chatRoomId,
      senderId: senderId ?? this.senderId,
      senderName: senderName ?? this.senderName,
      receiverId: receiverId ?? this.receiverId,
      receiverName: receiverName ?? this.receiverName,
      content: content ?? this.content,
      messageType: messageType ?? this.messageType,
      sentAt: sentAt ?? this.sentAt,
      isRead: isRead ?? this.isRead,
      metadata: metadata ?? this.metadata,
    );
  }
}
