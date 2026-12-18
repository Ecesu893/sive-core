import os
import time
import uuid
import edge_tts
from backend.config import settings


def cleanup_old_media():
    os.makedirs(settings.media_dir, exist_ok=True)
    now = time.time()
    for fname in os.listdir(settings.media_dir):
        fpath = os.path.join(settings.media_dir, fname)
        if os.path.isfile(fpath) and (now - os.path.getmtime(fpath)) > settings.media_ttl_sec:
            try:
                os.remove(fpath)
            except OSError:
                pass


async def synthesize_speech(text: str, direction: str) -> str | None:
    if settings.mock_tts:
        return None

    os.makedirs(settings.media_dir, exist_ok=True)
    cleanup_old_media()

    filename = f"out_{uuid.uuid4().hex[:8]}.mp3"
    out_path = os.path.join(settings.media_dir, filename)

    try:
        # Standart Türkçe (ve ElevenLabs yoksa yedek ses) için Edge-TTS
        voice = "tr-TR-AhmetNeural" if direction == "customer_to_operator" else "tr-TR-EmelNeural"
        communicate = edge_tts.Communicate(text, voice)
        await communicate.save(out_path)
        return f"/media/{filename}"
    except Exception as e:
        print(f"[TTS HATA] {type(e).__name__}: {e}", flush=True)
        if os.path.exists(out_path):
            os.remove(out_path)
        return None


