const functions = require("firebase-functions");
const admin = require("firebase-admin");
const { InferenceClient } = require("@huggingface/inference");
const { v4: uuidv4 } = require("uuid");

admin.initializeApp();

const db = admin.firestore();
const bucket = admin.storage().bucket();

function buildStoragePath(stallId, itemId) {
  return `stalls/${stallId}/menuItems/${itemId}_ai.jpg`;
}

// Create a Firebase-style download URL using a download token.
// Server-side Admin SDK does not have getDownloadURL(), so we store a token and build the URL.
// This limitation is documented widely. :contentReference[oaicite:6]{index=6}
function buildDownloadUrl(bucketName, objectPath, token) {
  const encodedPath = encodeURIComponent(objectPath);
  return `https://firebasestorage.googleapis.com/v0/b/${bucketName}/o/${encodedPath}?alt=media&token=${token}`;
}

exports.generateMenuItemImage = functions.firestore
  .document("stalls/{stallId}/menuItems/{itemId}")
  .onUpdate(async (change, context) => {
    const after = change.after.data();
    const before = change.before.data();

    // Only react when entering generating state
    if (!after) return null;
    if (after.imageSource !== "ai") return null;
    if (after.imageStatus !== "generating") return null;

    // Prevent loops if it was already generating
    if (before && before.imageStatus === "generating") return null;

    const stallId = context.params.stallId;
    const itemId = context.params.itemId;

    const prompt = (after.aiPrompt || "").trim();
    if (!prompt) {
      await change.after.ref.update({
        imageStatus: "failed",
      });
      return null;
    }

    const hfToken = functions.config().hf && functions.config().hf.token;
    if (!hfToken) {
      await change.after.ref.update({
        imageStatus: "failed",
      });
      return null;
    }

    const client = new InferenceClient(hfToken);

    try {
      // Text-to-image task using SDXL model :contentReference[oaicite:7]{index=7}
      const blob = await client.textToImage({
        model: "stabilityai/stable-diffusion-xl-base-1.0",
        inputs: prompt,
      });

      // Convert Blob to Buffer for upload :contentReference[oaicite:8]{index=8}
      const arrayBuffer = await blob.arrayBuffer();
      const buffer = Buffer.from(arrayBuffer);

      const objectPath = buildStoragePath(stallId, itemId);
      const file = bucket.file(objectPath);

      const token = uuidv4();

      await file.save(buffer, {
        contentType: "image/jpeg",
        metadata: {
          metadata: {
            firebaseStorageDownloadTokens: token,
          },
        },
        resumable: false,
      });

      const url = buildDownloadUrl(bucket.name, objectPath, token);

      // If there was an old AI image path, you could delete it here,
      // but for prototype we keep it simple.

      await change.after.ref.update({
        imageUrl: url,
        imagePath: objectPath,
        imageStatus: "ready",
        imageSource: "ai",
      });

      return null;
    } catch (e) {
      await change.after.ref.update({
        imageStatus: "failed",
      });
      return null;
    }
  });
