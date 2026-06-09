from django.urls import path

from .views import (
    chat,
    conversation_history,
    conversations,
    customers,
    judgement_summary,
    judgements,
    resolve_customer_view,
    token_usage,
    token_usage_summary,
)

urlpatterns = [
    path("customers/", customers, name="customers"),
    path("customers/resolve/", resolve_customer_view, name="resolve_customer"),
    path("conversations/", conversations, name="conversations"),
    path(
        "conversations/<uuid:conversation_id>/history/",
        conversation_history,
        name="conversation_history",
    ),
    path("judgements/", judgements, name="judgements"),
    path("judgements/summary/", judgement_summary, name="judgement_summary"),
    path("token-usage/", token_usage, name="token_usage"),
    path("token-usage/summary/", token_usage_summary, name="token_usage_summary"),
    path("chat/", chat, name="chat"),
]
