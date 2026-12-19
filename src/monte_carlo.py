#!/usr/bin/env python3
"""Aproximação de pi por Monte Carlo: versão serial x versão paralela.

Exercícios 11 e 12 do AT de Sistemas Operacionais com Linux e Python.
Usa apenas a biblioteca padrão do Python 3.10+.

Como a versão paralela é organizada:

    processo principal
      |-- asyncio: coleta os blocos prontos, escreve o log e roda 20+ monitores
      '-- multiprocessing.Pool (usa 3 threads auxiliares para falar com os workers)
            |-- worker 1  -> conta hits de um bloco por vez (CPU-bound)
            |-- worker 2
            '-- ...

Exemplos:
    python3 src/monte_carlo.py
    python3 src/monte_carlo.py --modo paralelo --samples 50000000 --workers 4 --n-tasks 64
    python3 src/monte_carlo.py --n-tasks 40 --chunk-size 500000
"""

from __future__ import annotations

import argparse
import asyncio
import math
import multiprocessing as mp
import os
import random
import signal
import sys
import time
from collections import Counter
from datetime import datetime
from pathlib import Path
from typing import NamedTuple

SAMPLES_PADRAO = 10_000_000
MIN_TAREFAS_ASYNC = 20
INTERVALO_COLETA = 0.005  # segundos entre consultas ao Pool


class Bloco(NamedTuple):
    """Unidade de trabalho entregue a um worker."""

    indice: int
    samples_partial: int
    semente: str | None


class ResultadoBloco(NamedTuple):
    indice: int
    hits: int
    samples_partial: int
    pid: int


class Resultado(NamedTuple):
    pi: float
    tempo: float


# --------------------------------------------------------------------------
# Núcleo do cálculo: o mesmo código é usado pelas duas versões, para que a
# comparação de tempo meça só o efeito do paralelismo.
# --------------------------------------------------------------------------


def contar_hits(samples: int, semente: str | None = None) -> int:
    """Sorteia pontos em (-1, 1) x (-1, 1) e conta os que caem no círculo."""
    # Um gerador próprio por chamada. Sem semente, usa a entropia do kernel
    # (os.urandom), logo dois workers nunca repetem a mesma sequência.
    uniform = random.Random(semente).uniform
    hits = 0
    for _ in range(samples):
        x = uniform(-1, 1)
        y = uniform(-1, 1)
        if x**2 + y**2 <= 1:
            hits += 1
    return hits


def estimar_pi(hits: int, total: int) -> float:
    return 4 * hits / total


# --------------------------------------------------------------------------
# Versão serial
# --------------------------------------------------------------------------


def executar_serial(samples: int, seed: int | None) -> Resultado:
    inicio = time.perf_counter()
    hits = contar_hits(samples, None if seed is None else f"{seed}-serial")
    return Resultado(estimar_pi(hits, samples), time.perf_counter() - inicio)


# --------------------------------------------------------------------------
# Versão paralela: chunking + Pool
# --------------------------------------------------------------------------


def dividir_em_blocos(samples: int, n_tasks: int, seed: int | None) -> list[Bloco]:
    """Divide samples em n_tasks blocos; a sobra vai para os primeiros."""
    base, sobra = divmod(samples, n_tasks)
    return [
        Bloco(i, base + (i < sobra), None if seed is None else f"{seed}-{i}")
        for i in range(n_tasks)
    ]


def processar_bloco(bloco: Bloco) -> ResultadoBloco:
    """Etapa "map": roda dentro de um worker."""
    hits = contar_hits(bloco.samples_partial, bloco.semente)
    return ResultadoBloco(bloco.indice, hits, bloco.samples_partial, os.getpid())


def iniciar_worker() -> None:
    """Deixa o encerramento por conta do processo principal."""
    signal.signal(signal.SIGINT, signal.SIG_IGN)
    signal.signal(signal.SIGTERM, signal.SIG_DFL)


class Log:
    """Log com horário e PID de quem escreve.

    Só o processo principal escreve, então não há disputa pelo arquivo. O modo
    line-buffered entrega cada linha ao kernel na hora: `tail -f` acompanha.
    """

    def __init__(self, caminho: Path) -> None:
        caminho.parent.mkdir(parents=True, exist_ok=True)
        self._arquivo = caminho.open("w", buffering=1, encoding="utf-8")

    def escrever(self, evento: str, mensagem: str) -> None:
        agora = datetime.now().isoformat(sep=" ", timespec="milliseconds")
        self._arquivo.write(f"{agora} | pid={os.getpid()} | {evento:<9} | {mensagem}\n")

    def __enter__(self) -> Log:
        return self

    def __exit__(self, *_) -> None:
        self._arquivo.close()


class Progresso:
    """Estado da simulação, lido e alterado só pelo processo principal."""

    def __init__(self, samples: int, n_tasks: int) -> None:
        self.samples = samples
        self.n_tasks = n_tasks
        self.samples_feitos = 0
        self.hits = 0
        self.blocos_por_worker: Counter[int] = Counter()

    def somar(self, r: ResultadoBloco) -> None:
        """Etapa "reduce": acumula o resultado de um bloco."""
        self.hits += r.hits
        self.samples_feitos += r.samples_partial
        self.blocos_por_worker[r.pid] += 1

    def __str__(self) -> str:
        blocos = self.blocos_por_worker.total()
        texto = f"{100 * self.samples_feitos / self.samples:5.1f}% | blocos {blocos}/{self.n_tasks}"
        if self.samples_feitos:
            texto += f" | pi parcial={estimar_pi(self.hits, self.samples_feitos):.6f}"
        return texto


async def coletar_blocos(resultados, progresso: Progresso) -> None:
    """Recolhe os blocos prontos sem bloquear o event loop.

    next(timeout=0) devolve na hora: ou há um bloco pronto, ou lança
    TimeoutError e a corrotina cede a vez às outras tarefas.
    """
    while True:
        try:
            for _ in range(200):  # limita a rajada quando os blocos são minúsculos
                progresso.somar(resultados.next(timeout=0))
            await asyncio.sleep(0)
        except StopIteration:
            return
        except mp.TimeoutError:
            await asyncio.sleep(INTERVALO_COLETA)


async def registrar_progresso(log: Log, progresso: Progresso, intervalo: float) -> None:
    """I/O contínuo: uma linha de progresso a cada intervalo."""
    while True:
        log.escrever("PROGRESSO", str(progresso))
        await asyncio.sleep(intervalo)


async def monitorar(numero: int, log: Log, intervalo: float, atrasos: list[float]) -> None:
    """Rotina de monitoramento simulada.

    Mede quanto tempo além do pedido o sleep levou para voltar. Atraso baixo
    prova que o cálculo não está bloqueando o event loop.
    """
    ciclo = 0
    while True:
        ciclo += 1
        previsto = time.perf_counter() + intervalo
        await asyncio.sleep(intervalo)
        atraso = time.perf_counter() - previsto
        atrasos.append(atraso)
        log.escrever("MONITOR", f"tarefa={numero:02d} ciclo={ciclo} atraso={atraso * 1000:.2f} ms")


async def coordenar(pool, blocos: list[Bloco], progresso: Progresso, log: Log, args) -> list[float]:
    """Mantém juntos a coleta dos blocos, o log e os monitores."""
    atrasos: list[float] = []
    # chunksize=1: o agrupamento já foi feito por nós, cada item é um bloco.
    resultados = pool.imap_unordered(processar_bloco, blocos, chunksize=1)

    auxiliares = [asyncio.create_task(registrar_progresso(log, progresso, args.intervalo_log))]
    auxiliares += [
        asyncio.create_task(monitorar(i, log, args.intervalo_monitor, atrasos))
        for i in range(1, args.tarefas_async + 1)
    ]
    try:
        await coletar_blocos(resultados, progresso)
    finally:
        for tarefa in auxiliares:
            tarefa.cancel()
        await asyncio.gather(*auxiliares, return_exceptions=True)
    return atrasos


def executar_paralelo(args) -> Resultado:
    # fork é o método clássico do Linux: os workers nascem como filhos diretos
    # do processo principal, o que deixa a árvore de processos fácil de ler.
    metodo = "fork" if "fork" in mp.get_all_start_methods() else None
    progresso = Progresso(args.samples, args.n_tasks)

    with Log(args.log_file) as log:
        log.escrever(
            "INICIO",
            f"samples={args.samples} workers={args.workers} n_tasks={args.n_tasks} "
            f"chunk_size={args.chunk_size} tarefas_async={args.tarefas_async}",
        )
        # O cronômetro inclui criar e encerrar o Pool: é custo real da versão paralela.
        inicio = time.perf_counter()
        blocos = dividir_em_blocos(args.samples, args.n_tasks, args.seed)
        with mp.get_context(metodo).Pool(args.workers, initializer=iniciar_worker) as pool:
            print(f"  PID principal: {os.getpid()}", flush=True)
            print(f"  PIDs workers : {' '.join(str(p.pid) for p in mp.active_children())}", flush=True)
            atrasos = asyncio.run(coordenar(pool, blocos, progresso, log, args))
            pool.close()
            pool.join()
        tempo = time.perf_counter() - inicio

        pi = estimar_pi(progresso.hits, progresso.samples_feitos)
        log.escrever("PROGRESSO", str(progresso))
        for pid, quantidade in sorted(progresso.blocos_por_worker.items()):
            log.escrever("WORKER", f"worker_pid={pid} blocos={quantidade}")
        log.escrever("FIM", f"pi={pi:.8f} tempo={tempo:.3f}s")

    distribuicao = ", ".join(f"{p}: {q}" for p, q in sorted(progresso.blocos_por_worker.items()))
    print(f"  Blocos por worker: {distribuicao}")
    print(f"  Tarefas asyncio  : {args.tarefas_async} ({len(atrasos)} ciclos completos)")
    if atrasos:
        media = 1000 * sum(atrasos) / len(atrasos)
        print(f"  Atraso dos monitores: médio {media:.2f} ms, máximo {1000 * max(atrasos):.2f} ms")
    print(f"  Log: {args.log_file}")
    return Resultado(pi, tempo)


# --------------------------------------------------------------------------
# Saída e linha de comando
# --------------------------------------------------------------------------


def imprimir_resultado(nome: str, r: Resultado) -> None:
    print(f"  pi estimado   : {r.pi:.8f}")
    print(f"  Erro absoluto : {abs(r.pi - math.pi):.8f}")
    print(f"  Tempo {nome:<8}: {r.tempo:.3f} s\n", flush=True)


def imprimir_comparacao(serial: Resultado, paralelo: Resultado, workers: int) -> None:
    speedup = serial.tempo / paralelo.tempo
    print("=== COMPARAÇÃO ===")
    print(f"  {'':<15}{'Serial':>14}{'Paralela':>14}")
    print(f"  {'Tempo (s)':<15}{serial.tempo:>14.3f}{paralelo.tempo:>14.3f}")
    print(f"  {'pi estimado':<15}{serial.pi:>14.8f}{paralelo.pi:>14.8f}")
    print(
        f"  {'Erro absoluto':<15}{abs(serial.pi - math.pi):>14.8f}"
        f"{abs(paralelo.pi - math.pi):>14.8f}"
    )
    print(f"  math.pi = {math.pi:.8f}")
    print(f"\n  Speedup    Sp = Ts / Tp = {speedup:.2f}x")
    print(f"  Eficiência E  = Sp / {workers} = {100 * speedup / workers:.1f}%")
    if workers > 1:
        # Lei de Amdahl resolvida para a fração sequencial (métrica de Karp-Flatt).
        f = (1 / speedup - 1 / workers) / (1 - 1 / workers)
        if f > 0:
            print(f"  Fração não paralelizada estimada (Amdahl): f = {100 * f:.2f}%")
            print(f"  Limite teórico com infinitos núcleos     : 1 / f = {1 / f:.1f}x")
        else:
            print("  Speedup igual ou acima do ideal: f não pode ser estimada nesta medição.")


def inteiro_positivo(texto: str) -> int:
    valor = int(texto.replace("_", ""))
    if valor < 1:
        raise argparse.ArgumentTypeError("deve ser um inteiro maior que zero")
    return valor


def segundos(texto: str) -> float:
    valor = float(texto)
    if not 0.01 <= valor < math.inf:
        raise argparse.ArgumentTypeError("deve ser de pelo menos 0.01 segundo")
    return valor


def nucleos_disponiveis() -> int:
    """Núcleos que este processo pode usar (respeita taskset/cpuset)."""
    if hasattr(os, "sched_getaffinity"):
        return len(os.sched_getaffinity(0))
    return os.cpu_count() or 1


def ler_argumentos() -> argparse.Namespace:
    p = argparse.ArgumentParser(description="Aproximação de pi por Monte Carlo, serial e paralela.")
    p.add_argument("--modo", choices=("serial", "paralelo", "comparar"), default="comparar")
    p.add_argument("--samples", type=inteiro_positivo,
                   help=f"total de pontos (padrão: {SAMPLES_PADRAO})")
    p.add_argument("--workers", type=inteiro_positivo, default=nucleos_disponiveis(),
                   help="processos do Pool (padrão: núcleos disponíveis = %(default)s)")
    p.add_argument("--n-tasks", type=inteiro_positivo,
                   help="número de blocos (padrão: 8 por worker)")
    p.add_argument("--chunk-size", type=inteiro_positivo,
                   help="iterações por bloco; com --n-tasks, o total é n_tasks x chunk_size")
    p.add_argument("--log-file", type=Path, default=Path("logs/monte_carlo.log"))
    p.add_argument("--intervalo-log", type=segundos, default=0.5,
                   help="segundos entre linhas de progresso (padrão: %(default)s)")
    p.add_argument("--tarefas-async", type=inteiro_positivo, default=MIN_TAREFAS_ASYNC,
                   help=f"tarefas asyncio simultâneas (mínimo e padrão: {MIN_TAREFAS_ASYNC})")
    p.add_argument("--intervalo-monitor", type=segundos, default=1.0,
                   help="segundos do asyncio.sleep de cada monitor (padrão: %(default)s)")
    p.add_argument("--seed", type=int, help="semente, para repetir exatamente o mesmo resultado")
    args = p.parse_args()

    if args.tarefas_async < MIN_TAREFAS_ASYNC:
        p.error(f"--tarefas-async deve ser no mínimo {MIN_TAREFAS_ASYNC}")

    # samples = n_tasks x chunk_size: com dois valores, o terceiro está definido.
    if args.n_tasks and args.chunk_size:
        total = args.n_tasks * args.chunk_size
        if args.samples and args.samples != total:
            p.error(f"--samples ({args.samples}) difere de n_tasks x chunk_size ({total}); "
                    "informe só dois dos três")
        args.samples = total
    else:
        args.samples = args.samples or SAMPLES_PADRAO
        if args.chunk_size:
            args.n_tasks = math.ceil(args.samples / args.chunk_size)
        else:
            args.n_tasks = args.n_tasks or args.workers * 8
    if args.n_tasks > args.samples:
        p.error("há mais blocos do que amostras; reduza --n-tasks")
    args.chunk_size = math.ceil(args.samples / args.n_tasks)
    return args


def encerrar(*_) -> None:
    """SIGTERM (kill, docker stop) encerra pelo mesmo caminho do Ctrl+C."""
    raise KeyboardInterrupt


def main() -> int:
    args = ler_argumentos()
    signal.signal(signal.SIGTERM, encerrar)

    print("=== CONFIGURAÇÃO ===")
    print(f"  Python {sys.version.split()[0]}, {nucleos_disponiveis()} núcleo(s) disponível(is)")
    print(f"  samples={args.samples}  workers={args.workers}  "
          f"n_tasks={args.n_tasks}  chunk_size={args.chunk_size}\n", flush=True)

    serial = paralelo = None
    try:
        if args.modo in ("serial", "comparar"):
            print(f"=== VERSÃO SERIAL (PID {os.getpid()}) ===", flush=True)
            serial = executar_serial(args.samples, args.seed)
            imprimir_resultado("serial", serial)
        if args.modo in ("paralelo", "comparar"):
            print("=== VERSÃO PARALELA ===", flush=True)
            paralelo = executar_paralelo(args)
            imprimir_resultado("paralelo", paralelo)
    except KeyboardInterrupt:
        print("\nInterrompido antes do fim.", file=sys.stderr)
        return 130

    if serial and paralelo:
        imprimir_comparacao(serial, paralelo, args.workers)
    return 0


if __name__ == "__main__":
    sys.exit(main())
