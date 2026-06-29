import "package:firebase_core/firebase_core.dart";
import "package:flutter/foundation.dart";

class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    if (kIsWeb) {
      return const FirebaseOptions(
        apiKey: "AIzaSyBh0ifx5UFFcfS49ZbHaSI4uqSUSgASyV4",
        appId: "1:163630425497:web:8c57e62d476831d1c01f08", // مثال افتراضي لـ Web ID
        messagingSenderId: "163630425497",
        projectId: "bis-hub-e7515",
        authDomain: "bis-hub-e7515.firebaseapp.com",
        storageBucket: "bis-hub-e7515.firebasestorage.app",
      );
    }
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return const FirebaseOptions(
          apiKey: "AIzaSyBh0ifx5UFFcfS49ZbHaSI4uqSUSgASyV4",
          appId: "1:163630425497:android:5b25c5c794acc374c01f08",
          messagingSenderId: "163630425497",
          projectId: "bis-hub-e7515",
          storageBucket: "bis-hub-e7515.firebasestorage.app",
        );
      case TargetPlatform.iOS:
        return const FirebaseOptions(
          apiKey: "AIzaSyCy9vT2PYwsXYesZvP4DInLMVMqK8GUNSQ",
          appId: "1:713820712137:ios:4f13ad2e36a1412765b118",
          messagingSenderId: "713820712137",
          projectId: "bis-hub-3a9f1",
          storageBucket: "bis-hub-3a9f1.firebasestorage.app",
          iosBundleId: "com.example.bisAlazhar",
          iosClientId:
              "713820712137-uslvpnig02prrur5gh35hv1cl5edqobo.apps.googleusercontent.com",
        );
      case TargetPlatform.macOS:
        return const FirebaseOptions(
          apiKey: "AIzaSyBh0ifx5UFFcfS49ZbHaSI4uqSUSgASyV4",
          appId: "1:163630425497:android:5b25c5c794acc374c01f08",
          messagingSenderId: "163630425497",
          projectId: "bis-hub-e7515",
          storageBucket: "bis-hub-e7515.firebasestorage.app",
        );
      default:
        return const FirebaseOptions(
          apiKey: "AIzaSyBh0ifx5UFFcfS49ZbHaSI4uqSUSgASyV4",
          appId: "1:163630425497:android:5b25c5c794acc374c01f08",
          messagingSenderId: "163630425497",
          projectId: "bis-hub-e7515",
          storageBucket: "bis-hub-e7515.firebasestorage.app",
        );
    }
  }
}
