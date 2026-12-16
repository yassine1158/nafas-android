/* The Firebase project the app uses for the community (Auth + Firestore + Storage), from
   Firebase console → Project settings → Your apps → Web app → SDK setup and configuration → Config.
   These values only name the project; they are not secrets. What protects the data is
   firebase/firestore.rules and firebase/storage.rules.
   - apiKey empty: the community stays off (everything else works).
   - storageBucket empty: no photo uploads (Storage needs the Blaze plan); text posts, stories and
     messages still work. */
window.NAFAS_FIREBASE = window.NAFAS_FIREBASE || {
  apiKey: 'AIzaSyBGHdtDDiDVjmJ6h2WZG3oVkmsZ47yjAbg',
  authDomain: 'nafas-b1071.firebaseapp.com',
  projectId: 'nafas-b1071',
  storageBucket: 'nafas-b1071.firebasestorage.app',
  messagingSenderId: '338705267597',
  appId: '1:338705267597:web:4918500e1589f64d269bc4',
};
