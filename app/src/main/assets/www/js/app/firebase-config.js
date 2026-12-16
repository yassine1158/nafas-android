/* The Firebase project the app uses for the community (Auth + Firestore + Storage), from
   Firebase console → Project settings → Your apps → Web app → SDK setup and configuration → Config.
   These values only name the project; they are not secrets. What protects the data is
   firebase/firestore.rules and firebase/storage.rules.
   - apiKey empty: the community stays off (everything else works).
   - storageBucket empty: no photo uploads (Storage needs the Blaze plan); text posts, stories and
     messages still work. */
window.NAFAS_FIREBASE = window.NAFAS_FIREBASE || {
  apiKey: '',
  authDomain: '',
  projectId: '',
  storageBucket: '',
  messagingSenderId: '',
  appId: '',
};
