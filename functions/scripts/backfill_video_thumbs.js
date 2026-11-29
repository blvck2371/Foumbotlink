/**
 * Rattrapage unique : miniatures des vidéos déjà publiées qui n'en ont
 * pas (voir video_thumbs.js). Lancer depuis functions/ :
 *   GOOGLE_CLOUD_PROJECT=foumbotlink node scripts/backfill_video_thumbs.js
 */
const {initializeApp} = require("firebase-admin/app");
const {getFirestore} = require("firebase-admin/firestore");

initializeApp({storageBucket: "foumbotlink.firebasestorage.app"});
const db = getFirestore();
const {fillThumbs} = require("../video_thumbs")({db});

(async () => {
  const snap = await db.collection("posts").get();
  let added = 0;
  for (const doc of snap.docs) {
    added += await fillThumbs(doc.ref);
  }
  console.log(`${snap.size} publications lues, ${added} miniature(s) ajoutée(s)`);
})().catch((e) => {
  console.error(e);
  process.exit(1);
});
