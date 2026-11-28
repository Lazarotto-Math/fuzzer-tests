import os
import re
import time
from typing import Any, Dict, List, Optional, Tuple, Union

import torch
from openai import OpenAI
from transformers import (
    AutoModelForCausalLM,
    AutoTokenizer,
    StoppingCriteria,
    StoppingCriteriaList,
)

GEMINI_BASE_URL = "https://generativelanguage.googleapis.com/v1beta/openai/"


class OpenAIGenerator:
    def __init__(
        self,
        model_name: str,
        batch_size: int = 5,
        temperature: float = 1.0,
        max_length: int = 1024,
        eos: list = None,
    ):
        self.model_name = model_name
        self.batch_size = batch_size
        self.temperature = temperature
        self.max_length = max_length
        self.eos = eos or []

        api_key = os.environ.get("GEMINI_API_KEY") or os.environ.get("OPENAI_API_KEY")
        base_url = os.environ.get("OPENAI_BASE_URL", GEMINI_BASE_URL)
        self.client = OpenAI(api_key=api_key, base_url=base_url)

    @staticmethod
    def _clean_code(text: str) -> str:
        match = re.search(r"```(?:c|C)?\s*\n(.*?)```", text, re.DOTALL)
        if match:
            return match.group(1).strip()
        text = re.sub(r"^```(?:c|C)?\s*\n?", "", text.strip())
        text = re.sub(r"\n?```$", "", text)
        return text.strip()

    def _call_api(self, messages, n, temp, max_tok):
        for attempt in range(3):
            try:
                resp = self.client.chat.completions.create(
                    model=self.model_name,
                    messages=messages,
                    n=n,
                    temperature=temp,
                    max_tokens=max_tok,
                )
                return [c.message.content or "" for c in resp.choices]
            except Exception as e:
                if n > 1 and attempt == 0:
                    outputs = []
                    for _ in range(n):
                        outputs.extend(self._call_api(messages, 1, temp, max_tok))
                    return outputs
                print(f"[Gemini Loop] Erro: {e}. Tentando novamente em 5s...")
                time.sleep(5)
        return [""] * n

    def generate(
        self,
        prompt,
        batch_size=None,
        temperature=None,
        max_length=None,
        system_prompt=None,
        clean=True,
    ):
        n = batch_size or self.batch_size
        temp = temperature if temperature is not None else self.temperature
        max_tok = max_length or self.max_length

        default_system = (
            "You are an expert C fuzzing generator for the cJSON library. "
            "Generate a unique, standalone, compilable C program with int main(void) "
            "that tests a specific combination of cJSON APIs or edge cases "
            "(e.g., deeply nested JSON, malformed inputs, escaped/UTF-8 strings, "
            "extreme numbers, parse with length/opts, print buffered/preallocated, "
            "minify, array/object mutation, detach, replace, duplicate, compare). "
            "Vary the test case every time. Return ONLY raw C code, no markdown or explanations."
        )

        messages = [
            {"role": "system", "content": system_prompt or default_system},
            {"role": "user", "content": prompt},
        ]

        raw_outputs = self._call_api(messages, n, temp, max_tok)
        if not clean:
            return [out.strip() for out in raw_outputs]
        return [self._clean_code(out) for out in raw_outputs]


def is_ollama_model(model_name: str) -> bool:
    return model_name.startswith("ollama/")


def get_ollama_model_name(model_name: str) -> str:
    if is_ollama_model(model_name):
        return model_name.split("/", 1)[1]
    return model_name


def make_model(
    eos: List,
    model_name: str,
    device: str,
    max_length: int,
    **kwargs,
):
    if model_name.startswith("gemini/") or model_name.startswith("openai/"):
        return OpenAIGenerator(
            model_name=model_name.split("/", 1)[1],
            batch_size=kwargs.get("batch_size", 5),
            temperature=kwargs.get("temperature", 1.0),
            max_length=max_length,
            eos=eos,
        )
    elif is_ollama_model(model_name):
        return None
    else:
        return StarCoder(model_name, device, eos, max_length)


torch.cuda.empty_cache()
os.environ["TOKENIZERS_PARALLELISM"] = "false"  # disable warning
EOF_STRINGS = ["<|endoftext|>", "###"]


class EndOfFunctionCriteria(StoppingCriteria):
    def __init__(self, start_length, eos, tokenizer, *args, **kwargs):
        super().__init__(*args, **kwargs)
        self.start_length = start_length
        self.eos = eos
        self.tokenizer = tokenizer
        self.end_length = {}

    def __call__(self, input_ids, scores, **kwargs):
        """Returns true if all generated sequences contain any of the end-of-function strings."""
        decoded_generations = self.tokenizer.batch_decode(
            input_ids[:, self.start_length :]
        )
        done = []
        for index, decoded_generation in enumerate(decoded_generations):
            finished = any(
                [stop_string in decoded_generation for stop_string in self.eos]
            )
            if (
                finished and index not in self.end_length
            ):  # ensures first time we see it
                for stop_string in self.eos:
                    if stop_string in decoded_generation:
                        self.end_length[index] = len(
                            input_ids[
                                index,  # get length of actual generation
                                self.start_length : -len(
                                    self.tokenizer.encode(
                                        stop_string,
                                        add_special_tokens=False,
                                        return_tensors="pt",
                                    )[0]
                                ),
                            ]
                        )
            done.append(finished)
        return all(done)


class StarCoder:
    def __init__(
        self, model_name: str, device: str, eos: List, max_length: int
    ) -> None:
        checkpoint = model_name
        self.device = device
        self.tokenizer = AutoTokenizer.from_pretrained(
            checkpoint,
        )
        self.model = (
            AutoModelForCausalLM.from_pretrained(
                checkpoint,
            )
            .to(torch.bfloat16)
            .to(device)
        )
        self.eos = EOF_STRINGS + eos
        self.max_length = max_length
        self.prefix_token = "<fim_prefix>"
        self.suffix_token = "<fim_suffix><fim_middle>"
        self.skip_special_tokens = False

    @torch.inference_mode()
    def generate(
        self, prompt, batch_size=10, temperature=1.0, max_length=512
    ) -> List[str]:
        input_str = self.prefix_token + prompt + self.suffix_token
        input_tokens = self.tokenizer.encode(input_str, return_tensors="pt").to(
            self.device
        )

        scores = StoppingCriteriaList(
            [
                EndOfFunctionCriteria(
                    start_length=len(input_tokens[0]),
                    eos=self.eos,
                    tokenizer=self.tokenizer,
                )
            ]
        )

        raw_outputs = self.model.generate(
            input_tokens,
            max_length=min(self.max_length, len(input_tokens[0]) + max_length),
            do_sample=True,
            top_p=1.0,
            temperature=max(temperature, 1e-2),
            num_return_sequences=batch_size,
            stopping_criteria=scores,
            output_scores=True,
            return_dict_in_generate=True,
            repetition_penalty=1.0,
            pad_token_id=self.tokenizer.eos_token_id,
        )
        gen_seqs = raw_outputs.sequences[:, len(input_tokens[0]) :]
        gen_strs = self.tokenizer.batch_decode(
            gen_seqs, skip_special_tokens=self.skip_special_tokens
        )
        outputs = []
        # removes eos tokens.
        for output in gen_strs:
            min_index = 10000
            for eos in self.eos:
                if eos in output:
                    min_index = min(min_index, output.index(eos))
            outputs.append(output[:min_index])
        return outputs
