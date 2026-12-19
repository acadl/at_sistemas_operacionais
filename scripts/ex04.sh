#!/usr/bin/env bash
# Exercício 4: kernel, abstrações e escalonamento
source "$(dirname "$0")/comum.sh"
exigir strace taskset

prioridades() {
    exec_cmd 'uname -sr'
    nota 'A fronteira usuário/kernel: syscalls feitas por um simples ls'
    exec_cmd 'strace -c -S calls ls / 2>&1 > /dev/null | head -n 12'
    nota 'CLS = classe, PRI = prioridade, NI = nice, PSR = núcleo em uso'
    exec_cmd 'ps -eo pid,user,cls,rtprio,pri,ni,psr,stat,%cpu,comm --sort=-%cpu | head -n 8'
    nota 'Processos de tempo real (classe diferente de TS)'
    exec_cmd "ps -eo pid,user,cls,rtprio,pri,ni,psr,stat,comm | awk 'NR == 1 || \$3 != \"TS\"' | head -n 7"
    nota 'Processos com nice diferente de 0'
    exec_cmd "ps -eo pid,user,cls,pri,ni,stat,comm | awk 'NR == 1 || (\$5 != 0 && \$5 != \"-\")' | head -n 12"
    nota 'Quantos processos em cada classe de escalonamento'
    exec_cmd 'ps -eo cls --no-headers | sort | uniq -c'
}

escalonamento() {
    nota 'Dois laços infinitos disputam o MESMO núcleo: um com nice 0, outro com nice 10'
    exec_cmd "taskset -c 0 bash -c 'while :; do :; done' & A=\$!"
    exec_cmd "taskset -c 0 nice -n 10 bash -c 'while :; do :; done' & B=\$!"
    PROCESSOS+=("$A" "$B")
    sleep 5
    exec_cmd 'ps -o pid,cls,pri,ni,psr,stat,etime,time,cmd -p $A,$B'
    exec_cmd 'top -b -d 3 -n 2 -p $A,$B | tail -n 3'
    nota 'Trocas de contexto: involuntárias = o kernel tirou o processo da CPU'
    exec_cmd 'grep ctxt /proc/$A/status /proc/$B/status'
    nota 'Aumentar o nice de A para 10 iguala a disputa'
    exec_cmd 'renice -n 10 -p $A'
    exec_cmd 'top -b -d 3 -n 2 -p $A,$B | tail -n 3'
    exec_cmd 'kill $A $B'
}

etapa ex04-1 'Syscalls, classes e prioridades' prioridades
etapa ex04-2 'Escalonador em ação: nice 0 x nice 10' escalonamento
