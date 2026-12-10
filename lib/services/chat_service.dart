import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import '../utils/platform_storage.dart';
import '../models/chat_message_model.dart';

class ChatService {
  static final ChatService instance = ChatService._internal();

  static const String _projectId = 'commuteshare-f5297';
  static const String _apiKey = 'AIzaSyBqebWLFmez9WAew2CMJlT3Bgnbvx2liMk';
  static const String _baseUrl =
      'https://firestore.googleapis.com/v1/projects/$_projectId/databases/(default)/documents/chats';

  final List<ChatMessageModel> _localMessages = [];
  final Map<String, List<ChatMessageModel>> _chatRoomCache = {};
  final StreamController<ChatMessageModel> _messageStreamController =
      StreamController<ChatMessageModel>.broadcast();

  Stream<ChatMessageModel> get messageStream => _messageStreamController.stream;

  ChatService() {
    _loadMessagesFromStorage();
  }

  ChatService._internal() {
    _loadMessagesFromStorage();
  }

  void _loadMessagesFromStorage() {
    if (kIsWeb) {
      try {
        final raw = PlatformStorage.getItem('cs_chat_messages');
        if (raw != null && raw.isNotEmpty) {
          final List<dynamic> decoded = jsonDecode(raw);
          for (final item in decoded) {
            final msg = ChatMessageModel.fromMap(Map<String, dynamic>.from(item));
            final idx = _localMessages.indexWhere((m) => m.messageId == msg.messageId);
            if (idx == -1) {
              _localMessages.add(msg);
            } else {
              _localMessages[idx] = msg;
            }
          }
          _rebuildChatRoomCache();
        }
      } catch (e) {
        debugPrint('Error loading chat messages: $e');
      }
    }
  }

  void _persistMessagesToStorage() {
    if (kIsWeb) {
      try {
        // Keep only last 500 messages in storage
        final toSave = _localMessages.length > 500
            ? _localMessages.sublist(_localMessages.length - 500)
            : _localMessages;
        PlatformStorage.setItem(
          'cs_chat_messages',
          jsonEncode(toSave.map((m) => m.toMap()).toList()),
        );
      } catch (e) {
        debugPrint('Error saving chat messages: $e');
      }
    }
  }

  void _rebuildChatRoomCache() {
    _chatRoomCache.clear();
    for (final msg in _localMessages) {
      _chatRoomCache.putIfAbsent(msg.chatRoomId, () => []).add(msg);
    }
    for (final key in _chatRoomCache.keys) {
      _chatRoomCache[key]!.sort((a, b) => a.sentAt.compareTo(b.sentAt));
    }
  }

  String generateChatRoomId(String rideId, String userId1, String userId2) {
    final sorted = [userId1, userId2]..sort();
    return '${rideId}_${sorted[0]}_${sorted[1]}';
  }

  /// Real-time polling stream that yields new message snapshots every [interval]
  Stream<List<ChatMessageModel>> chatStream(
    String chatRoomId, {
    Duration interval = const Duration(milliseconds: 1500),
  }) {
    return Stream.periodic(interval)
        .asyncMap((_) => fetchMessagesForChatRoom(chatRoomId));
  }

  Future<ChatMessageModel> sendMessage({
    required String chatRoomId,
    required String senderId,
    required String senderName,
    required String receiverId,
    required String receiverName,
    required String content,
    String messageType = 'text',
    Map<String, dynamic>? metadata,
  }) async {
    final message = ChatMessageModel(
      messageId:
          'msg_${DateTime.now().millisecondsSinceEpoch}_${math.Random().nextInt(9999)}',
      chatRoomId: chatRoomId,
      senderId: senderId,
      senderName: senderName,
      receiverId: receiverId,
      receiverName: receiverName,
      content: content,
      messageType: messageType,
      sentAt: DateTime.now(),
      metadata: metadata,
    );

    _localMessages.add(message);
    _chatRoomCache.putIfAbsent(chatRoomId, () => []).add(message);
    _persistMessagesToStorage();

    // Broadcast immediately to all active listeners in the app session (0ms delay)
    _messageStreamController.add(message);

    // Push to Firestore REST for cross-device / cross-tab real-time sync
    try {
      final url = '$_baseUrl/${message.messageId}?key=$_apiKey';
      final fields = <String, dynamic>{
        'messageId': {'stringValue': message.messageId},
        'chatRoomId': {'stringValue': message.chatRoomId},
        'senderId': {'stringValue': message.senderId},
        'senderName': {'stringValue': message.senderName},
        'receiverId': {'stringValue': message.receiverId},
        'receiverName': {'stringValue': message.receiverName},
        'content': {'stringValue': message.content},
        'messageType': {'stringValue': message.messageType},
        'sentAt': {'stringValue': message.sentAt.toIso8601String()},
        'isRead': {'booleanValue': false},
      };
      await http.patch(
        Uri.parse(url),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'fields': fields}),
      ).timeout(const Duration(seconds: 4));
    } catch (e) {
      debugPrint('Error sending chat message to Firestore: $e');
    }

    return message;
  }

  List<ChatMessageModel> getMessagesForChatRoom(String chatRoomId) {
    _loadMessagesFromStorage();
    return List.unmodifiable(_chatRoomCache[chatRoomId] ?? []);
  }

  Future<List<ChatMessageModel>> fetchMessagesForChatRoom(String chatRoomId) async {
    _loadMessagesFromStorage();

    // Try fetching from Firestore REST
    try {
      final url = '$_baseUrl?pageSize=100&key=$_apiKey';
      final resp = await http.get(Uri.parse(url)).timeout(const Duration(seconds: 3));
      if (resp.statusCode == 200) {
        final data = jsonDecode(resp.body) as Map<String, dynamic>;
        final docs = data['documents'] as List<dynamic>? ?? [];
        bool hasChanges = false;
        for (final d in docs) {
          final fields = (d as Map<String, dynamic>)['fields'] as Map<String, dynamic>? ?? {};
          final roomId = fields['chatRoomId']?['stringValue'] ?? '';
          if (roomId == chatRoomId) {
            final msg = ChatMessageModel(
              messageId: fields['messageId']?['stringValue'] ?? '',
              chatRoomId: roomId,
              senderId: fields['senderId']?['stringValue'] ?? '',
              senderName: fields['senderName']?['stringValue'] ?? '',
              receiverId: fields['receiverId']?['stringValue'] ?? '',
              receiverName: fields['receiverName']?['stringValue'] ?? '',
              content: fields['content']?['stringValue'] ?? '',
              messageType: fields['messageType']?['stringValue'] ?? 'text',
              sentAt: DateTime.tryParse(fields['sentAt']?['stringValue'] ?? '') ?? DateTime.now(),
              isRead: fields['isRead']?['booleanValue'] == true,
            );
            final idx = _localMessages.indexWhere((m) => m.messageId == msg.messageId);
            if (idx == -1) {
              _localMessages.add(msg);
              hasChanges = true;
            } else if (_localMessages[idx].isRead != msg.isRead ||
                _localMessages[idx].content != msg.content) {
              _localMessages[idx] = msg;
              hasChanges = true;
            }
          }
        }
        if (hasChanges) {
          _rebuildChatRoomCache();
          _persistMessagesToStorage();
        }
      }
    } catch (e) {
      debugPrint('Error fetching chat messages: $e');
    }

    return getMessagesForChatRoom(chatRoomId);
  }

  int getUnreadCount(String chatRoomId, String userId) {
    final messages = _chatRoomCache[chatRoomId] ?? [];
    return messages.where((m) => m.receiverId == userId && !m.isRead).length;
  }

  void markAsRead(String chatRoomId, String userId) {
    final messages = _chatRoomCache[chatRoomId];
    if (messages == null) return;
    for (int i = 0; i < messages.length; i++) {
      if (messages[i].receiverId == userId && !messages[i].isRead) {
        messages[i] = messages[i].copyWith(isRead: true);
        final globalIdx = _localMessages.indexWhere((m) => m.messageId == messages[i].messageId);
        if (globalIdx != -1) {
          _localMessages[globalIdx] = messages[i];
        }
        _updateMessageReadInFirestore(messages[i].messageId);
      }
    }
    _persistMessagesToStorage();
  }

  void _updateMessageReadInFirestore(String messageId) async {
    try {
      final url = '$_baseUrl/$messageId?updateMask.fieldPaths=isRead&key=$_apiKey';
      await http.patch(
        Uri.parse(url),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'fields': {
            'isRead': {'booleanValue': true},
          }
        }),
      ).timeout(const Duration(seconds: 3));
    } catch (_) {}
  }

  /// Get list of unique chat rooms for a user (with last message preview)
  List<Map<String, dynamic>> getChatRoomsForUser(String userId) {
    _loadMessagesFromStorage();
    final rooms = <String, Map<String, dynamic>>{};
    for (final msg in _localMessages) {
      if (msg.senderId == userId || msg.receiverId == userId) {
        final existing = rooms[msg.chatRoomId];
        if (existing == null || msg.sentAt.isAfter(existing['lastMessageAt'] as DateTime)) {
          rooms[msg.chatRoomId] = {
            'chatRoomId': msg.chatRoomId,
            'lastMessage': msg.content,
            'lastMessageAt': msg.sentAt,
            'otherUserName': msg.senderId == userId ? msg.receiverName : msg.senderName,
            'otherUserId': msg.senderId == userId ? msg.receiverId : msg.senderId,
            'unreadCount': getUnreadCount(msg.chatRoomId, userId),
          };
        }
      }
    }
    final result = rooms.values.toList();
    result.sort((a, b) => (b['lastMessageAt'] as DateTime).compareTo(a['lastMessageAt'] as DateTime));
    return result;
  }
}
