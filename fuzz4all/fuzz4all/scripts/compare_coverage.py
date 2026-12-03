#!/usr/bin/env python3
"""Gera tabela comparativa de cobertura (llvm-cov) entre Fuzz4All e LibFuzzer."""

import argparse
import json
from pathlib import Path


def load_summary(path: Path) -> dict:
    data = json.loads(path.read_text(encoding="utf-8"))
    totals = data["data"][0]["totals"]
    return {
        "lines": totals["lines"],
        "regions": totals["regions"],
        "functions": totals["functions"],
        "branches": totals.get("branches", {"count": 0, "covered": 0, "percent": 0.0}),
    }


def load_covered_functions(path: Path) -> tuple[set[str], set[str]]:
    data = json.loads(path.read_text(encoding="utf-8"))
    all_funcs = set()
    covered_funcs = set()
    for fn in data["data"][0].get("functions", []):
        filenames = fn.get("filenames", [])
        if not any(f.endswith("cJSON.c") for f in filenames):
            continue
        name = fn["name"]
        all_funcs.add(name)
        if fn.get("count", 0) > 0:
            covered_funcs.add(name)
    return all_funcs, covered_funcs


def fmt_metric(m: dict) -> str:
    return f"{m['covered']}/{m['count']} ({m['percent']:.2f}%)"


def main() -> None:
    parser = argparse.ArgumentParser(description="Compara cobertura llvm-cov de cJSON.c")
    parser.add_argument("--fuzz4all-summary", type=Path, required=True)
    parser.add_argument("--libfuzzer-summary", type=Path, required=True)
    parser.add_argument("--fuzz4all-full", type=Path, default=None)
    parser.add_argument("--libfuzzer-full", type=Path, default=None)
    parser.add_argument("--out", type=Path, required=True)
    args = parser.parse_args()

    f4a = load_summary(args.fuzz4all_summary)
    libf = load_summary(args.libfuzzer_summary)

    lines = [
        "# Comparativo de Cobertura de Código (`cJSON.c`)",
        "",
        "| Métrica (`llvm-cov`) | Fuzz4All | LibFuzzer | Diferença (F4A - LF) |",
        "| --- | --- | --- | --- |",
    ]

    for key, label in [
        ("lines", "Linhas"),
        ("regions", "Regiões"),
        ("functions", "Funções"),
        ("branches", "Branches"),
    ]:
        diff = f4a[key]["percent"] - libf[key]["percent"]
        sign = "+" if diff >= 0 else ""
        lines.append(
            f"| {label} | {fmt_metric(f4a[key])} | {fmt_metric(libf[key])} | {sign}{diff:.2f} pp |"
        )

    if args.fuzz4all_full and args.libfuzzer_full and args.fuzz4all_full.exists() and args.libfuzzer_full.exists():
        all_f4a, cov_f4a = load_covered_functions(args.fuzz4all_full)
        all_lf, cov_lf = load_covered_functions(args.libfuzzer_full)
        all_funcs = all_f4a | all_lf

        both = sorted(cov_f4a & cov_lf)
        only_f4a = sorted(cov_f4a - cov_lf)
        only_lf = sorted(cov_lf - cov_f4a)
        neither = sorted(all_funcs - (cov_f4a | cov_lf))

        lines.extend([
            "",
            "## Cobertura por Função em `cJSON.c`",
            "",
            f"- **Total de funções em `cJSON.c`**: {len(all_funcs)}",
            f"- **Cobertas por ambos**: {len(both)}",
            f"- **Exclusivas do Fuzz4All**: {len(only_f4a)}",
            f"- **Exclusivas do LibFuzzer**: {len(only_lf)}",
            f"- **Não cobertas por nenhum**: {len(neither)}",
            "",
            "### Funções cobertas apenas pelo Fuzz4All",
            "",
            ", ".join(f"`{fn}`" for fn in only_f4a) if only_f4a else "_Nenhuma._",
            "",
            "### Funções cobertas apenas pelo LibFuzzer",
            "",
            ", ".join(f"`{fn}`" for fn in only_lf) if only_lf else "_Nenhuma._",
        ])

    args.out.parent.mkdir(parents=True, exist_ok=True)
    args.out.write_text("\n".join(lines) + "\n", encoding="utf-8")
    print(f"Comparativo salvo em: {args.out}")


if __name__ == "__main__":
    main()
