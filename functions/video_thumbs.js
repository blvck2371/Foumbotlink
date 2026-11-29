/**
 * Miniatures des vidéos du fil.
 *
 * L'app fabrique la miniature sur le téléphone avant l'envoi, mais pas
 * depuis le site (le navigateur ne sait pas l'extraire), et l'extraction
 * peut aussi échouer sur un appareil. Une vidéo sans miniature s'affiche
 * alors en noir dans le fil. Ce trigger rattrape ces cas : pour chaque
 * vidéo d'une publication sans `thumbUrl`, il extrait une image à 1 s avec
 * ffmpeg, l'enregistre à côté de la vidéo et l'inscrit dans le document.
 *
 * Son écriture redéclenche le trigger, qui s'arrête là : plus rien ne
 * manque. Une extraction ratée est marquée (`thumbFailed`) pour ne pas
 * boucler.
 */

const {onDocumentWritten} = require("firebase-functions/v2/firestore");
const {getStorage, getDownloadURL} = require("firebase-admin/storage");
const logger = require("firebase-functions/logger");
const {execFile} = require("node:child_process");
const {promisify} = require("node:util");
const fs = require("node:fs/promises");
const os = require("node:os");
const path = require("node:path");

const run = promisify(execFile);

/**
 * Chemin Storage d'une URL de téléchargement Firebase
 * (`…/o/<chemin encodé>?alt=media…`), ou null.
 *
 * @param {string} url
 * @return {?string}
 */
function storagePathOf(url) {
  const m = /\/o\/([^?]+)/.exec(url || "");
  return m ? decodeURIComponent(m[1]) : null;
}

/**
 * Les vidéos d'un document : la liste `videos`, ou l'ancien format à une
 * seule vidéo (`videoUrl`, `videoThumbUrl`).
 *
 * @param {object} data
 * @return {{list: Array<object>, legacy: boolean}}
 */
function videosOf(data) {
  if (Array.isArray(data.videos) && data.videos.length) {
    return {list: data.videos, legacy: false};
  }
  if (typeof data.videoUrl === "string" && data.videoUrl) {
    return {
      list: [{
        url: data.videoUrl,
        thumbUrl: data.videoThumbUrl || null,
        thumbFailed: data.videoThumbFailed === true,
      }],
      legacy: true,
    };
  }
  return {list: [], legacy: false};
}

/**
 * Une vidéo à qui il manque sa miniature.
 *
 * @param {object} v
 * @return {boolean}
 */
const needsThumb = (v) =>
  v && typeof v.url === "string" && v.url && !v.thumbUrl &&
  v.thumbFailed !== true;

/**
 * Extrait une image de la vidéo et l'enregistre à côté d'elle.
 *
 * @param {string} videoPath Chemin Storage de la vidéo.
 * @return {Promise<string>} URL de téléchargement de la miniature.
 */
async function makeThumb(videoPath) {
  const ffmpeg = require("ffmpeg-static");
  const bucket = getStorage().bucket();
  const dir = await fs.mkdtemp(path.join(os.tmpdir(), "thumb-"));
  const input = path.join(dir, "in");
  const output = path.join(dir, "thumb.jpg");
  try {
    await bucket.file(videoPath).download({destination: input});
    // 1 s : la première image d'une vidéo filmée au téléphone est souvent
    // noire. Une vidéo plus courte : on retente au début.
    const grab = (at) => run(ffmpeg, [
      "-y", "-ss", at, "-i", input, "-frames:v", "1",
      "-vf", "scale='min(720,iw)':-2", "-q:v", "4", output,
    ]);
    await grab("1").catch(() => null);
    const ok = await fs.stat(output).then((s) => s.size > 0, () => false);
    if (!ok) await grab("0");

    const thumbPath = videoPath.replace(/\.[^./]+$/, "") + "_thumb.jpg";
    const file = bucket.file(thumbPath);
    await bucket.upload(output, {
      destination: thumbPath,
      metadata: {contentType: "image/jpeg",
        cacheControl: "public, max-age=31536000"},
    });
    return await getDownloadURL(file);
  } finally {
    await fs.rm(dir, {recursive: true, force: true});
  }
}

module.exports = function videoThumbs({db}) {
  /**
   * Complète les miniatures manquantes d'un document.
   *
   * @param {FirebaseFirestore.DocumentReference} ref
   * @return {Promise<number>} miniatures ajoutées
   */
  async function fillThumbs(ref) {
    const snap = await ref.get();
    if (!snap.exists) return 0;
    const {list, legacy} = videosOf(snap.data());
    if (!list.some(needsThumb)) return 0;

    const results = await Promise.all(list.map(async (v) => {
      if (!needsThumb(v)) return v;
      const videoPath = storagePathOf(v.url);
      if (!videoPath) return {...v, thumbFailed: true};
      try {
        return {...v, thumbUrl: await makeThumb(videoPath)};
      } catch (err) {
        logger.warn(`Miniature impossible pour ${videoPath}`, err);
        return {...v, thumbFailed: true};
      }
    }));

    // Écrit seulement si la liste n'a pas bougé entre-temps (l'auteur
    // peut avoir modifié sa publication pendant l'extraction).
    let added = 0;
    await db.runTransaction(async (tx) => {
      const fresh = await tx.get(ref);
      if (!fresh.exists) return;
      const now = videosOf(fresh.data());
      const same = now.list.length === list.length &&
        now.list.every((v, i) => v.url === list[i].url);
      if (!same) return;
      added = results.filter((v, i) =>
        v.thumbUrl && !list[i].thumbUrl).length;
      const first = results[0];
      const update = {
        videoThumbUrl: first.thumbUrl || null,
      };
      if (legacy) {
        if (first.thumbFailed) update.videoThumbFailed = true;
      } else {
        update.videos = results;
      }
      tx.update(ref, update);
    });
    return added;
  }

  const thumbPostVideos = onDocumentWritten({
    document: "posts/{postId}",
    memory: "1GiB",
    timeoutSeconds: 300,
  }, async (event) => {
    const after = event.data && event.data.after;
    if (!after || !after.exists) return;
    if (!videosOf(after.data()).list.some(needsThumb)) return;
    const added = await fillThumbs(after.ref);
    if (added) {
      logger.info(`${added} miniature(s) ajoutée(s) à ${event.params.postId}`);
    }
  });

  return {thumbPostVideos, fillThumbs};
};
