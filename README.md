# Hasan AI

Flutter Android assistant starter with Bengali and English support.

## Stage 1 foundation
- Bengali/English chat interface
- Local conversation history and new-chat action
- Image picker and local preview (not yet connected to AI vision)
- Speech-to-text input (requires supported Android speech service and microphone permission)
- Text-to-speech for assistant messages
- GitHub Actions release APK build

## Planned next stages
1. Connect a secure AI backend for real chat responses.
2. Add image understanding through the backend.
3. Add web search with source links and summaries.
4. Add conversation management, settings, provider/model selection and polish.

## Build
Push to `main` or run **Build Android APK** from Actions. The APK is uploaded as an artifact.

## Security and costs
Never put API keys in the Android app or this repository. Real AI and web search require a secure server-side integration. Provider free tiers and usage limits can change; some services may cost money.
