import re
from typing import Tuple, List
from google import genai
from backend.config import settings

ENTITY_PATTERN = re.compile(
    r"\b([A-Z]{2,3}\d{3,6})\b"                                                   # TK4829 gibi takip kodları
    r"|(\b\d{1,2}[:.]\d{2}\b)"                                                   # 18.00 veya 18:00 gibi saatler
    r"|(\b(?:\d+|bir|iki|üç|dört|beş|altı|yedi|sekiz|dokuz|on)\s*"
    r"(?:TL|lira|gün|gündür|saat|saattir)\b)",                                   # 3 gün, üç gündür, 100 TL vb.
    re.IGNORECASE,
)

PLACEHOLDER_PATTERN = re.compile(r"__ENT_\d+__")


def extract_entities(text: str) -> Tuple[str, List[str], dict]:
    entities = []
    mapping = {}

    def repl(match):
        val = match.group(0)
        key = f"__ENT_{len(entities)}__"
        entities.append(val)
        mapping[key] = val
        return key

    masked_text = ENTITY_PATTERN.sub(repl, text)
    return masked_text, entities, mapping


def convert_text(raw_text: str, direction: str) -> Tuple[str | None, List[str], str]:
    """
    Dönüş: (converted_text, preserved_entities, status)
    status: "ok" veya "needs_review"
    """
    if not raw_text or not raw_text.strip():
        return None, [], "needs_review"

    masked_text, entities, mapping = extract_entities(raw_text)

    if not settings.gemini_api_key:
        # Anahtar yoksa şimdilik test amaçlı orijinal metni dön
        return raw_text, entities, "ok"

    client = genai.Client(api_key=settings.gemini_api_key)

    # Yer tutucu kuralını SADECE metinde gerçekten yer tutucu varsa ekle
    if mapping:
        entity_rule = (
            f"Metindeki {', '.join(mapping.keys())} yer tutucularını "
            "birebir aynı bırak, değiştirme, silme ve yenisini ekleme. "
        )
    else:
        entity_rule = "Metne kesinlikle __ENT_0__ gibi yer tutucu veya ek etiket ekleme. "

    if direction == "customer_to_operator":
        prompt = (
            "Sen yalnızca Karadeniz (Trabzon-Rize) ağzını standart Türkçeye çeviren bir sistemsin. "
            "Önce metnin ağız/şive özelliğini analiz et:\n"
            "- Eğer metin belirgin bir şekilde Ege (ör. gari, deyip durun, yapıverin), Trakya, "
            "Doğu/Güneydoğu veya İç Anadolu gibi Karadeniz dışındaki BAŞKA bir yöresel ağızla "
            "yazılmışsa, KESİNLİKLE çeviri yapma ve sadece 'UNSUPPORTED_DIALECT' yaz.\n"
            "- Eğer metin Karadeniz (Trabzon-Rize) ağzındaysa (veya standart Türkçeyse), "
            "anlamını ve olumsuzluğu (gelmedi/teslim edilmedi vb.) ASLA bozmadan "
            "temiz, net standart Türkçeye çevir. Normal cümle düzeninde yaz.\n"
            f"{entity_rule}"
            "Sadece çevrilmiş cümleyi veya 'UNSUPPORTED_DIALECT' kelimesini döndür.\n\n"
            f"Metin: {masked_text}"
        )
    else:
        prompt = (
            "Aşağıdaki standart Türkçe operatör yanıtını anlamını ve verilen sözün "
            "kapsamını (bilgi verme sözünü teslimat sözüne dönüştürmeden) koruyarak "
            "abartısız, doğal Karadeniz (Trabzon-Rize) ağzıyla yeniden yaz. "
            "Normal cümle düzeninde yaz, tümünü büyük harf kullanma. "
            f"{entity_rule}"
            "Sadece dönüştürülmüş cümleyi döndür.\n\n"
            f"Metin: {masked_text}"
        )

    response = client.models.generate_content(
        model="gemini-3.5-flash-lite",
        contents=prompt,
    )
    output = (response.text or "").strip()

    # Desteklenmeyen şive kontrolü
    if direction == "customer_to_operator" and "UNSUPPORTED_DIALECT" in output.upper():
        return None, entities, "needs_review"

    # 1. Eksik veya yinelenen yer tutucu kontrolü
    for key in mapping:
        if output.count(key) != 1:
            return None, entities, "needs_review"

    # 2. Girdide olmayan, sonradan uydurulmuş yer tutucu kontrolü
    found_placeholders = set(PLACEHOLDER_PATTERN.findall(output))
    if found_placeholders != set(mapping.keys()):
        return None, entities, "needs_review"

    # Yer tutucuları orijinal değerleriyle değiştir
    for key, original in mapping.items():
        output = output.replace(key, original)

    return output, entities, "ok"
