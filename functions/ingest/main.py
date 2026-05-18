import json
import os

import functions_framework
from google.cloud import pubsub_v1


publisher = pubsub_v1.PublisherClient()


def _topic_path() -> str:
    project_id = (
        os.environ.get("PROJECT_ID")
        or os.environ.get("GOOGLE_CLOUD_PROJECT")
        or os.environ.get("GCP_PROJECT")
    )
    topic_name = os.environ.get("FEEDBACK_TOPIC", "feedback-topic")
    if not project_id:
        raise RuntimeError("GOOGLE_CLOUD_PROJECT or GCP_PROJECT must be set")
    return publisher.topic_path(project_id, topic_name)


@functions_framework.http
def publish_feedback(request):
    if request.method != "POST":
        return {"error": "Only POST is supported"}, 405

    payload = request.get_json(silent=True)
    if not isinstance(payload, dict):
        return {"error": "Request body must be JSON"}, 400

    user_id = payload.get("user_id")
    message = payload.get("message")
    if not user_id or not message:
        return {"error": "Both user_id and message are required"}, 400

    event = {
        "user_id": str(user_id),
        "message": str(message),
    }
    data = json.dumps(event).encode("utf-8")
    future = publisher.publish(_topic_path(), data=data)

    return {
        "status": "published",
        "message_id": future.result(timeout=30),
    }, 202
