from decimal import Decimal
from typing import Any

from django.conf import settings

from .models import AuditEvent, Conversation, JudgementLog, TokenUsageLog


def _usage_int(usage: dict[str, Any], key: str) -> int:
    value = usage.get(key, 0)
    try:
        return int(value or 0)
    except (TypeError, ValueError):
        return 0


def estimate_cost_usd(usage: dict[str, Any]) -> Decimal | None:
    input_per_million = getattr(settings, "DEEPSEEK_INPUT_COST_PER_MILLION", None)
    output_per_million = getattr(settings, "DEEPSEEK_OUTPUT_COST_PER_MILLION", None)
    if input_per_million is None or output_per_million is None:
        return None

    prompt_tokens = Decimal(_usage_int(usage, "prompt_tokens"))
    completion_tokens = Decimal(_usage_int(usage, "completion_tokens"))
    input_rate = Decimal(str(input_per_million))
    output_rate = Decimal(str(output_per_million))
    return ((prompt_tokens / Decimal(1_000_000)) * input_rate) + (
        (completion_tokens / Decimal(1_000_000)) * output_rate
    )


def log_token_usage(
    *,
    model: str,
    feature_name: str,
    usage: dict[str, Any],
    conversation: Conversation | None = None,
    audit_event: AuditEvent | None = None,
    judgement: JudgementLog | None = None,
) -> TokenUsageLog:
    return TokenUsageLog.objects.create(
        conversation=conversation,
        audit_event=audit_event,
        judgement=judgement,
        model=model,
        feature_name=feature_name,
        prompt_tokens=_usage_int(usage, "prompt_tokens"),
        completion_tokens=_usage_int(usage, "completion_tokens"),
        total_tokens=_usage_int(usage, "total_tokens"),
        estimated_cost_usd=estimate_cost_usd(usage),
        raw_usage=usage,
    )
