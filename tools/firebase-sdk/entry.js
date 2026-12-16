// The parts of the Firebase JS SDK that Nafas uses, bundled into one classic script
// (app/src/main/assets/www/vendor/firebase.js) that sets window.NafasFirebase.
// Auth is set up with initializeAuth and no popup/redirect resolver, so nothing is loaded
// from apis.google.com and no hidden iframe is opened: Nafas only signs in with email + password.
export { initializeApp } from 'firebase/app';
export {
  initializeAuth, indexedDBLocalPersistence, browserLocalPersistence, onAuthStateChanged,
  createUserWithEmailAndPassword, signInWithEmailAndPassword, sendPasswordResetEmail, signOut, connectAuthEmulator,
} from 'firebase/auth';
export {
  initializeFirestore, connectFirestoreEmulator, doc, collection, query, orderBy, limit, where,
  getDoc, getDocs, setDoc, deleteDoc, onSnapshot,
} from 'firebase/firestore';
export { getStorage, connectStorageEmulator, ref, uploadBytes, deleteObject } from 'firebase/storage';
