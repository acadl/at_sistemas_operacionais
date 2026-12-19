#!/usr/bin/env python3
"""Junta os capítulos de relatorio/ em um PDF, com screenshots e logs.

Uso: python3 scripts/gerar_relatorio.py

Marcas aceitas nos capítulos, cada uma em sua própria linha:
    {{imagem:ex01-1|legenda}}     evidencias/screenshots/ex01-1.png (e 1b, 1c...)
    {{codigo:src/arquivo.py|python}}
    {{preencher:o que escrever}}  trecho que depende da sua máquina
O que faltar sai em vermelho no PDF e em uma lista no terminal.
"""

import html
import re
import shutil
import subprocess
import sys
from datetime import date
from pathlib import Path

RAIZ = Path(__file__).resolve().parent.parent
RELATORIO = RAIZ / "relatorio"
EVIDENCIAS = RAIZ / "evidencias"
MONTADO = RELATORIO / "_montado.md"
PDF = RAIZ / "relatorio_AT.pdf"
MARCA = re.compile(r"^\{\{(\w+):([^|}]+)(?:\|([^}]*))?\}\}$", re.MULTILINE)

pendencias: list[str] = []


def pendente(texto: str) -> str:
    pendencias.append(texto)
    return f'<div class="pendente">PENDENTE: {html.escape(texto)}</div>'


def bloco_codigo(texto: str, linguagem: str = "") -> str:
    return f"~~~~~{linguagem}\n{texto.rstrip()}\n~~~~~"


def imagem(ident: str, legenda: str) -> str:
    pasta = EVIDENCIAS / "screenshots"
    achadas = sorted(pasta.glob(f"{ident}.png")) + sorted(pasta.glob(f"{ident}[b-z].png"))
    if not achadas:
        return pendente(f"screenshot {ident}.png ({legenda})")
    partes = []
    for i, arquivo in enumerate(achadas, 1):
        parte = f" (parte {i})" if len(achadas) > 1 else ""
        partes.append(
            f'<figure><img src="{arquivo.relative_to(RAIZ).as_posix()}" alt="{html.escape(legenda)}">'
            f"<figcaption>{ident}: {html.escape(legenda)}{parte}</figcaption></figure>"
        )
    return "\n\n".join(partes)


def resolver(m: re.Match) -> str:
    tipo, valor, extra = m[1], m[2].strip(), (m[3] or "").strip()
    if tipo == "imagem":
        return imagem(valor, extra)
    if tipo == "codigo":
        return bloco_codigo((RAIZ / valor).read_text(encoding="utf-8"), extra)
    if tipo == "preencher":
        return pendente(valor)
    sys.exit(f"Marca desconhecida no relatório: {m[0]}")


def apendice() -> str:
    """Saídas completas gravadas pelos scripts, na ordem dos exercícios."""
    partes = ["# Apêndice A: saídas completas dos comandos\n"]
    logs = sorted((EVIDENCIAS / "logs").glob("ex*.txt"))
    if not logs:
        partes.append(pendente("rodar os scripts ex01.sh a ex12.sh, que gravam as saídas"))
    for log in logs:
        linhas = log.read_text(encoding="utf-8", errors="replace").splitlines()
        titulo = linhas[0].strip("= ").replace(" | ", ": ") if linhas else log.stem
        partes += [f"## {titulo}\n", bloco_codigo("\n".join(linhas[1:]).strip()), ""]
    return "\n".join(partes)


def main() -> None:
    for programa in ("pandoc", "weasyprint"):
        if not shutil.which(programa):
            sys.exit(f"Falta o {programa}. Rode antes: bash scripts/00-preparar-ubuntu.sh")

    capitulos = [p.read_text(encoding="utf-8") for p in sorted(RELATORIO.glob("[0-9][0-9].md"))]
    texto = "\n\n".join([MARCA.sub(resolver, c) for c in capitulos] + [apendice()])
    MONTADO.write_text(texto, encoding="utf-8")

    subprocess.run(
        ["pandoc", str(MONTADO), "--from=markdown", "--to=html5", "--standalone",
         "--toc", "--toc-depth=1", "--highlight-style=tango",
         f"--metadata-file={RELATORIO / 'capa.yaml'}", f"--metadata=date:{date.today():%d/%m/%Y}",
         "--css=relatorio/estilo.css", "--pdf-engine=weasyprint", f"--output={PDF}"],
        check=True, cwd=RAIZ,
    )
    print(f"PDF gerado: {PDF}")
    if pendencias:
        print(f"\nFaltam {len(pendencias)} itens:")
        for item in pendencias:
            print(f"  - {item}")


if __name__ == "__main__":
    main()
