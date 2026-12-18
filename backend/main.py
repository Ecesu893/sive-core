import os
import time
from fastapi import FastAPI, File, UploadFile
from fastapi.responses import JSONResponse
from fastapi.staticfiles import StaticFiles

from backend.config import settings
from backend.pipeline.audio_prep import prepare_audio, AudioValidationError
from backend.pipeline.asr import transcribe_audio
from backend.pipeline.llm import convert_text
from backend.pipeline.tts import synthesize_speech

os.makedirs(settings.media_dir, exist_ok=True)

app = FastAPI(title="Şive-Core Backend API", version="0.2.0")
app.mount("/media", StaticFiles(directory=settings.media_dir), name="media")


@app.get("/api/health")
def health():
    return {"status": "ok"}


async def process_turn(audio: UploadFile, direction: str):
    t0 = time.perf_counter()
    wav_path = None

    try:
        raw_bytes = await audio.read()

        # 1. Ses hazırlama (FFmpeg)
        t_prep_start = time.perf_counter()
        wav_path = prepare_audio(raw_bytes, audio.filename or "audio.m4a")
        audio_prep_ms = int((time.perf_counter() - t_prep_start) * 1000)

        # 2. ASR (Groq Whisper)
        t_asr_start = time.perf_counter()
        raw_text = transcribe_audio(wav_path, direction)
        asr_ms = int((time.perf_counter() - t_asr_start) * 1000)

        # 3. LLM dönüşüm + kritik bilgi kontrolü
        t_llm_start = time.perf_counter()
        converted_text, entities, status = convert_text(raw_text, direction)
        llm_ms = int((time.perf_counter() - t_llm_start) * 1000)

        if status == "needs_review":
            total_ms = int((time.perf_counter() - t0) * 1000)
            return {
                "direction": direction,
                "raw_text": raw_text,
                "converted_text": None,
                "audio_url": None,
                "preserved_entities": entities,
                "timings_ms": {
                    "audio_prep": audio_prep_ms,
                    "asr": asr_ms,
                    "llm": llm_ms,
                    "tts": 0,
                    "total": total_ms,
                },
                "status": "needs_review",
            }

        # 4. TTS
        t_tts_start = time.perf_counter()
        audio_url = await synthesize_speech(converted_text, direction)
        tts_ms = int((time.perf_counter() - t_tts_start) * 1000)

        final_status = "ok" if audio_url else "text_only"
        total_ms = int((time.perf_counter() - t0) * 1000)

        return {
            "direction": direction,
            "raw_text": raw_text,
            "converted_text": converted_text,
            "audio_url": audio_url,
            "preserved_entities": entities,
            "timings_ms": {
                "audio_prep": audio_prep_ms,
                "asr": asr_ms,
                "llm": llm_ms,
                "tts": tts_ms,
                "total": total_ms,
            },
            "status": final_status,
        }

    except AudioValidationError as e:
        return JSONResponse(
            status_code=400,
            content={"error_code": e.error_code, "message": e.message},
        )
    except Exception as e:
        return JSONResponse(
            status_code=500,
            content={"error_code": "SERVER_ERROR", "message": str(e)},
        )
    finally:
        if wav_path and os.path.exists(wav_path):
            os.remove(wav_path)


@app.post("/api/customer-to-operator")
async def customer_to_operator(audio: UploadFile = File(...)):
    return await process_turn(audio, "customer_to_operator")


@app.post("/api/operator-to-customer")
async def operator_to_customer(audio: UploadFile = File(...)):
    return await process_turn(audio, "operator_to_customer")
