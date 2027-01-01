class AppSettings {
  final String apiBaseUrl;
  final String apiKey;
  final String modelName;
  final String sttApiUrl;
  final String sttApiKey;
  final String sttModel;
  final String level; // A0, A2, B1
  final String themeId; // duo, ocean, teal, midnight, lavender, berry
  final String backgroundPattern; // english_doodle, soft_hills, geo_dots, warm_grid, aurora_glow, none
  final String activeBookId;
  final String activeTutorId;
  final String difficultyMode; // easy, hard
  final String speakingTolerance; // 'Friendly' | 'standard' | 'strict'
  final String ttsMode; // 'unified_us' | 'youdao_us'
  final int preferredKokoroSid; // -1 = follow tutor default, 0..10 = locked native Kokoro voice
  final double defaultSpeechRate;
  final bool blindListening;
  final bool autoPlayAiVoice;
  final bool enableHaptics; // External UI haptics
  final bool enableInternalHaptics; // In-lesson learning haptics
  final bool enableUiClickSound;
  final bool enableSoundEffects;
  // Daily reminder settings
  final bool reminderEnabled;
  final int reminderStartHour;
  final int reminderEndHour;
  final int reminderCount; // 1, 2, or 3
  final bool reminderSmartStop;
  // V6.0 Daily Goal & Offline Bilingual Word Audio
  final int dailyGoalMinutes; // Any custom target minutes (e.g. 5..180)
  final bool enableBilingualWordAudio;
  // V6.2 4-Engine Speech Recognition Selector (each engine saves its own key independently!)
  final String sttProvider; // 'local_sherpa' | 'aliyun' | 'groq' | 'siliconflow'
  final String aliyunSttApiKey;
  final String groqSttApiKey;
  final String siliconflowSttApiKey;

  const AppSettings({
    this.apiBaseUrl = 'https://api.deepseek.com/v1',
    this.apiKey = '',
    this.modelName = 'deepseek-chat',
    this.sttApiUrl = 'https://api.siliconflow.cn/v1/audio/transcriptions',
    this.sttApiKey = '',
    this.sttModel = 'FunAudioLLM/SenseVoiceSmall',
    this.level = 'A0',
    this.themeId = 'duo',
    this.backgroundPattern = 'english_doodle',
    this.activeBookId = 'roadmap_180',
    this.activeTutorId = 'emma',
    this.difficultyMode = 'easy',
    this.speakingTolerance = 'Friendly',
    this.ttsMode = 'unified_us',
    this.preferredKokoroSid = -1,
    this.defaultSpeechRate = 0.46,
    this.blindListening = false,
    this.autoPlayAiVoice = true,
    this.enableHaptics = true,
    this.enableInternalHaptics = true,
    this.enableUiClickSound = true,
    this.enableSoundEffects = true,
    this.reminderEnabled = true,
    this.reminderStartHour = 9,
    this.reminderEndHour = 22,
    this.reminderCount = 2,
    this.reminderSmartStop = true,
    this.dailyGoalMinutes = 20,
    this.enableBilingualWordAudio = true,
    this.sttProvider = 'local_sherpa',
    this.aliyunSttApiKey = '',
    this.groqSttApiKey = '',
    this.siliconflowSttApiKey = '',
  });

  bool get hasApiKey => apiKey.trim().isNotEmpty;
  bool get hasSttKey =>
      sttProvider == 'local_sherpa' ||
      activeCloudSttKey.isNotEmpty ||
      sttApiKey.trim().isNotEmpty;

  String get activeCloudSttKey {
    switch (sttProvider) {
      case 'aliyun':
        return aliyunSttApiKey.trim();
      case 'groq':
        return groqSttApiKey.trim().isNotEmpty
            ? groqSttApiKey.trim()
            : sttApiKey.trim();
      case 'siliconflow':
        return siliconflowSttApiKey.trim().isNotEmpty
            ? siliconflowSttApiKey.trim()
            : sttApiKey.trim();
      default:
        return sttApiKey.trim();
    }
  }
  bool get isHardMode => difficultyMode == 'hard';
  int get speakingPassThreshold {
    switch (speakingTolerance) {
      case 'strict':
        return 82;
      case 'standard':
        return 68;
      case 'Friendly':
      default:
        return 48;
    }
  }

  AppSettings copyWith({
    String? apiBaseUrl,
    String? apiKey,
    String? modelName,
    String? sttApiUrl,
    String? sttApiKey,
    String? sttModel,
    String? level,
    String? themeId,
    String? backgroundPattern,
    String? activeBookId,
    String? activeTutorId,
    String? difficultyMode,
    String? speakingTolerance,
    String? ttsMode,
    int? preferredKokoroSid,
    double? defaultSpeechRate,
    bool? blindListening,
    bool? autoPlayAiVoice,
    bool? enableHaptics,
    bool? enableInternalHaptics,
    bool? enableUiClickSound,
    bool? enableSoundEffects,
    bool? reminderEnabled,
    int? reminderStartHour,
    int? reminderEndHour,
    int? reminderCount,
    bool? reminderSmartStop,
    int? dailyGoalMinutes,
    bool? enableBilingualWordAudio,
    String? sttProvider,
    String? aliyunSttApiKey,
    String? groqSttApiKey,
    String? siliconflowSttApiKey,
  }) {
    return AppSettings(
      apiBaseUrl: apiBaseUrl ?? this.apiBaseUrl,
      apiKey: apiKey ?? this.apiKey,
      modelName: modelName ?? this.modelName,
      sttApiUrl: sttApiUrl ?? this.sttApiUrl,
      sttApiKey: sttApiKey ?? this.sttApiKey,
      sttModel: sttModel ?? this.sttModel,
      level: level ?? this.level,
      themeId: themeId ?? this.themeId,
      backgroundPattern: backgroundPattern ?? this.backgroundPattern,
      activeBookId: activeBookId ?? this.activeBookId,
      activeTutorId: activeTutorId ?? this.activeTutorId,
      difficultyMode: difficultyMode ?? this.difficultyMode,
      speakingTolerance: speakingTolerance ?? this.speakingTolerance,
      ttsMode: ttsMode ?? this.ttsMode,
      preferredKokoroSid: preferredKokoroSid ?? this.preferredKokoroSid,
      defaultSpeechRate: defaultSpeechRate ?? this.defaultSpeechRate,
      blindListening: blindListening ?? this.blindListening,
      autoPlayAiVoice: autoPlayAiVoice ?? this.autoPlayAiVoice,
      enableHaptics: enableHaptics ?? this.enableHaptics,
      enableInternalHaptics:
          enableInternalHaptics ?? this.enableInternalHaptics,
      enableUiClickSound: enableUiClickSound ?? this.enableUiClickSound,
      enableSoundEffects: enableSoundEffects ?? this.enableSoundEffects,
      reminderEnabled: reminderEnabled ?? this.reminderEnabled,
      reminderStartHour: reminderStartHour ?? this.reminderStartHour,
      reminderEndHour: reminderEndHour ?? this.reminderEndHour,
      reminderCount: reminderCount ?? this.reminderCount,
      reminderSmartStop: reminderSmartStop ?? this.reminderSmartStop,
      dailyGoalMinutes: dailyGoalMinutes ?? this.dailyGoalMinutes,
      enableBilingualWordAudio:
          enableBilingualWordAudio ?? this.enableBilingualWordAudio,
      sttProvider: sttProvider ?? this.sttProvider,
      aliyunSttApiKey: aliyunSttApiKey ?? this.aliyunSttApiKey,
      groqSttApiKey: groqSttApiKey ?? this.groqSttApiKey,
      siliconflowSttApiKey: siliconflowSttApiKey ?? this.siliconflowSttApiKey,
    );
  }

  Map<String, dynamic> toJson({bool includeKeys = true}) => {
        'apiBaseUrl': apiBaseUrl,
        'apiKey': includeKeys ? apiKey : '',
        'modelName': modelName,
        'sttApiUrl': sttApiUrl,
        'sttApiKey': includeKeys ? sttApiKey : '',
        'sttModel': sttModel,
        'level': level,
        'themeId': themeId,
        'backgroundPattern': backgroundPattern,
        'activeBookId': activeBookId,
        'activeTutorId': activeTutorId,
        'difficultyMode': difficultyMode,
        'speakingTolerance': speakingTolerance,
        'ttsMode': ttsMode,
        'preferredKokoroSid': preferredKokoroSid,
        'defaultSpeechRate': defaultSpeechRate,
        'blindListening': blindListening,
        'autoPlayAiVoice': autoPlayAiVoice,
        'enableHaptics': enableHaptics,
        'enableInternalHaptics': enableInternalHaptics,
        'enableUiClickSound': enableUiClickSound,
        'enableSoundEffects': enableSoundEffects,
        'reminderEnabled': reminderEnabled,
        'reminderStartHour': reminderStartHour,
        'reminderEndHour': reminderEndHour,
        'reminderCount': reminderCount,
        'reminderSmartStop': reminderSmartStop,
        'dailyGoalMinutes': dailyGoalMinutes,
        'enableBilingualWordAudio': enableBilingualWordAudio,
        'sttProvider': sttProvider,
        'aliyunSttApiKey': includeKeys ? aliyunSttApiKey : '',
        'groqSttApiKey': includeKeys ? groqSttApiKey : '',
        'siliconflowSttApiKey': includeKeys ? siliconflowSttApiKey : '',
      };

  factory AppSettings.fromJson(Map<String, dynamic> json) {
    return AppSettings(
      apiBaseUrl: json['apiBaseUrl'] as String? ?? 'https://api.deepseek.com/v1',
      apiKey: json['apiKey'] as String? ?? '',
      modelName: json['modelName'] as String? ?? 'deepseek-chat',
      sttApiUrl: json['sttApiUrl'] as String? ??
          'https://api.siliconflow.cn/v1/audio/transcriptions',
      sttApiKey: json['sttApiKey'] as String? ?? '',
      sttModel: json['sttModel'] as String? ?? 'FunAudioLLM/SenseVoiceSmall',
      level: json['level'] as String? ?? 'A0',
      themeId: json['themeId'] as String? ?? 'duo',
      backgroundPattern: json['backgroundPattern'] as String? ?? 'english_doodle',
      activeBookId: (json['activeBookId'] as String?) == 'social_core'
          ? 'roadmap_180'
          : (json['activeBookId'] as String? ?? 'roadmap_180'),
      activeTutorId: json['activeTutorId'] as String? ?? 'emma',
      difficultyMode: json['difficultyMode'] as String? ?? 'easy',
      speakingTolerance: json['speakingTolerance'] as String? ?? 'Friendly',
      ttsMode: json['ttsMode'] as String? ?? 'unified_us',
      preferredKokoroSid: json['preferredKokoroSid'] as int? ?? -1,
      defaultSpeechRate: (json['defaultSpeechRate'] as num?)?.toDouble() ?? 0.46,
      blindListening: json['blindListening'] as bool? ?? false,
      autoPlayAiVoice: json['autoPlayAiVoice'] as bool? ?? true,
      enableHaptics: json['enableHaptics'] as bool? ?? true,
      enableInternalHaptics: json['enableInternalHaptics'] as bool? ??
          (json['enableHaptics'] as bool? ?? true),
      enableUiClickSound: json['enableUiClickSound'] as bool? ?? true,
      enableSoundEffects: json['enableSoundEffects'] as bool? ?? true,
      reminderEnabled: json['reminderEnabled'] as bool? ?? true,
      reminderStartHour: json['reminderStartHour'] as int? ?? 9,
      reminderEndHour: json['reminderEndHour'] as int? ?? 22,
      reminderCount: json['reminderCount'] as int? ?? 2,
      reminderSmartStop: json['reminderSmartStop'] as bool? ?? true,
      dailyGoalMinutes: (json['dailyGoalMinutes'] as int? ?? 20).clamp(1, 300),
      enableBilingualWordAudio:
          json['enableBilingualWordAudio'] as bool? ?? true,
      sttProvider: json['sttProvider'] as String? ??
          ((json['sttApiKey'] as String? ?? '').trim().isNotEmpty
              ? ((json['sttApiUrl'] as String? ?? '').contains('groq')
                  ? 'groq'
                  : 'siliconflow')
              : 'local_sherpa'),
      aliyunSttApiKey: json['aliyunSttApiKey'] as String? ?? '',
      groqSttApiKey: (json['groqSttApiKey'] as String?) ??
          ((json['sttApiUrl'] as String? ?? '').contains('groq')
              ? (json['sttApiKey'] as String? ?? '')
              : ''),
      siliconflowSttApiKey: (json['siliconflowSttApiKey'] as String?) ??
          ((json['sttApiUrl'] as String? ?? '').contains('siliconflow')
              ? (json['sttApiKey'] as String? ?? '')
              : ''),
    );
  }
}
