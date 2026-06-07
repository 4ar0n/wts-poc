# WhatsApp Chatbot PoC

Minimal proof of concept with:

- Flutter web frontend that looks like a WhatsApp-style chat
- Django backend connected to DeepSeek for ABC Education Center replies

## Run Backend

```bash
cd backend
export DEEPSEEK_API_KEY="your-deepseek-api-key"
.venv/bin/python manage.py runserver 8000
```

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

## Run Frontend

Open another terminal:

```bash
cd frontend
flutter run -d chrome
```

The frontend sends chat messages to the Django backend on port `8000`.
