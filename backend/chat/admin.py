from django.contrib import admin

from .models import AuditEvent, ChatMessage, Conversation, Customer, JudgementLog, TokenUsageLog


@admin.register(Customer)
class CustomerAdmin(admin.ModelAdmin):
    list_display = ("id", "phone_number", "whatsapp_name", "created_at", "updated_at")
    search_fields = ("phone_number", "whatsapp_name")


@admin.register(Conversation)
class ConversationAdmin(admin.ModelAdmin):
    list_display = ("id", "customer", "started_at", "last_message_at")
    search_fields = ("id", "customer__phone_number", "customer__whatsapp_name")


@admin.register(ChatMessage)
class ChatMessageAdmin(admin.ModelAdmin):
    list_display = ("id", "conversation", "sender", "created_at")
    list_filter = ("sender", "created_at")
    search_fields = ("id", "conversation__id", "message_text")


@admin.register(AuditEvent)
class AuditEventAdmin(admin.ModelAdmin):
    list_display = ("id", "conversation", "status", "latency_ms", "created_at")
    list_filter = ("status", "created_at")
    search_fields = ("id", "conversation__id")


@admin.register(JudgementLog)
class JudgementLogAdmin(admin.ModelAdmin):
    list_display = ("id", "audit_event", "classification", "email_sent", "created_at")
    list_filter = ("classification", "email_sent", "created_at")
    search_fields = ("id", "audit_event__id", "reason")


@admin.register(TokenUsageLog)
class TokenUsageLogAdmin(admin.ModelAdmin):
    list_display = (
        "id",
        "feature_name",
        "model",
        "prompt_tokens",
        "completion_tokens",
        "total_tokens",
        "estimated_cost_usd",
        "created_at",
    )
    list_filter = ("feature_name", "model", "created_at")
    search_fields = ("id", "audit_event__id", "judgement__id", "conversation__id")
