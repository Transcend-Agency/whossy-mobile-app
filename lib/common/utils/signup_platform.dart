import 'package:flutter/foundation.dart';

/// Saved as users/{uid}.signup_platform when the account is created, so the
/// new-member email to support can say where someone signed up. The web app
/// saves "web".
String signupPlatform() =>
    defaultTargetPlatform == TargetPlatform.iOS ? 'ios' : 'android';
