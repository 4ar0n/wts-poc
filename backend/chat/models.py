import uuid

from django.db import models


class Conversation(models.Model):
    id = models.UUIDField(primary_key=True, default=uuid.uuid4, editable=False)
    customer = models.ForeignKey(
        "Customer",
        on_delete=models.CASCADE,
        related_name="conversations",
    )
    started_at = models.DateTimeField(auto_now_add=True)
    last_message_at = models.DateTimeField(auto_now=True)

    class Meta:
        db_table = "chat_conversation"
        managed = False
        ordering = ["-last_message_at"]

    def __str__(self):
        return str(self.id)


class Customer(models.Model):
    id = models.UUIDField(primary_key=True, default=uuid.uuid4, editable=False)
    phone_number = models.CharField(max_length=64, unique=True)
    whatsapp_name = models.CharField(max_length=255)
    created_at = models.DateTimeField(auto_now_add=True)
    updated_at = models.DateTimeField(auto_now=True)

    class Meta:
        db_table = "chat_customer"
        managed = False
        ordering = ["phone_number"]

    def __str__(self):
        return f"{self.whatsapp_name} ({self.phone_number})"


class ChatMessage(models.Model):
    class Sender(models.TextChoices):
        USER = "user", "User"
        CHATBOT = "chatbot", "Chatbot"
        SYSTEM = "system", "System"

    id = models.UUIDField(primary_key=True, default=uuid.uuid4, editable=False)
    conversation = models.ForeignKey(
        Conversation,
        on_delete=models.CASCADE,
        related_name="messages",
    )
    sender = models.CharField(max_length=32, choices=Sender.choices)
    message_text = models.TextField(blank=True)
    created_at = models.DateTimeField(auto_now_add=True)

    class Meta:
        db_table = "chat_message"
        managed = False
        ordering = ["created_at"]

    def __str__(self):
        return f"{self.sender}: {self.message_text[:40]}"


class AuditEvent(models.Model):
    class Status(models.TextChoices):
        SUCCESS = "success", "Success"
        NO_REPLY = "no_reply", "No reply"
        ERROR = "error", "Error"

    id = models.UUIDField(primary_key=True, default=uuid.uuid4, editable=False)
    conversation = models.ForeignKey(
        Conversation,
        on_delete=models.CASCADE,
        related_name="audit_events",
    )
    user_message = models.ForeignKey(
        ChatMessage,
        on_delete=models.SET_NULL,
        null=True,
        blank=True,
        related_name="user_audit_events",
    )
    bot_message = models.ForeignKey(
        ChatMessage,
        on_delete=models.SET_NULL,
        null=True,
        blank=True,
        related_name="bot_audit_events",
    )
    contacts = models.JSONField(default=list, blank=True)
    status = models.CharField(max_length=32, choices=Status.choices)
    error_message = models.TextField(blank=True)
    latency_ms = models.PositiveIntegerField(default=0)
    deepseek_metadata = models.JSONField(default=dict, blank=True)
    created_at = models.DateTimeField(auto_now_add=True)

    class Meta:
        db_table = "chat_audit_event"
        managed = False
        ordering = ["created_at"]

    def __str__(self):
        return f"{self.conversation_id} - {self.status}"


class JudgementLog(models.Model):
    class Classification(models.TextChoices):
        POSITIVE = "positive", "Positive"
        NEGATIVE = "negative", "Negative"
        UNCERTAIN = "uncertain", "Uncertain"

    id = models.UUIDField(primary_key=True, default=uuid.uuid4, editable=False)
    audit_event = models.ForeignKey(
        AuditEvent,
        on_delete=models.CASCADE,
        related_name="judgements",
    )
    user_feedback_message = models.ForeignKey(
        ChatMessage,
        on_delete=models.SET_NULL,
        null=True,
        blank=True,
        related_name="feedback_judgements",
    )
    classification = models.CharField(max_length=32, choices=Classification.choices)
    reason = models.TextField(blank=True)
    raw_response = models.JSONField(default=dict, blank=True)
    email_sent = models.BooleanField(default=False)
    email_error = models.TextField(blank=True)
    created_at = models.DateTimeField(auto_now_add=True)

    class Meta:
        db_table = "chat_judgement"
        managed = False
        ordering = ["created_at"]

    def __str__(self):
        return f"{self.audit_event_id} - {self.classification}"


class TokenUsageLog(models.Model):
    class FeatureName(models.TextChoices):
        CHATBOT = "chatbot", "Chatbot"
        JUDGEMENT = "judgement", "Judgement"
        BUDGET = "budget", "Budget"

    id = models.UUIDField(primary_key=True, default=uuid.uuid4, editable=False)
    conversation = models.ForeignKey(
        Conversation,
        on_delete=models.CASCADE,
        related_name="token_usage",
        null=True,
        blank=True,
    )
    audit_event = models.ForeignKey(
        AuditEvent,
        on_delete=models.CASCADE,
        related_name="token_usage",
        null=True,
        blank=True,
    )
    judgement = models.ForeignKey(
        JudgementLog,
        on_delete=models.CASCADE,
        related_name="token_usage",
        null=True,
        blank=True,
    )
    provider = models.CharField(max_length=64, default="deepseek")
    model = models.CharField(max_length=128)
    feature_name = models.CharField(max_length=32, choices=FeatureName.choices)
    prompt_tokens = models.PositiveIntegerField(default=0)
    completion_tokens = models.PositiveIntegerField(default=0)
    total_tokens = models.PositiveIntegerField(default=0)
    estimated_cost_usd = models.DecimalField(
        max_digits=12,
        decimal_places=8,
        null=True,
        blank=True,
    )
    raw_usage = models.JSONField(default=dict, blank=True)
    created_at = models.DateTimeField(auto_now_add=True)

    class Meta:
        db_table = "chat_token_usage"
        managed = False
        ordering = ["created_at"]

    def __str__(self):
        return f"{self.feature_name} - {self.total_tokens} tokens"
