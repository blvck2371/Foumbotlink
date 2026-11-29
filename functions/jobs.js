/**
 * Rubrique Emploi : ferme les offres arrivées à échéance.
 *
 * L'app masque déjà une offre échue, mais tant que `open` reste vrai elle
 * occupe une place dans les pages de la liste aléatoire. Passage horaire.
 */

const {onSchedule} = require("firebase-functions/v2/scheduler");
const {Timestamp} = require("firebase-admin/firestore");
const logger = require("firebase-functions/logger");

module.exports = function jobs({db}) {
  const closeExpiredJobs = onSchedule("every 60 minutes", async () => {
    let closed = 0;
    for (;;) {
      const snap = await db.collection("jobs")
          .where("open", "==", true)
          .where("endsAt", "<=", Timestamp.now())
          .limit(300)
          .get();
      if (snap.empty) break;
      const batch = db.batch();
      snap.docs.forEach((d) => batch.update(d.ref, {open: false}));
      await batch.commit();
      closed += snap.size;
      if (snap.size < 300) break;
    }
    if (closed) logger.info(`${closed} offre(s) d'emploi clôturée(s)`);
  });

  return {closeExpiredJobs};
};
