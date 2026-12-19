#!/usr/bin/env bash
# Exercício 10: sinais e controle manual de processos
source "$(dirname "$0")/comum.sh"

cpu_agora() { top -b -d 1 -n 2 -p "$1" | tail -n 1 | awk '{print "CPU agora: " $9 "%  estado: " $8}'; }

pausar_retomar() {
    nota 'yes escreve sem parar: um processo longo que ocupa a CPU'
    exec_cmd 'yes > /dev/null & PID=$!'
    PROCESSOS+=("$PID")
    sleep 1
    exec_cmd 'ps -o pid,ppid,stat,time,cmd -p $PID'
    exec_cmd 'cpu_agora $PID'
    exec_cmd 'kill -STOP $PID; sleep 0.3; ps -o pid,stat,time,cmd -p $PID'
    exec_cmd 'cpu_agora $PID'
    nota 'Pausado, o processo continua existindo, com memória e arquivos abertos'
    exec_cmd 'kill -CONT $PID; sleep 0.3; ps -o pid,stat,time,cmd -p $PID'
    exec_cmd 'cpu_agora $PID'
    nota 'wait devolve 128 + número do sinal: 143 = 128 + 15 (SIGTERM)'
    exec_cmd 'kill -TERM $PID; wait $PID; echo "código de saída: $?"'
}

term_x_kill() {
    nota 'Este processo intercepta o SIGTERM e decide continuar'
    exec_cmd "bash -c 'trap \"echo [processo] SIGTERM recebido e ignorado\" TERM; while :; do sleep 0.2; done' & PID=\$!"
    PROCESSOS+=("$PID")
    sleep 0.5
    exec_cmd 'kill -TERM $PID; sleep 0.5; ps -o pid,stat,etime,cmd -p $PID'
    nota 'SigCgt = sinais capturados (máscara em hexadecimal; 0x4000 = SIGTERM)'
    exec_cmd 'grep -E "SigCgt" /proc/$PID/status'
    nota 'SIGKILL é aplicado pelo kernel e não pode ser capturado: 137 = 128 + 9'
    exec_cmd 'kill -KILL $PID; wait $PID; echo "código de saída: $?"'
    exec_cmd 'ps -p $PID || echo "processo não existe mais"'
    exec_cmd 'kill -l | head -n 4'
}

etapa ex10-1 'SIGSTOP, SIGCONT e SIGTERM' pausar_retomar
etapa ex10-2 'SIGTERM ignorado x SIGKILL' term_x_kill
