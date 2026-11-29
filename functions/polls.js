/**
 * Sondages des structures certifiées.
 *
 * Le client n'écrit qu'un bulletin `posts/{postId}/votes/{uid}`
 * ({optionId, votedAt}) ; les règles Firestore garantissent un seul
 * bulletin par personne, définitif, pour un choix existant et avant la
 * clôture. Ce trigger reporte chaque bulletin dans le décompte porté par
 * la publication (`poll.counts.<optionId>`, `poll.totalVotes`) — un champ
 * que seul le serveur peut écrire.
 */

const {onDocumentCreated} = require("firebase-functions/v2/firestore");
const {FieldValue} = require("firebase-admin/firestore");
const logger = require("firebase-functions/logger");

module.exports = function polls({db}) {
  const onPollVote = onDocumentCreated(
      "posts/{postId}/votes/{voterUid}",
      async (event) => {
        const vote = event.data && event.data.data();
        const {postId, voterUid} = event.params;
        const optionId = vote && vote.optionId;
        if (typeof optionId !== "string") return;

        const postRef = db.doc(`posts/${postId}`);
        try {
          await db.runTransaction(async (tx) => {
            const post = await tx.get(postRef);
            const poll = post.exists ? post.data().poll : null;
            // Défense en profondeur : les règles ont déjà vérifié tout ça.
            if (!poll || !Array.isArray(poll.optionIds) ||
                !poll.optionIds.includes(optionId)) {
              return;
            }
            tx.update(postRef, {
              [`poll.counts.${optionId}`]: FieldValue.increment(1),
              "poll.totalVotes": FieldValue.increment(1),
            });
          });
        } catch (err) {
          logger.error(`Décompte du vote ${voterUid} sur ${postId} échoué`,
              err);
        }
      });

  return {onPollVote};
};
