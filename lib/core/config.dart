/// ICE-серверы для WebRTC.
/// В одной сети хватает STUN. Если по мобильному интернету звук не идёт,
/// добавьте TURN-сервер (см. README, раздел «TURN»).
const List<Map<String, dynamic>> iceServers = [
  {
    'urls': [
      'stun:stun.l.google.com:19302',
      'stun:stun1.l.google.com:19302',
    ],
  },
  // Пример TURN (раскомментируйте и подставьте свои данные):
  // {
  //   'urls': ['turn:YOUR_TURN_HOST:3478'],
  //   'username': 'USER',
  //   'credential': 'PASSWORD',
  // },
];

/// Сколько родитель ждёт ответа ребёнка.
const Duration requestTimeout = Duration(seconds: 60);

/// Сколько ждём восстановления связи, прежде чем завершить сеанс.
const Duration disconnectGrace = Duration(seconds: 15);
