import base64
import json
import os
import urllib.error
import urllib.request

from google.cloud import language_v1
import functions_framework


language_client = language_v1.LanguageServiceClient()


def _decode_pubsub_message(request):
    body = request.get_json(silent=True)
    if not isinstance(body, dict):
        raise ValueError("Pub/Sub push body must be JSON")

    envelope = body.get("message", {})
    raw_data = envelope.get("data", "")
    decoded = base64.b64decode(raw_data).decode("utf-8")
    return json.loads(decoded)


def _classify_sentiment(text: str) -> tuple[str, float, float]:
    document = language_v1.Document(
        content=text,
        type_=language_v1.Document.Type.PLAIN_TEXT,
    )
    response = language_client.analyze_sentiment(
        request={"document": document, "encoding_type": language_v1.EncodingType.UTF8}
    )
    score = response.document_sentiment.score
    magnitude = response.document_sentiment.magnitude

    if score >= 0.25:
        label = "positive"
    elif score <= -0.25:
        label = "negative"
    else:
        label = "neutral"

    return label, score, magnitude


def _send_slack_alert(channel: str, user_id: str, message: str, score: float, magnitude: float):
    token = os.environ.get("SLACK_BOT_TOKEN")
    if not token:
        raise RuntimeError("SLACK_BOT_TOKEN must be set")

    body = {
        "channel": channel,
        "text": (
            f"Positive feedback from {user_id}\n"
            f"Sentiment score: {score:.2f}, magnitude: {magnitude:.2f}\n"
            f"Message: {message}"
        ),
    }
    request = urllib.request.Request(
        "https://slack.com/api/chat.postMessage",
        data=json.dumps(body).encode("utf-8"),
        headers={
            "Authorization": f"Bearer {token}",
            "Content-Type": "application/json; charset=utf-8",
        },
        method="POST",
    )

    try:
        with urllib.request.urlopen(request, timeout=20) as response:
            result = json.loads(response.read().decode("utf-8"))
    except urllib.error.URLError as exc:
        raise RuntimeError(f"Slack request failed: {exc}") from exc

    if not result.get("ok"):
        raise RuntimeError(f"Slack API error: {result}")


@functions_framework.http
def process_positive_feedback(request):
    payload = _decode_pubsub_message(request)
    user_id = payload["user_id"]
    message = payload["message"]

    label, score, magnitude = _classify_sentiment(message)
    if label == "positive":
        _send_slack_alert(
            os.environ.get("SLACK_POSITIVE_CHANNEL", "#followup"),
            user_id,
            message,
            score,
            magnitude,
        )

    return {"sentiment": label}, 200
