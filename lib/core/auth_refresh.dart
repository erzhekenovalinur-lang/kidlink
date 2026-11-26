import 'package:flutter/foundation.dart';

/// Увеличивается, когда нужно перечитать пользователя (например, после подтверждения email).
final ValueNotifier<int> authRefresh = ValueNotifier<int>(0);
