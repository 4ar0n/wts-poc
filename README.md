# WhatsApp Chatbot PoC

Minimal proof of concept with:

- Flutter web frontend that looks like a WhatsApp-style chat
- Django backend connected to DeepSeek for ABC Education Center replies
- Supabase/Postgres audit trail for conversations, judgement results, and token usage
- SMTP alerting when the judgement AI detects a negative accuracy issue

## Run Locally On Windows

```powershell
cd "C:\dev\wts-poc"
.\run-local.ps1
```

The script installs backend dependencies, applies database migrations, starts Django on
port `8000`, and launches Flutter in Chrome.

## Environment Variables

Required:

```text
DEEPSEEK_API_KEY=your-deepseek-api-key
```

Required Supabase session pooler connection string:

```text
DATABASE_URL=postgresql://postgres.your-project-id:your-password@aws-1-ap-northeast-2.pooler.supabase.com:5432/postgres
```

Optional for negative judgement email alerts:

```text
ACCURACY_ALERT_EMAIL_ENABLED=true
SMTP_HOST=smtp.example.com
SMTP_PORT=587
SMTP_USERNAME=your-smtp-user
SMTP_PASSWORD=your-smtp-password
ALERT_FROM_EMAIL=alerts@example.com
PROJECT_OWNER_EMAIL=owner@example.com
```

Email alerts are disabled by default. Negative judgement results are still logged
to the database when SMTP is not configured.

Optional for estimated token cost logging:

```text
DEEPSEEK_INPUT_COST_PER_MILLION=0
DEEPSEEK_OUTPUT_COST_PER_MILLION=0
```

Django requires `DATABASE_URL`; the app will not start without Supabase/Postgres.

## Chat API

The chat API is available at:

```text
POST http://localhost:8000/api/chat/
```

Example body:

```json
{
  "message": "hello"
}
```

Example response:

```json
{
  "reply": "Hello, how can I help with ABC Education Center?",
  "contacts": [],
  "conversation_id": "..."
}
```

The frontend sends `conversation_id` back on later messages so the backend can judge
feedback against earlier teacher-contact recommendations.
