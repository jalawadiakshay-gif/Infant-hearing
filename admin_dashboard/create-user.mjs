// Creates an admin login for the dashboard.
//
// Usage:  node create-user.mjs <email> <password>
//
// Credentials are taken from the command line — never hard-code them here,
// this file is committed to git. Remember to also add the email to
// ADMIN_EMAILS (see .env.local.example) so the API routes accept it.
import { initializeApp } from "firebase/app";
import { getAuth, createUserWithEmailAndPassword } from "firebase/auth";

const [email, password] = process.argv.slice(2);
if (!email || !password) {
  console.error("Usage: node create-user.mjs <email> <password>");
  process.exit(1);
}

// Public Firebase web config (not a secret — access is enforced by rules).
const firebaseConfig = {
  apiKey: "AIzaSyCSt4OyeV0IzPI35ulQ5cQhn1SU_T4DOA0",
  authDomain: "infant-hearing-app.firebaseapp.com",
  projectId: "infant-hearing-app",
  storageBucket: "infant-hearing-app.firebasestorage.app",
  messagingSenderId: "561253836819",
  appId: "1:561253836819:web:e010d24be502513ceb37e6",
};

const auth = getAuth(initializeApp(firebaseConfig));

createUserWithEmailAndPassword(auth, email, password)
  .then((cred) => {
    console.log("User created:", cred.user.email);
    process.exit(0);
  })
  .catch((error) => {
    console.error("Error creating user:", error.message);
    process.exit(1);
  });
