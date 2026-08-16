import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart' show defaultTargetPlatform, kIsWeb, TargetPlatform;

class DefaultFirebaseOptions {
  static const FirebaseOptions currentPlatform = _web;

  static const FirebaseOptions _web = FirebaseOptions(
    apiKey: 'AIzaSyBkvpDTDXbv7Hbplu_mG2MI1HAi30kxOis',
    appId: '1:38411855007:web:0bc5d8b58656d38617aeaa',
    messagingSenderId: '38411855007',
    projectId: 'flowi-game',
    authDomain: 'flowi-game.firebaseapp.com',
    storageBucket: 'flowi-game.firebasestorage.app',
  );
}
