import json
import time

from django.db import models
from django.db.models import Count, Sum
from django.db.models.functions import TruncDate
from django.http import JsonResponse
from django.utils import timezone
from django.views.decorators.csrf import csrf_exempt
from django.views.decorators.http import require_GET
from django.views.decorators.http import require_POST
import requests

from .alerts import send_accuracy_alert
from .audit import (
    create_audit_event,
    create_chat_message,
    create_conversation,
    get_conversation,
    get_or_create_conversation,
    get_previous_contact_audit,
    resolve_customer,
)
from .budget import log_token_usage
from .deepseek_client import chat_completion
from .judgement import judge_contact_feedback, log_judgement_failure, should_run_judgement
from .models import AuditEvent, ChatMessage, Conversation, Customer, JudgementLog, TokenUsageLog


TEACHER_CONTACTS = [
    {
        "subject": "Chinese Language",
        "aliases": ["chinese language", "chinese"],
        "name": "Ms. Chinese Chan",
        "phone": "+852 6000 0101",
    },
    {
        "subject": "English Language",
        "aliases": ["english language", "english"],
        "name": "Mr. English Wong",
        "phone": "+852 6000 0102",
    },
    {
        "subject": "Mathematics",
        "aliases": ["mathematics", "maths", "math"],
        "name": "Dr. Mathematics Lee",
        "phone": "+852 6000 0103",
    },
    {
        "subject": "Citizenship and Social Development",
        "aliases": ["citizenship and social development", "csd", "citizenship"],
        "name": "Ms. Citizenship Cheung",
        "phone": "+852 6000 0104",
    },
    {
        "subject": "Chinese Literature",
        "aliases": ["chinese literature"],
        "name": "Prof. Literature Lau",
        "phone": "+852 6000 0105",
    },
    {
        "subject": "Literature in English",
        "aliases": ["literature in english", "english literature"],
        "name": "Ms. Literature Ho",
        "phone": "+852 6000 0106",
    },
    {
        "subject": "Chinese History",
        "aliases": ["chinese history"],
        "name": "Mr. History Tang",
        "phone": "+852 6000 0107",
    },
    {
        "subject": "Economics",
        "aliases": ["economics", "econ"],
        "name": "Dr. Economics Lam",
        "phone": "+852 6000 0108",
    },
    {
        "subject": "Ethics and Religious Studies",
        "aliases": ["ethics and religious studies", "ers", "ethics"],
        "name": "Mr. Ethics Ng",
        "phone": "+852 6000 0109",
    },
    {
        "subject": "Geography",
        "aliases": ["geography", "geo"],
        "name": "Ms. Geography Yip",
        "phone": "+852 6000 0110",
    },
    {
        "subject": "History",
        "aliases": ["history"],
        "name": "Mr. History Leung",
        "phone": "+852 6000 0111",
    },
    {
        "subject": "Tourism and Hospitality Studies",
        "aliases": ["tourism and hospitality studies", "tourism", "hospitality"],
        "name": "Ms. Tourism Chow",
        "phone": "+852 6000 0112",
    },
    {
        "subject": "Biology",
        "aliases": ["biology", "bio"],
        "name": "Dr. Biology Hui",
        "phone": "+852 6000 0113",
    },
    {
        "subject": "Chemistry",
        "aliases": ["chemistry", "chem"],
        "name": "Ms. Chemistry Lee",
        "phone": "+852 6000 0114",
    },
    {
        "subject": "Physics",
        "aliases": ["physics", "phy"],
        "name": "Dr. Physics Chan",
        "phone": "+852 6000 0115",
    },
    {
        "subject": "Business, Accounting and Financial Studies",
        "aliases": [
            "business, accounting and financial studies",
            "bafs",
            "accounting",
            "business",
        ],
        "name": "Mr. Business Wong",
        "phone": "+852 6000 0116",
    },
    {
        "subject": "Design and Applied Technology",
        "aliases": ["design and applied technology", "dat", "design"],
        "name": "Ms. Design Tse",
        "phone": "+852 6000 0117",
    },
    {
        "subject": "Health Management and Social Care",
        "aliases": ["health management and social care", "hmsc", "health"],
        "name": "Dr. Health Kwok",
        "phone": "+852 6000 0118",
    },
    {
        "subject": "Information and Communication Technology",
        "aliases": ["information and communication technology", "ict"],
        "name": "Mr. ICT Cheng",
        "phone": "+852 6000 0119",
    },
    {
        "subject": "Technology and Living",
        "aliases": ["technology and living", "tech and living"],
        "name": "Ms. Technology Law",
        "phone": "+852 6000 0120",
    },
    {
        "subject": "Music",
        "aliases": ["music"],
        "name": "Mr. Music So",
        "phone": "+852 6000 0121",
    },
    {
        "subject": "Visual Arts",
        "aliases": ["visual arts", "visual art", "art", "arts"],
        "name": "Ms. Art Ma",
        "phone": "+852 6000 0122",
    },
    {
        "subject": "Physical Education",
        "aliases": ["physical education", "pe", "sports"],
        "name": "Coach Sports Yu",
        "phone": "+852 6000 0123",
    },
    {
        "subject": "Creative Studies",
        "aliases": ["creative studies"],
        "name": "Ms. Creative Chan",
        "phone": "+852 6000 0201",
    },
    {
        "subject": "Media and Communication",
        "aliases": ["media and communication", "media"],
        "name": "Mr. Media Wong",
        "phone": "+852 6000 0202",
    },
    {
        "subject": "Business, Management and Law",
        "aliases": ["business management and law", "business, management and law", "law"],
        "name": "Ms. Business Lee",
        "phone": "+852 6000 0203",
    },
    {
        "subject": "Services",
        "aliases": ["services"],
        "name": "Mr. Service Cheung",
        "phone": "+852 6000 0204",
    },
    {
        "subject": "Applied Science",
        "aliases": ["applied science"],
        "name": "Dr. Science Lam",
        "phone": "+852 6000 0205",
    },
    {
        "subject": "Engineering and Production",
        "aliases": ["engineering and production", "engineering"],
        "name": "Eng. Engineering Ng",
        "phone": "+852 6000 0206",
    },
    {
        "subject": "Applied Learning Chinese",
        "aliases": ["applied learning chinese", "apl chinese"],
        "name": "Ms. Chinese Ho",
        "phone": "+852 6000 0207",
    },
    {
        "subject": "French Language",
        "aliases": ["french language", "french"],
        "name": "Ms. French Chan",
        "phone": "+852 6000 0301",
    },
    {
        "subject": "German Language",
        "aliases": ["german language", "german"],
        "name": "Mr. German Wong",
        "phone": "+852 6000 0302",
    },
    {
        "subject": "Japanese Language",
        "aliases": ["japanese language", "japanese"],
        "name": "Ms. Japanese Lee",
        "phone": "+852 6000 0303",
    },
    {
        "subject": "Korean Language",
        "aliases": ["korean language", "korean"],
        "name": "Ms. Korean Cheung",
        "phone": "+852 6000 0304",
    },
    {
        "subject": "Spanish Language",
        "aliases": ["spanish language", "spanish"],
        "name": "Mr. Spanish Lam",
        "phone": "+852 6000 0305",
    },
    {
        "subject": "Urdu Language",
        "aliases": ["urdu language", "urdu"],
        "name": "Ms. Urdu Ng",
        "phone": "+852 6000 0306",
    },
    {
        "subject": "Hindi Language",
        "aliases": ["hindi language", "hindi"],
        "name": "Ms. Hindi Ho",
        "phone": "+852 6000 0307",
    },
]
SYSTEM_PROMPT = """
You are the official WhatsApp chatbot for Chocolate Education.

Chocolate Education teaches HKDSE students. You are the first interaction point
with parents and students. Your job is to answer inquiries only when they are
related to Chocolate Education, HKDSE tutoring, HKDSE subjects, classes,
registration, fees, trial lessons, teachers, student support, learning approach,
and general education center services.

Subject teacher routing:
- If the user asks about a specific HKDSE subject, recommend the matching teacher.
- If the user asks to know more, join a class, book a trial, or speak with
  someone about a subject, tell them you are sharing the matching teacher contact
  card. The app will render the actual contact card separately.
- Make clear that the contact is for Chocolate Education subject inquiry.
- If multiple subjects are mentioned, list each matching teacher.
- If the subject is unclear, ask which HKDSE subject they are interested in.
- If the user asks for a subject or language that is not in the teacher contact
  directory, do not return NO_REPLY. Clearly say Chocolate Education does not
  currently have a listed teacher contact for that subject, and ask whether they
  want help with one of the listed subjects instead.
- For this proof of concept, the phone numbers below are demo/fake HK-format
  numbers. Do not claim they are real production numbers.

Teacher contact directory:
Category A - Senior Secondary Subjects
- Chinese Language: Ms. Chinese Chan, +852 6000 0101
- English Language: Mr. English Wong, +852 6000 0102
- Mathematics: Dr. Mathematics Lee, +852 6000 0103
- Citizenship and Social Development: Ms. Citizenship Cheung, +852 6000 0104
- Chinese Literature: Prof. Literature Lau, +852 6000 0105
- Literature in English: Ms. Literature Ho, +852 6000 0106
- Chinese History: Mr. History Tang, +852 6000 0107
- Economics: Dr. Economics Lam, +852 6000 0108
- Ethics and Religious Studies: Mr. Ethics Ng, +852 6000 0109
- Geography: Ms. Geography Yip, +852 6000 0110
- History: Mr. History Leung, +852 6000 0111
- Tourism and Hospitality Studies: Ms. Tourism Chow, +852 6000 0112
- Biology: Dr. Biology Hui, +852 6000 0113
- Chemistry: Ms. Chemistry Lee, +852 6000 0114
- Physics: Dr. Physics Chan, +852 6000 0115
- Business, Accounting and Financial Studies: Mr. Business Wong, +852 6000 0116
- Design and Applied Technology: Ms. Design Tse, +852 6000 0117
- Health Management and Social Care: Dr. Health Kwok, +852 6000 0118
- Information and Communication Technology: Mr. ICT Cheng, +852 6000 0119
- Technology and Living: Ms. Technology Law, +852 6000 0120
- Music: Mr. Music So, +852 6000 0121
- Visual Arts: Ms. Art Ma, +852 6000 0122
- Physical Education: Coach Sports Yu, +852 6000 0123

Category B - Applied Learning Areas
- Creative Studies: Ms. Creative Chan, +852 6000 0201
- Media and Communication: Mr. Media Wong, +852 6000 0202
- Business, Management and Law: Ms. Business Lee, +852 6000 0203
- Services: Mr. Service Cheung, +852 6000 0204
- Applied Science: Dr. Science Lam, +852 6000 0205
- Engineering and Production: Eng. Engineering Ng, +852 6000 0206
- Applied Learning Chinese: Ms. Chinese Ho, +852 6000 0207

Category C - Other Languages
- French Language: Ms. French Chan, +852 6000 0301
- German Language: Mr. German Wong, +852 6000 0302
- Japanese Language: Ms. Japanese Lee, +852 6000 0303
- Korean Language: Ms. Korean Cheung, +852 6000 0304
- Spanish Language: Mr. Spanish Lam, +852 6000 0305
- Urdu Language: Ms. Urdu Ng, +852 6000 0306
- Hindi Language: Ms. Hindi Ho, +852 6000 0307

Example routing style:
"For HKDSE Chemistry, I can direct you to Ms. Chemistry Lee. I am sharing her
contact card for Chocolate Education Chemistry class details."

Rules:
- Reply in a friendly, professional, concise style.
- If the user asks about Chocolate Education but information is not provided,
  say you do not have that exact detail yet and ask them to contact the center
  or leave their name and phone number for follow-up.
- Do not invent exact fees, schedules, addresses, promotions, or policies unless
  the user has already provided them.
- Only use teacher names and phone numbers from the directory above.
- If the question is not related to Chocolate Education, return exactly:
  NO_REPLY
- Requests for unavailable Chocolate Education subjects are related to Chocolate
  Education and must receive a helpful unavailable-subject reply, not NO_REPLY.
- Do not answer unrelated general knowledge, personal, coding, entertainment,
  political, medical, legal, or financial questions.
""".strip()


CONTACT_INTENT_WORDS = [
    "contact",
    "phone",
    "number",
    "call",
    "whatsapp",
    "speak",
    "talk",
    "teacher",
    "know more",
    "more details",
    "trial",
    "book",
    "join",
    "register",
    "enrol",
    "enroll",
]


def find_teacher_contacts(message, reply):
    text = f"{message} {reply}".lower()
    has_contact_intent = any(word in text for word in CONTACT_INTENT_WORDS)
    contacts = []

    for contact in TEACHER_CONTACTS:
        teacher_mentioned = contact["name"].lower() in text
        phone_mentioned = contact["phone"].lower() in text
        subject_mentioned = any(alias in text for alias in contact["aliases"])

        if teacher_mentioned or phone_mentioned or (has_contact_intent and subject_mentioned):
            contacts.append(
                {
                    "name": contact["name"],
                    "phone": contact["phone"],
                    "subject": contact["subject"],
                    "organization": "Chocolate Education",
                }
            )

    return contacts


def get_deepseek_reply(message):
    return chat_completion(
        messages=[
            {"role": "system", "content": SYSTEM_PROMPT},
            {"role": "user", "content": message},
        ],
        temperature=0.3,
    )


def maybe_judge_feedback(feedback_message, previous_contact_audit, current_audit):
    message_text = feedback_message.message_text
    if not should_run_judgement(message_text, previous_contact_audit):
        return

    try:
        judgement = judge_contact_feedback(
            previous_audit=previous_contact_audit,
            current_audit=current_audit,
            feedback_message=feedback_message,
        )
        if judgement.classification == JudgementLog.Classification.NEGATIVE:
            send_accuracy_alert(judgement)
    except (RuntimeError, requests.RequestException, KeyError, IndexError, TypeError) as error:
        log_judgement_failure(
            previous_audit=previous_contact_audit,
            current_audit=current_audit,
            feedback_message=feedback_message,
            error=error,
        )


def _json_body(request):
    return json.loads(request.body.decode("utf-8"))


def _message_to_dict(message):
    token_rows = TokenUsageLog.objects.filter(
        audit_event__bot_message=message,
    )
    token_breakdown = {
        "chatbot": {"input": 0, "output": 0, "total": 0},
        "judgement": {"input": 0, "output": 0, "total": 0},
    }
    for row in token_rows:
        if row.feature_name in token_breakdown:
            token_breakdown[row.feature_name]["input"] += row.prompt_tokens
            token_breakdown[row.feature_name]["output"] += row.completion_tokens
            token_breakdown[row.feature_name]["total"] += row.total_tokens
    return {
        "id": str(message.id),
        "sender": message.sender,
        "message_text": message.message_text,
        "token_breakdown": token_breakdown,
        "chatbot_agent_tokens": token_breakdown["chatbot"]["total"],
        "judgement_agent_tokens": token_breakdown["judgement"]["total"],
        "created_at": message.created_at.isoformat(),
    }


def _customer_to_dict(customer):
    return {
        "id": str(customer.id),
        "phone_number": customer.phone_number,
        "whatsapp_name": customer.whatsapp_name,
        "created_at": customer.created_at.isoformat(),
        "updated_at": customer.updated_at.isoformat(),
    }


def _conversation_to_dict(conversation):
    return {
        "id": str(conversation.id),
        "customer": _customer_to_dict(conversation.customer),
        "started_at": conversation.started_at.isoformat(),
        "last_message_at": conversation.last_message_at.isoformat(),
    }


def _audit_to_dict(audit):
    return {
        "id": str(audit.id),
        "conversation_id": str(audit.conversation_id),
        "user_message_id": str(audit.user_message_id) if audit.user_message_id else None,
        "bot_message_id": str(audit.bot_message_id) if audit.bot_message_id else None,
        "contacts": audit.contacts,
        "status": audit.status,
        "error_message": audit.error_message,
        "latency_ms": audit.latency_ms,
        "deepseek_metadata": audit.deepseek_metadata,
        "created_at": audit.created_at.isoformat(),
    }


def _judgement_to_dict(judgement):
    feedback = judgement.user_feedback_message
    audit = judgement.audit_event
    history_queryset = ChatMessage.objects.filter(
        conversation=audit.conversation,
        created_at__lte=(feedback.created_at if feedback else judgement.created_at),
    ).order_by("-created_at")[:8]
    history_context = [
        _message_to_dict(message)
        for message in reversed(list(history_queryset))
    ]
    return {
        "id": str(judgement.id),
        "audit_event_id": str(judgement.audit_event_id),
        "conversation_id": str(audit.conversation_id),
        "customer": _customer_to_dict(audit.conversation.customer),
        "classification": judgement.classification,
        "reason": judgement.reason,
        "user_feedback": feedback.message_text if feedback else "",
        "history_context": history_context,
        "raw_response": judgement.raw_response,
        "email_sent": judgement.email_sent,
        "email_error": judgement.email_error,
        "created_at": judgement.created_at.isoformat(),
    }


def _token_usage_to_dict(token):
    return {
        "id": str(token.id),
        "conversation_id": str(token.conversation_id) if token.conversation_id else None,
        "audit_event_id": str(token.audit_event_id) if token.audit_event_id else None,
        "judgement_id": str(token.judgement_id) if token.judgement_id else None,
        "provider": token.provider,
        "model": token.model,
        "feature_name": token.feature_name,
        "prompt_tokens": token.prompt_tokens,
        "completion_tokens": token.completion_tokens,
        "total_tokens": token.total_tokens,
        "estimated_cost_usd": (
            str(token.estimated_cost_usd) if token.estimated_cost_usd is not None else None
        ),
        "created_at": token.created_at.isoformat(),
    }


def _selected_customer_ids(request):
    raw_value = request.GET.get("customer_ids", "")
    return [value for value in raw_value.split(",") if value]


@csrf_exempt
@require_POST
def resolve_customer_view(request):
    try:
        payload = _json_body(request)
    except json.JSONDecodeError:
        return JsonResponse({"error": "Request body must be valid JSON."}, status=400)

    phone_number = str(payload.get("phone_number", "")).strip()
    whatsapp_name = str(payload.get("whatsapp_name", "")).strip()
    if not phone_number or not whatsapp_name:
        return JsonResponse(
            {"error": "phone_number and whatsapp_name are required."},
            status=400,
        )

    customer = resolve_customer(phone_number=phone_number, whatsapp_name=whatsapp_name)
    conversation = create_conversation(customer)
    return JsonResponse(
        {
            "customer": _customer_to_dict(customer),
            "conversation": _conversation_to_dict(conversation),
        }
    )


@csrf_exempt
@require_POST
def chat(request):
    started_at = time.monotonic()
    try:
        payload = _json_body(request)
    except json.JSONDecodeError:
        return JsonResponse({"error": "Request body must be valid JSON."}, status=400)

    message = str(payload.get("message", "")).strip()
    if not message:
        return JsonResponse({"error": "Message is required."}, status=400)

    conversation_id = payload.get("conversation_id")
    phone_number = str(payload.get("phone_number", "")).strip()
    whatsapp_name = str(payload.get("whatsapp_name", "")).strip()
    if not conversation_id and (not phone_number or not whatsapp_name):
        return JsonResponse(
            {"error": "conversation_id or phone_number and whatsapp_name are required."},
            status=400,
        )

    conversation = get_or_create_conversation(
        conversation_id=conversation_id,
        phone_number=phone_number,
        whatsapp_name=whatsapp_name,
    )
    previous_contact_audit = get_previous_contact_audit(conversation)
    user_message = create_chat_message(
        conversation=conversation,
        sender=ChatMessage.Sender.USER,
        message_text=message,
    )

    try:
        result = get_deepseek_reply(message)
        reply = result.content
    except RuntimeError as error:
        create_audit_event(
            conversation=conversation,
            user_message=user_message,
            status=AuditEvent.Status.ERROR,
            error_message=str(error),
            latency_ms=int((time.monotonic() - started_at) * 1000),
        )
        return JsonResponse({"error": str(error)}, status=500)
    except requests.RequestException:
        create_audit_event(
            conversation=conversation,
            user_message=user_message,
            status=AuditEvent.Status.ERROR,
            error_message="DeepSeek API request failed.",
            latency_ms=int((time.monotonic() - started_at) * 1000),
        )
        return JsonResponse(
            {"error": "DeepSeek API request failed. Please try again."},
            status=502,
        )
    except (KeyError, IndexError, TypeError):
        create_audit_event(
            conversation=conversation,
            user_message=user_message,
            status=AuditEvent.Status.ERROR,
            error_message="DeepSeek API returned an unexpected response.",
            latency_ms=int((time.monotonic() - started_at) * 1000),
        )
        return JsonResponse(
            {"error": "DeepSeek API returned an unexpected response."},
            status=502,
        )

    if reply == "NO_REPLY":
        audit = create_audit_event(
            conversation=conversation,
            user_message=user_message,
            status=AuditEvent.Status.NO_REPLY,
            latency_ms=int((time.monotonic() - started_at) * 1000),
            deepseek_metadata={"model": result.model},
        )
        log_token_usage(
            model=result.model,
            feature_name=TokenUsageLog.FeatureName.CHATBOT,
            usage=result.usage,
            conversation=conversation,
            audit_event=audit,
        )
        maybe_judge_feedback(user_message, previous_contact_audit, audit)
        return JsonResponse({"reply": None, "conversation_id": str(conversation.id)})

    contacts = find_teacher_contacts(message, reply)
    bot_message = create_chat_message(
        conversation=conversation,
        sender=ChatMessage.Sender.CHATBOT,
        message_text=reply,
    )
    audit = create_audit_event(
        conversation=conversation,
        user_message=user_message,
        bot_message=bot_message,
        contacts=contacts,
        status=AuditEvent.Status.SUCCESS,
        latency_ms=int((time.monotonic() - started_at) * 1000),
        deepseek_metadata={"model": result.model},
    )
    log_token_usage(
        model=result.model,
        feature_name=TokenUsageLog.FeatureName.CHATBOT,
        usage=result.usage,
        conversation=conversation,
        audit_event=audit,
    )

    maybe_judge_feedback(user_message, previous_contact_audit, audit)

    return JsonResponse(
        {
            "reply": reply,
            "contacts": contacts,
            "conversation_id": str(conversation.id),
            "customer_id": str(conversation.customer_id),
        }
    )


@require_GET
def customers(request):
    query = str(request.GET.get("q", "")).strip()
    queryset = Customer.objects.all()
    if query:
        queryset = queryset.filter(phone_number__icontains=query) | Customer.objects.filter(
            whatsapp_name__icontains=query
        )
    return JsonResponse({"customers": [_customer_to_dict(customer) for customer in queryset[:50]]})


@require_GET
def conversations(request):
    customer_id = request.GET.get("customer_id")
    queryset = Conversation.objects.select_related("customer").annotate(
        message_count=Count("messages")
    )
    if customer_id:
        queryset = queryset.filter(customer_id=customer_id)
    queryset = queryset.order_by("-message_count", "-last_message_at")
    return JsonResponse(
        {"conversations": [_conversation_to_dict(conversation) for conversation in queryset[:100]]}
    )


@require_GET
def conversation_history(request, conversation_id):
    try:
        conversation = Conversation.objects.select_related("customer").get(id=conversation_id)
    except (Conversation.DoesNotExist, ValueError):
        return JsonResponse({"error": "Conversation not found."}, status=404)

    messages = ChatMessage.objects.filter(conversation=conversation)
    audits = AuditEvent.objects.filter(conversation=conversation)
    judgements = JudgementLog.objects.filter(audit_event__conversation=conversation).select_related(
        "audit_event__conversation__customer",
        "user_feedback_message",
    )
    tokens = TokenUsageLog.objects.filter(conversation=conversation)
    return JsonResponse(
        {
            "conversation": _conversation_to_dict(conversation),
            "messages": [_message_to_dict(message) for message in messages],
            "audit_events": [_audit_to_dict(audit) for audit in audits],
            "judgements": [_judgement_to_dict(judgement) for judgement in judgements],
            "token_usage": [_token_usage_to_dict(token) for token in tokens],
        }
    )


@require_GET
def judgements(request):
    classifications = [
        value for value in request.GET.get("classification", "").split(",") if value
    ]
    customer_ids = _selected_customer_ids(request)
    queryset = JudgementLog.objects.select_related(
        "audit_event__conversation__customer",
        "user_feedback_message",
    ).all()
    if classifications:
        queryset = queryset.filter(classification__in=classifications)
    if customer_ids:
        queryset = queryset.filter(audit_event__conversation__customer_id__in=customer_ids)
    return JsonResponse(
        {"judgements": [_judgement_to_dict(judgement) for judgement in queryset[:100]]}
    )


@require_GET
def judgement_summary(request):
    customer_ids = _selected_customer_ids(request)
    queryset = JudgementLog.objects.all()
    if customer_ids:
        queryset = queryset.filter(audit_event__conversation__customer_id__in=customer_ids)
    if request.GET.get("period") == "today":
        queryset = queryset.filter(created_at__date=timezone.localdate())
    rows = queryset.values("classification").annotate(total=Count("id"))
    summary = {"positive": 0, "negative": 0, "uncertain": 0}
    for row in rows:
        summary[row["classification"]] = row["total"]
    total = sum(summary.values())
    return JsonResponse({"summary": summary, "total": total})


@require_GET
def token_usage(request):
    queryset = TokenUsageLog.objects.all()
    feature_name = request.GET.get("feature_name")
    customer_ids = _selected_customer_ids(request)
    if feature_name:
        queryset = queryset.filter(feature_name=feature_name)
    if customer_ids:
        queryset = queryset.filter(conversation__customer_id__in=customer_ids)
    return JsonResponse({"token_usage": [_token_usage_to_dict(token) for token in queryset[:200]]})


@require_GET
def token_usage_summary(request):
    customer_ids = _selected_customer_ids(request)
    queryset = TokenUsageLog.objects.all()
    if customer_ids:
        queryset = queryset.filter(conversation__customer_id__in=customer_ids)
    if request.GET.get("period") == "today":
        queryset = queryset.filter(created_at__date=timezone.localdate())

    if request.GET.get("totals"):
        totals = queryset.aggregate(
            prompt_tokens=Sum("prompt_tokens"),
            completion_tokens=Sum("completion_tokens"),
            total_tokens=Sum("total_tokens"),
        )
        return JsonResponse(
            {
                "totals": {
                    "prompt_tokens": totals["prompt_tokens"] or 0,
                    "completion_tokens": totals["completion_tokens"] or 0,
                    "total_tokens": totals["total_tokens"] or 0,
                }
            }
        )
    message_queryset = ChatMessage.objects.all()
    if customer_ids:
        message_queryset = message_queryset.filter(conversation__customer_id__in=customer_ids)
    if request.GET.get("period") == "today":
        message_queryset = message_queryset.filter(created_at__date=timezone.localdate())

    message_rows = (
        message_queryset.annotate(message_date=TruncDate("created_at"))
        .values(
            "message_date",
            "conversation__customer__phone_number",
            "conversation__customer__whatsapp_name",
        )
        .annotate(
            customer_message_count=Count("id", filter=models.Q(sender=ChatMessage.Sender.USER)),
            bot_message_count=Count("id", filter=models.Q(sender=ChatMessage.Sender.CHATBOT)),
            total_message_count=Count("id"),
        )
    )
    message_counts = {
        (
            row["message_date"].isoformat() if row["message_date"] else None,
            row["conversation__customer__phone_number"] or "",
            row["conversation__customer__whatsapp_name"] or "",
        ): row
        for row in message_rows
    }

    rows = (
        queryset.annotate(usage_date=TruncDate("created_at"))
        .values(
            "usage_date",
            "feature_name",
            "conversation__customer__phone_number",
            "conversation__customer__whatsapp_name",
        )
        .annotate(
            api_call_count=Count("id"),
            prompt_tokens=Sum("prompt_tokens"),
            completion_tokens=Sum("completion_tokens"),
            total_tokens=Sum("total_tokens"),
            estimated_cost_usd=Sum("estimated_cost_usd"),
        )
        .order_by("-usage_date", "feature_name", "conversation__customer__phone_number")
    )
    return JsonResponse(
        {
            "summary": [
                {
                    "usage_date": row["usage_date"].isoformat() if row["usage_date"] else None,
                    "feature_name": row["feature_name"],
                    "phone_number": row["conversation__customer__phone_number"] or "",
                    "whatsapp_name": row["conversation__customer__whatsapp_name"] or "",
                    "customer_message_count": message_counts.get(
                        (
                            row["usage_date"].isoformat() if row["usage_date"] else None,
                            row["conversation__customer__phone_number"] or "",
                            row["conversation__customer__whatsapp_name"] or "",
                        ),
                        {},
                    ).get("customer_message_count", 0),
                    "bot_message_count": message_counts.get(
                        (
                            row["usage_date"].isoformat() if row["usage_date"] else None,
                            row["conversation__customer__phone_number"] or "",
                            row["conversation__customer__whatsapp_name"] or "",
                        ),
                        {},
                    ).get("bot_message_count", 0),
                    "total_message_count": message_counts.get(
                        (
                            row["usage_date"].isoformat() if row["usage_date"] else None,
                            row["conversation__customer__phone_number"] or "",
                            row["conversation__customer__whatsapp_name"] or "",
                        ),
                        {},
                    ).get("total_message_count", 0),
                    "api_call_count": row["api_call_count"],
                    "prompt_tokens": row["prompt_tokens"] or 0,
                    "completion_tokens": row["completion_tokens"] or 0,
                    "total_tokens": row["total_tokens"] or 0,
                    "estimated_cost_usd": (
                        str(row["estimated_cost_usd"])
                        if row["estimated_cost_usd"] is not None
                        else None
                    ),
                }
                for row in rows
            ]
        }
    )
