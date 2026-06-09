from typing import Any

from django.utils import timezone

from .models import AuditEvent, ChatMessage, Conversation, Customer


def resolve_customer(
    *,
    phone_number: str,
    whatsapp_name: str,
) -> Customer:
    customer, created = Customer.objects.get_or_create(
        phone_number=phone_number,
        defaults={"whatsapp_name": whatsapp_name},
    )
    if not created and whatsapp_name and customer.whatsapp_name != whatsapp_name:
        customer.whatsapp_name = whatsapp_name
        customer.save(update_fields=["whatsapp_name", "updated_at"])
    return customer


def create_conversation(customer: Customer) -> Conversation:
    return Conversation.objects.create(customer=customer)


def get_conversation(conversation_id: str) -> Conversation:
    return Conversation.objects.select_related("customer").get(id=conversation_id)


def touch_conversation(conversation: Conversation) -> None:
    conversation.last_message_at = timezone.now()
    conversation.save(update_fields=["last_message_at"])


def create_chat_message(
    *,
    conversation: Conversation,
    sender: str,
    message_text: str,
) -> ChatMessage:
    message = ChatMessage.objects.create(
        conversation=conversation,
        sender=sender,
        message_text=message_text,
    )
    touch_conversation(conversation)
    return message


def get_previous_contact_audit(conversation: Conversation) -> AuditEvent | None:
    return (
        AuditEvent.objects.filter(
            conversation=conversation,
            contacts__isnull=False,
        )
        .exclude(contacts=[])
        .select_related("user_message", "bot_message")
        .order_by("-created_at")
        .first()
    )


def create_audit_event(
    *,
    conversation: Conversation,
    user_message: ChatMessage | None = None,
    bot_message: ChatMessage | None = None,
    contacts: list[dict[str, Any]] | None = None,
    status: str,
    error_message: str = "",
    latency_ms: int = 0,
    deepseek_metadata: dict[str, Any] | None = None,
) -> AuditEvent:
    return AuditEvent.objects.create(
        conversation=conversation,
        user_message=user_message,
        bot_message=bot_message,
        contacts=contacts or [],
        status=status,
        error_message=error_message,
        latency_ms=latency_ms,
        deepseek_metadata=deepseek_metadata or {},
    )


def get_or_create_conversation(
    *,
    conversation_id: str | None = None,
    phone_number: str = "",
    whatsapp_name: str = "",
) -> Conversation:
    if conversation_id:
        try:
            return get_conversation(conversation_id)
        except (Conversation.DoesNotExist, ValueError):
            pass

    customer = resolve_customer(phone_number=phone_number, whatsapp_name=whatsapp_name)
    return create_conversation(customer)
