import json
from typing import Any

from .budget import log_token_usage
from .deepseek_client import DeepSeekResult, chat_completion
from .models import AuditEvent, ChatMessage, JudgementLog, TokenUsageLog


JUDGEMENT_SYSTEM_PROMPT = """
You judge whether a chatbot gave the correct subject teacher contact.

Return only valid JSON with:
- classification: one of "positive", "negative", or "uncertain"
- reason: short explanation

Classify positive when the user confirms or thanks the bot for a teacher contact.
Classify negative when the user says the subject, teacher, or contact was wrong.
Classify uncertain when the user feedback is unrelated or not enough to judge.
""".strip()


def should_run_judgement(current_message: str, previous_audit: AuditEvent | None) -> bool:
    return bool(current_message.strip() and previous_audit and previous_audit.contacts)


def _build_judgement_messages(
    *,
    previous_audit: AuditEvent,
    current_message: str,
) -> list[dict[str, str]]:
    context = {
        "previous_user_message": (
            previous_audit.user_message.message_text if previous_audit.user_message else ""
        ),
        "chatbot_reply": previous_audit.bot_message.message_text if previous_audit.bot_message else "",
        "contacts_provided": previous_audit.contacts,
        "user_feedback": current_message,
    }
    return [
        {"role": "system", "content": JUDGEMENT_SYSTEM_PROMPT},
        {"role": "user", "content": json.dumps(context, ensure_ascii=False)},
    ]


def _parse_judgement(result: DeepSeekResult) -> tuple[str, str, dict[str, Any]]:
    try:
        parsed = json.loads(result.content)
    except json.JSONDecodeError:
        return (
            JudgementLog.Classification.UNCERTAIN,
            "Judgement AI returned non-JSON output.",
            {"content": result.content},
        )

    classification = str(parsed.get("classification", "")).lower()
    if classification not in JudgementLog.Classification.values:
        classification = JudgementLog.Classification.UNCERTAIN

    return classification, str(parsed.get("reason", "")), parsed


def judge_contact_feedback(
    *,
    previous_audit: AuditEvent,
    current_audit: AuditEvent,
    feedback_message: ChatMessage,
) -> JudgementLog:
    result = chat_completion(
        messages=_build_judgement_messages(
            previous_audit=previous_audit,
            current_message=feedback_message.message_text,
        ),
        temperature=0,
        response_format={"type": "json_object"},
    )
    classification, reason, raw_response = _parse_judgement(result)
    judgement = JudgementLog.objects.create(
        audit_event=current_audit,
        user_feedback_message=feedback_message,
        classification=classification,
        reason=reason,
        raw_response=raw_response,
    )
    log_token_usage(
        model=result.model,
        feature_name=TokenUsageLog.FeatureName.JUDGEMENT,
        usage=result.usage,
        conversation=current_audit.conversation,
        audit_event=current_audit,
        judgement=judgement,
    )
    return judgement


def log_judgement_failure(
    *,
    previous_audit: AuditEvent,
    current_audit: AuditEvent,
    feedback_message: ChatMessage,
    error: Exception,
) -> JudgementLog:
    return JudgementLog.objects.create(
        audit_event=current_audit,
        user_feedback_message=feedback_message,
        classification=JudgementLog.Classification.UNCERTAIN,
        reason=f"Judgement AI failed: {error}",
        raw_response={
            "error": str(error),
            "previous_user_message": (
                previous_audit.user_message.message_text if previous_audit.user_message else ""
            ),
            "chatbot_reply": (
                previous_audit.bot_message.message_text if previous_audit.bot_message else ""
            ),
            "contacts": previous_audit.contacts,
        },
    )
