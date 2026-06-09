from django.conf import settings
from django.core.mail import send_mail

from .models import JudgementLog


def send_accuracy_alert(judgement: JudgementLog) -> bool:
    if not getattr(settings, "ACCURACY_ALERT_EMAIL_ENABLED", False):
        judgement.email_error = "Accuracy alert email is disabled."
        judgement.save(update_fields=["email_error"])
        return False

    recipients = getattr(settings, "PROJECT_OWNER_EMAILS", [])
    if not recipients:
        judgement.email_error = "PROJECT_OWNER_EMAIL is not configured."
        judgement.save(update_fields=["email_error"])
        return False

    audit = judgement.audit_event
    user_feedback = (
        judgement.user_feedback_message.message_text
        if judgement.user_feedback_message
        else ""
    )
    subject = "Chatbot accuracy issue detected"
    body = "\n".join(
        [
            "A negative chatbot accuracy judgement was detected.",
            "",
            f"Conversation ID: {audit.conversation_id}",
            f"Audit ID: {audit.id}",
            f"Judgement ID: {judgement.id}",
            "",
            f"User feedback: {user_feedback}",
            f"Judgement reason: {judgement.reason}",
            "",
            "Judgement context:",
            str(judgement.raw_response),
            "",
            "Current chatbot reply:",
            audit.bot_message.message_text if audit.bot_message else "(no reply)",
        ]
    )

    try:
        send_mail(
            subject=subject,
            message=body,
            from_email=getattr(settings, "DEFAULT_FROM_EMAIL", None),
            recipient_list=recipients,
            fail_silently=False,
        )
    except Exception as error:  # SMTP errors should not break the chat response.
        judgement.email_error = str(error)
        judgement.save(update_fields=["email_error"])
        return False

    judgement.email_sent = True
    judgement.email_error = ""
    judgement.save(update_fields=["email_sent", "email_error"])
    return True
