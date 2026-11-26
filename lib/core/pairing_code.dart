import 'dart:math';

/// 8 символов без похожих (0/O, 1/I).
String generatePairingCode([Random? rng]) {
  const alphabet = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
  final r = rng ?? Random.secure();
  return List.generate(8, (_) => alphabet[r.nextInt(alphabet.length)]).join();
}
