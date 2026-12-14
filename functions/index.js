const { onValueCreated } = require("firebase-functions/v2/database");
const { initializeApp } = require("firebase-admin/app");
const { getMessaging } = require("firebase-admin/messaging");

initializeApp();

// Push notifications are sent for newly created full and short prompt records.

async function sendNewPostNotification(event, postType) {
  const post = event.data.val() || {};
  const title = String(post.title || (postType === "short_prompt" ? "New short prompt" : "New PromptGo post")).trim().slice(0, 90);
  const category = postType === "short_prompt" ? "Short Prompt" : String(post.category || "New prompt").slice(0, 70);
  const body = `${title} • ${category}`.slice(0, 180);

  await getMessaging().send({
    topic: "promptgo_new_posts",
    notification: {
      title: "New PromptGo post",
      body,
    },
    data: {
      promptId: String(event.params.promptId),
      type: "new_prompt",
      postType,
      title,
    },
    android: {
      priority: "high",
      notification: { channelId: "promptgo_new_posts" },
    },
  });
}

// Notify subscribers only when a new full prompt is created, not when it is edited.
exports.notifyNewPrompt = onValueCreated(
  { ref: "/prompts/{promptId}", region: "us-central1" },
  async (event) => sendNewPostNotification(event, "prompt")
);

// Short prompts are also new posts and use the same subscriber topic.
exports.notifyNewShortPrompt = onValueCreated(
  { ref: "/shortPrompts/{promptId}", region: "us-central1" },
  async (event) => sendNewPostNotification(event, "short_prompt")
);
