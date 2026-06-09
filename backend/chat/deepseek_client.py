import os
from dataclasses import dataclass
from typing import Any

import requests
from django.conf import settings


DEEPSEEK_API_URL = "https://api.deepseek.com/chat/completions"
DEFAULT_DEEPSEEK_MODEL = "deepseek-chat"


@dataclass(frozen=True)
class DeepSeekResult:
    content: str
    usage: dict[str, Any]
    model: str
    raw_response: dict[str, Any]


def chat_completion(
    *,
    messages: list[dict[str, str]],
    model: str | None = None,
    temperature: float = 0.3,
    timeout: int = 30,
    response_format: dict[str, str] | None = None,
) -> DeepSeekResult:
    api_key = os.environ.get("DEEPSEEK_API_KEY")
    if not api_key:
        raise RuntimeError("DEEPSEEK_API_KEY is not configured.")

    selected_model = model or getattr(
        settings,
        "DEEPSEEK_MODEL",
        DEFAULT_DEEPSEEK_MODEL,
    )
    payload: dict[str, Any] = {
        "model": selected_model,
        "messages": messages,
        "temperature": temperature,
    }
    if response_format:
        payload["response_format"] = response_format

    response = requests.post(
        DEEPSEEK_API_URL,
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
