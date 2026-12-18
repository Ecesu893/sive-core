import os
import subprocess
import tempfile
from backend.config import settings


class AudioValidationError(Exception):
    def __init__(self, error_code: str, message: str):
        self.error_code = error_code
        self.message = message
        super().__init__(message)


def prepare_audio(raw_bytes: bytes, original_filename: str) -> str:
    if not raw_bytes:
        raise AudioValidationError("EMPTY_AUDIO", "Ses dosyası boş.")

    max_bytes = settings.max_audio_mb * 1024 * 1024
    if len(raw_bytes) > max_bytes:
        raise AudioValidationError(
            "FILE_TOO_LARGE",
            f"Ses dosyası {settings.max_audio_mb} MB sınırını aşıyor."
        )

    suffix = os.path.splitext(original_filename or "input.m4a")[1] or ".m4a"
    with tempfile.NamedTemporaryFile(delete=False, suffix=suffix) as src:
        src.write(raw_bytes)
        src_path = src.name

    dst_fd, dst_path = tempfile.mkstemp(suffix=".wav")
    os.close(dst_fd)

    try:
        cmd = [
            "ffmpeg", "-y", "-i", src_path,
            "-ac", "1",           # mono
            "-ar", "16000",       # 16 kHz
            "-c:a", "pcm_s16le",  # PCM WAV
            dst_path,
        ]
        result = subprocess.run(cmd, capture_output=True, text=True, timeout=10)
        if result.returncode != 0:
            raise AudioValidationError("INVALID_AUDIO", "Ses dosyası bozuk veya desteklenmiyor.")

        # Süre kontrolü (ffprobe)
        probe = subprocess.run(
            [
                "ffprobe", "-v", "error",
                "-show_entries", "format=duration",
                "-of", "default=noprint_wrappers=1:nokey=1",
                dst_path,
            ],
            capture_output=True,
            text=True,
            timeout=5,
        )
        duration = float(probe.stdout.strip() or 0)
        if duration < settings.min_audio_sec:
            os.remove(dst_path)
            raise AudioValidationError(
                "AUDIO_TOO_SHORT",
                f"Ses kaydı çok kısa ({duration:.2f} sn). En az {settings.min_audio_sec} sn olmalı."
            )

        return dst_path
    finally:
        if os.path.exists(src_path):
            os.remove(src_path)
