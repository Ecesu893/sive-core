from groq import Groq
from backend.config import settings

client = Groq(api_key=settings.groq_api_key)


def transcribe_audio(wav_path: str, direction: str) -> str:
    if not settings.groq_api_key:
        raise RuntimeError("GROQ_API_KEY tanımlı değil.")

    # Yöresel terimleri daha iyi yakalaması için kısa ipucu
    initial_prompt = (
        "Ha bu kargo, uşağum, da, gelmedi, TK4829."
        if direction == "customer_to_operator"
        else "Sayın müşterimiz, kargonuz, saat 18.00'e kadar bilgi vereceğiz."
    )

    with open(wav_path, "rb") as audio_file:
        transcription = client.audio.transcriptions.create(
            file=(wav_path, audio_file.read()),
            model=settings.whisper_model,
            language="tr",
            prompt=initial_prompt,
            temperature=0.0,
        )
    return (transcription.text or "").strip()
