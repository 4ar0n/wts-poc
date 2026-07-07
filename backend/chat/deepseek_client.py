import os
from dataclasses import dataclass
from typing import Any

import requests
from django.conf import settings


DEFAULT_LLM_API_BASE_URL = (
    "https://token-plan.ap-southeast-1.maas.aliyuncs.com/compatible-mode/v1"
)
DEFAULT_LLM_MODEL = "deepseek-v4-flash"


@dataclass(frozen=True)
class DeepSeekResult:
    content: str
    usage: dict[str, Any]
    model: str
    raw_response: dict[str, Any]


def _chat_completions_url() -> str:
    base = getattr(
        settings,
        "LLM_API_BASE_URL",
        DEFAULT_LLM_API_BASE_URL,
    ).rstrip("/")
    return f"{base}/chat/completions"


def _api_key() -> str:
    return (
        os.environ.get("LLM_API_KEY")
        or os.environ.get("DEEPSEEK_API_KEY")
        or ""
    )


def chat_completion(
    *,
    messages: list[dict[str, str]],
    model: str | None = None,
    temperature: float = 0.3,
    timeout: int = 30,
    response_format: dict[str, str] | None = None,
) -> DeepSeekResult:
    api_key = _api_key()
    if not api_key:
        raise RuntimeError("LLM_API_KEY is not configured.")

    selected_model = model or getattr(
        settings,
        "LLM_MODEL",
        DEFAULT_LLM_MODEL,
    )
    payload: dict[str, Any] = {
        "model": selected_model,
        "messages": messages,
        "temperature": temperature,
    }
    if response_format:
        payload["response_format"] = response_format

    response = requests.post(
        _chat_completions_url(),
        headers={
            "Authorization": f"Bearer {api_key}",
            "Content-Type": "application/json",
        },
        json=payload,
        timeout=timeout,
    )
    response.raise_for_status()

    data = response.json()
    return DeepSeekResult(
        content=data["choices"][0]["message"]["content"].strip(),
        usage=data.get("usage", {}),
        model=data.get("model") or selected_model,
        raw_response=data,
    )
