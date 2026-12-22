/// The Firebase project of the community: the values of the web app's js/app/firebase-config.js, its web
/// app's id included (the API key answers apps without a browser, so Android needs no google-services.json).
/// They only name the project; they are not secrets. What protects the data is firebase/firestore.rules and
/// firebase/storage.rules. An empty apiKey keeps the community off; an empty storageBucket, the pictures.
library;

class FirebaseConfig {
  const FirebaseConfig({
    required this.apiKey,
    required this.authDomain,
    required this.projectId,
    required this.storageBucket,
    required this.messagingSenderId,
    required this.appId,
  });

  final String apiKey, authDomain, projectId, storageBucket, messagingSenderId, appId;
}

const firebaseConfig = FirebaseConfig(
  apiKey: 'AIzaSyBGHdtDDiDVjmJ6h2WZG3oVkmsZ47yjAbg',
  authDomain: 'nafas-b1071.firebaseapp.com',
  projectId: 'nafas-b1071',
  storageBucket: 'nafas-b1071.firebasestorage.app',
  messagingSenderId: '338705267597',
  appId: '1:338705267597:web:4918500e1589f64d269bc4',
);

/// The emulators' project (tools/firebase-test, as its e2e.cjs), for builds made with
/// `--dart-define=NAFAS_EMU=<host>`.
const emulatorConfig = FirebaseConfig(
  apiKey: 'demo-key',
  authDomain: '',
  projectId: 'demo-nafas',
  storageBucket: 'demo-nafas.appspot.com',
  messagingSenderId: '1',
  appId: '1:1:web:1',
);
