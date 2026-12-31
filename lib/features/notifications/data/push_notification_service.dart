import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:material_ui/material_ui.dart';
import '../../accidents/presentation/accident_detail_screen.dart';
import '../../accidents/presentation/truck_dashboard_screen.dart';
import '../../auth/domain/app_user.dart';

class PushNotificationService {
  PushNotificationService._();

  static final GlobalKey<NavigatorState> navigatorKey =
      GlobalKey<NavigatorState>();

  static StreamSubscription<String>? _tokenSub;
  static StreamSubscription<RemoteMessage>? _openedSub;
  static String? _boundUid;
  static UserRole? _boundRole;
  static String? _currentToken;

  static Future<void> bindUser(AppUser user) async {
    _boundRole = user.role;
    if (_boundUid == user.uid) return;
    _boundUid = user.uid;

    try {
      final messaging = FirebaseMessaging.instance;
      await messaging.requestPermission();
      await _tokenSub?.cancel();
      _tokenSub = messaging.onRegistered.listen((newToken) {
        _currentToken = newToken;
        _saveToken(user.uid, newToken);
      });
      await messaging.register();

      await _openedSub?.cancel();
      _openedSub = FirebaseMessaging.onMessageOpenedApp.listen(_handleTap);

      final initial = await messaging.getInitialMessage();
      if (initial != null) {
        _handleTap(initial);
      }
    } catch (_) {
      // Push notifications are best-effort if Firebase is not configured.
    }
  }

  static Future<void> unbindOnSignOut(String? uid) async {
    _boundUid = null;
    _boundRole = null;
    await _tokenSub?.cancel();
    _tokenSub = null;
    await _openedSub?.cancel();
    _openedSub = null;

    if (uid == null || _currentToken == null) return;
    final token = _currentToken;
    _currentToken = null;
    try {
      await FirebaseFirestore.instance.collection('users').doc(uid).update({
        'fcmTokens': FieldValue.arrayRemove([token]),
      });
    } catch (_) {
      // Ignore cleanup failures during sign-out.
    }
  }

  static Future<void> _saveToken(String uid, String token) async {
    await FirebaseFirestore.instance.collection('users').doc(uid).update({
      'fcmTokens': FieldValue.arrayUnion([token]),
    });
  }

  static void _handleTap(RemoteMessage message) {
    final accidentId = message.data['accidentId']?.toString();
    if (accidentId == null || accidentId.isEmpty) return;

    final nav = navigatorKey.currentState;
    if (nav == null) return;

    if (_boundRole == UserRole.truck) {
      nav.push(
        MaterialPageRoute(
          builder: (_) => TruckJobDetailScreen(accidentId: accidentId),
        ),
      );
    } else {
      nav.push(
        MaterialPageRoute(
          builder: (_) => AccidentDetailScreen(
            accidentId: accidentId,
            viewerRole: _boundRole ?? UserRole.customer,
          ),
        ),
      );
    }
  }
}
