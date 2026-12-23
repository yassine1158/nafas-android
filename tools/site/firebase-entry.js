// The parts of the Firebase JS SDK that the website's delete page uses, bundled by build.cjs into one classic
// script (firebase.js) that sets window.NafasFirebase. Firestore is the lite one (plain requests, no live
// updates: the page only reads and deletes). Auth keeps nothing in the browser (in-memory) and loads
// nothing from apis.google.com: the page only signs in with an email and a password, deletes, and signs out.
export { initializeApp } from 'firebase/app';
export {
  initializeAuth, inMemoryPersistence, connectAuthEmulator, signInWithEmailAndPassword, sendPasswordResetEmail,
  deleteUser, signOut,
} from 'firebase/auth';
export { initializeFirestore, connectFirestoreEmulator, doc, getDoc, deleteDoc } from 'firebase/firestore/lite';
export { getStorage, connectStorageEmulator, ref, listAll, deleteObject } from 'firebase/storage';
