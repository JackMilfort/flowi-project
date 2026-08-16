import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

class AuthService extends ChangeNotifier {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  
  User? _user;
  bool _isLoading = false;
  
  bool get isAuthenticated => _user != null;
  bool get isLoading => _isLoading;
  User? get user => _user;
  String? get userId => _user?.uid;

  AuthService() {
    _auth.authStateChanges().listen((user) {
      _user = user;
      notifyListeners();
    });
  }

  Future<bool> signInAnonymously() async {
    try {
      _isLoading = true;
      notifyListeners();
      
      final credential = await _auth.signInAnonymously();
      _user = credential.user;
      
      if (_user != null) {
        await _initializeUserDocument(_user!.uid);
      }
      
      _isLoading = false;
      notifyListeners();
      return true;
    } catch (e) {
      _isLoading = false;
      notifyListeners();
      print('Error en login anónimo: $e');
      return false;
    }
  }

  Future<void> _initializeUserDocument(String uid) async {
    final docRef = _firestore.collection('users').doc(uid);
    final doc = await docRef.get();
    
    if (!doc.exists) {
      await docRef.set({
        'level': 1,
        'currentXP': 0.0,
        'totalSavings': 0,
        'streakDays': 0,
        'lastSaveDate': null,
        'avatarSkin': 'default',
        'createdAt': FieldValue.serverTimestamp(),
      });
    }
  }

  Future<void> signOut() async {
    await _auth.signOut();
    _user = null;
    notifyListeners();
  }

  Future<void> saveProgress({
    required int level,
    required double currentXP,
    required int totalSavings,
    required int streakDays,
    required DateTime? lastSaveDate,
    required String avatarSkin,
  }) async {
    if (_user == null) return;
    
    await _firestore.collection('users').doc(_user!.uid).set({
      'level': level,
      'currentXP': currentXP,
      'totalSavings': totalSavings,
      'streakDays': streakDays,
      'lastSaveDate': lastSaveDate?.toIso8601String(),
      'avatarSkin': avatarSkin,
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  Future<Map<String, dynamic>?> loadProgress() async {
    if (_user == null) return null;
    
    final doc = await _firestore.collection('users').doc(_user!.uid).get();
    if (doc.exists) {
      final data = doc.data()!;
      return {
        'level': data['level'] ?? 1,
        'currentXP': (data['currentXP'] ?? 0.0).toDouble(),
        'totalSavings': data['totalSavings'] ?? 0,
        'streakDays': data['streakDays'] ?? 0,
        'lastSaveDate': data['lastSaveDate'] != null 
            ? DateTime.parse(data['lastSaveDate']) 
            : null,
        'avatarSkin': data['avatarSkin'] ?? 'default',
      };
    }
    return null;
  }
}
