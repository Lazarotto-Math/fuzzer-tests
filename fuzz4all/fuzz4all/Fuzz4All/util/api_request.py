import os
import signal
import time
from openai import OpenAI

GEMINI_BASE_URL = "https://generativelanguage.googleapis.com/v1beta/openai/"
DEFAULT_GEMINI_MODEL = os.environ.get("GEMINI_MODEL", "gemini-3.5-flash-lite")


def _get_client() -> OpenAI:
    api_key = os.environ.get("GEMINI_API_KEY") or os.environ.get("OPENAI_API_KEY")
    base_url = os.environ.get("OPENAI_BASE_URL", GEMINI_BASE_URL)
    return OpenAI(api_key=api_key, base_url=base_url)


def create_chatgpt_config(
    message: str,
    max_tokens: int,
    temperature: float = 1.0,
    batch_size: int = 1,
    system_message: str = "You are a helpful assistant.",
    model: str = "gpt-4",
) -> dict:
    # Redireciona modelos OpenAI hardcoded no Fuzz4All para o Gemini
    if model.startswith("gpt-"):
        model = DEFAULT_GEMINI_MODEL

    return {
        "model": model,
        "max_tokens": max_tokens,
        "temperature": temperature,
        "n": batch_size,
        "messages": [
            {"role": "system", "content": system_message},
            {"role": "user", "content": message},
        ],
    }


def handler(signum, frame):
    raise Exception("API request timeout")


def request_chatgpt_engine(config: dict):
    client = _get_client()
    ret = None
    while ret is None:
        try:
            signal.signal(signal.SIGALRM, handler)
            signal.alarm(100)
            resp = client.chat.completions.create(**config)
            ret = resp.model_dump()
            signal.alarm(0)
        except Exception as e:
            signal.alarm(0)
            print(
                f"[Gemini Autoprompt] Erro na requisicao: {e}. Tentando novamente em 5s..."
            )
            time.sleep(5)
    return ret
