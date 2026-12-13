class ChatHint {
  final String en;
  final String zh;

  const ChatHint({required this.en, required this.zh});

  factory ChatHint.fromJson(Map<String, dynamic> json) {
    return ChatHint(
      en: json['en'] as String? ?? '',
      zh: json['zh'] as String? ?? '',
    );
  }
}

class UserFeedback {
  final bool isNatural;
  final String betterExpression;
  final String tip;

  const UserFeedback({
    required this.isNatural,
    required this.betterExpression,
    required this.tip,
  });

  Map<String, dynamic> toJson() => {
        'is_natural': isNatural,
        'better_expression': betterExpression,
        'tip': tip,
      };

  factory UserFeedback.fromJson(Map<String, dynamic> json) {
    return UserFeedback(
      isNatural: json['is_natural'] as bool? ?? true,
      betterExpression: json['better_expression'] as String? ?? '',
      tip: json['tip'] as String? ?? '',
    );
  }
}

class ChatMessage {
  final String id;
  final bool isUser;
  final String textEn;
  final String textZh;
  final UserFeedback? feedback;
  final DateTime createdAt;

  ChatMessage({
    required this.id,
    required this.isUser,
    required this.textEn,
    this.textZh = '',
    this.feedback,
    DateTime? createdAt,
  }) : createdAt = createdAt ?? DateTime.now();

  ChatMessage copyWith({
    UserFeedback? feedback,
    String? textZh,
  }) {
    return ChatMessage(
      id: id,
      isUser: isUser,
      textEn: textEn,
      textZh: textZh ?? this.textZh,
      feedback: feedback ?? this.feedback,
      createdAt: createdAt,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'isUser': isUser,
        'textEn': textEn,
        'textZh': textZh,
        'feedback': feedback?.toJson(),
        'createdAt': createdAt.toIso8601String(),
      };

  factory ChatMessage.fromJson(Map<String, dynamic> json) {
    final fb = json['feedback'];
    return ChatMessage(
      id: json['id'] as String? ?? '',
      isUser: json['isUser'] as bool? ?? false,
      textEn: json['textEn'] as String? ?? '',
      textZh: json['textZh'] as String? ?? '',
      feedback: fb is Map<String, dynamic> ? UserFeedback.fromJson(fb) : null,
      createdAt:
          DateTime.tryParse(json['createdAt'] as String? ?? '') ?? DateTime.now(),
    );
  }
}

class AiTurnResponse {
  final String aiReplyEn;
  final String aiReplyZh;
  final UserFeedback? userFeedback;
  final List<ChatHint> hints;
  final bool goalAchieved;

  const AiTurnResponse({
    required this.aiReplyEn,
    required this.aiReplyZh,
    this.userFeedback,
    required this.hints,
    required this.goalAchieved,
  });
}
