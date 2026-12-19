#!/usr/bin/env bash
# Exercício 11: Monte Carlo serial x paralelo
# Ajuste a carga, se precisar:  SAMPLES=50000000 WORKERS=4 bash scripts/ex11.sh
source "$(dirname "$0")/comum.sh"
exigir python3 pstree pidstat
WORKERS=${WORKERS:-$(nproc)}
SAMPLES=${SAMPLES:-$((WORKERS * 20000000))}
N_TASKS=${N_TASKS:-$((WORKERS * 8))}
MC='python3 src/monte_carlo.py'

monitoramento() {
    # Carga 4x maior, para sobrar tempo de observar
    exec_cmd "$MC --modo paralelo --samples $((SAMPLES * 4)) --workers $WORKERS --n-tasks $((N_TASKS * 4)) --log-file logs/ex11-monitor.log > laboratorio/ex11.txt & PID=\$!"
    PROCESSOS+=("$PID")
    sleep 2
    nota 'O processo principal e os workers (PPID = processo principal)'
    exec_cmd 'pstree -p $PID'
    exec_cmd 'ps -o pid,ppid,user,psr,stat,%cpu,%mem,rss,etime,cmd -p $PID --ppid $PID'
    nota 'CPU de cada processo, média de 3 s (%CPU; a coluna CPU é o núcleo)'
    exec_cmd 'pidstat -u -p $PID,$(pgrep -d, -P $PID) 3 1 | grep -v Average'
    exec_cmd 'uptime'
    nota 'O log cresce enquanto o cálculo roda'
    exec_cmd 'wc -l < logs/ex11-monitor.log; sleep 2; wc -l < logs/ex11-monitor.log'
    exec_cmd 'grep PROGRESSO logs/ex11-monitor.log | tail -n 3'
    exec_cmd 'grep MONITOR logs/ex11-monitor.log | tail -n 3'
    kill "$PID" 2>/dev/null
    wait "$PID" 2>/dev/null
    nota 'Observação concluída; a simulação foi encerrada com SIGTERM.'
}

comparacao() {
    exec_cmd "$MC --modo comparar --samples $SAMPLES --workers $WORKERS --n-tasks $N_TASKS --log-file logs/ex11.log"
    exec_cmd 'grep -v MONITOR logs/ex11.log | tail -n 6'
}

tempo_paralelo() { $MC --modo paralelo --log-file "$LAB/ex11.log" "$@" | awk '/Tempo/ {print $3 " s"}'; }

estudo() {
    local n w
    nota "Tamanho do bloco: mesmos 2.000.000 de pontos, $WORKERS workers, só muda a divisão"
    printf '%10s %12s %12s\n' n_tasks chunk_size tempo
    for n in "$WORKERS" 64 1000 20000 200000; do
        printf '%10s %12s %12s\n' "$n" "$((2000000 / n))" \
            "$(tempo_paralelo --samples 2000000 --workers "$WORKERS" --n-tasks "$n")"
    done
    nota "Número de workers: mesmos 20.000.000 de pontos em 64 blocos ($(nproc) núcleos na máquina)"
    printf '%10s %12s\n' workers tempo
    for ((w = 1; w <= WORKERS * 2; w *= 2)); do
        printf '%10s %12s\n' "$w" "$(tempo_paralelo --samples 20000000 --workers "$w" --n-tasks 64)"
    done
}

etapa ex11-1 'Processos e CPU durante a execução paralela' monitoramento
etapa ex11-2 'Comparação serial x paralela' comparacao
etapa ex11-3 'Efeito do chunking e do número de workers' estudo
