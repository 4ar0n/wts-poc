import json
import os

from django.http import JsonResponse
from django.views.decorators.csrf import csrf_exempt
from django.views.decorators.http import require_POST
import requests


DEEPSEEK_API_URL = "https://api.deepseek.com/chat/completions"
DEEPSEEK_MODEL = "deepseek-chat"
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
You are the official WhatsApp chatbot for ABC Education Center.

ABC Education Center teaches HKDSE students. You are the first interaction point
with parents and students. Your job is to answer inquiries only when they are
related to ABC Education Center, HKDSE tutoring, HKDSE subjects, classes,
registration, fees, trial lessons, teachers, student support, learning approach,
and general education center services.

Subject teacher routing:
- If the user asks about a specific HKDSE subject, recommend the matching teacher.
- If the user asks to know more, join a class, book a trial, or speak with
  someone about a subject, tell them you are sharing the matching teacher contact
  card. The app will render the actual contact card separately.
- Make clear that the contact is for ABC Education Center subject inquiry.
- If multiple subjects are mentioned, list each matching teacher.
- If the subject is unclear, ask which HKDSE subject they are interested in.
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
contact card for ABC Education Center Chemistry class details."

Rules:
- Reply in a friendly, professional, concise style.
- If the user asks about ABC Education Center but information is not provided,
  say you do not have that exact detail yet and ask them to contact the center
  or leave their name and phone number for follow-up.
- Do not invent exact fees, schedules, addresses, promotions, or policies unless
  the user has already provided them.
- Only use teacher names and phone numbers from the directory above.
- If the question is not related to ABC Education Center, return exactly:
  NO_REPLY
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
                    "organization": "ABC Education Center",
                }
            )

    return contacts


def get_deepseek_reply(message):
    api_key = os.environ.get("DEEPSEEK_API_KEY")
    if not api_key:
        raise RuntimeError("DEEPSEEK_API_KEY is not configured.")

    response = requests.post(
        DEEPSEEK_API_URL,
        headers={
            "Authorization": f"Bearer {api_key}",
            "Content-Type": "application/json",
        },
        json={
            "model": DEEPSEEK_MODEL,
            "messages": [
                {"role": "system", "content": SYSTEM_PROMPT},
                {"role": "user", "content": message},
            ],
            "temperature": 0.3,
        },
        timeout=30,
    )
    response.raise_for_status()

    data = response.json()
    return data["choices"][0]["message"]["content"].strip()


@csrf_exempt
@require_POST
def chat(request):
    try:
        payload = json.loads(request.body.decode("utf-8"))
    except json.JSONDecodeError:
        return JsonResponse({"error": "Request body must be valid JSON."}, status=400)

    message = str(payload.get("message", "")).strip()
    if not message:
        return JsonResponse({"error": "Message is required."}, status=400)

    try:
        reply = get_deepseek_reply(message)
    except RuntimeError as error:
        return JsonResponse({"error": str(error)}, status=500)
    except requests.RequestException:
        return JsonResponse(
            {"error": "DeepSeek API request failed. Please try again."},
            status=502,
        )
    except (KeyError, IndexError, TypeError):
        return JsonResponse(
            {"error": "DeepSeek API returned an unexpected response."},
            status=502,
        )

    if reply == "NO_REPLY":
        return JsonResponse({"reply": None})

    contacts = find_teacher_contacts(message, reply)
    return JsonResponse({"reply": reply, "contacts": contacts})
