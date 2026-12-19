#!/usr/bin/env bash
# Exercício 5: dispositivos e sysfs
source "$(dirname "$0")/comum.sh"
exigir strace lsof lsblk

dispositivos() {
    exec_cmd 'ls /sys'
    exec_cmd 'findmnt /sys'
    nota 'Armazenamento (sem loop e ram). size está em setores de 512 bytes'
    exec_cmd 'ls -l /sys/block | grep -vE "loop|ram" | cut -c1-150'
    echo
    printf '%-9s %9s %10s %9s  %s\n' DISCO GiB ROTACIONAL REMOVIVEL MODELO
    local d nome modelo
    for d in /sys/block/*; do
        nome=${d##*/}
        [[ $nome == loop* || $nome == *ram* ]] && continue
        modelo=$(cat "$d/device/model" 2>/dev/null || echo '-')
        printf '%-9s %9.1f %10s %9s  %s\n' "$nome" \
            "$(awk '{print $1 * 512 / 1024^3}' "$d/size")" \
            "$(cat "$d/queue/rotational")" "$(cat "$d/removable")" "$modelo"
    done
    exec_cmd 'DISCO=$(lsblk -dno NAME,TYPE | awk '"'"'$2 == "disk" && $1 !~ /ram/ {print $1; exit}'"'"'); echo $DISCO'
    exec_cmd 'cat /sys/block/$DISCO/queue/scheduler'
    exec_cmd 'cat /sys/block/$DISCO/stat'
    nota 'Dispositivos de entrada'
    exec_cmd 'ls /sys/class/input'
    exec_cmd 'grep -H . /sys/class/input/input*/name'
}

monitoramento() {
    local disco
    disco=$(lsblk -dno NAME,TYPE | awk '$2 == "disk" && $1 !~ /ram/ {print $1; exit}')
    ARQ="/sys/block/$disco/stat"
    nota 'Um leitor do sysfs em segundo plano: relê as estatísticas do disco a cada 0,5 s'
    exec_cmd 'ARQ='"$ARQ"
    exec_cmd 'bash -c '"'"'exec 3<"$1"; while cat "$1" >/dev/null; do sleep 0.5; done'"'"' leitor "$ARQ" & PID=$!'
    PROCESSOS+=("$PID")
    sleep 2
    exec_cmd 'ps -o pid,ppid,user,stat,%cpu,%mem,etime,cmd -p $PID --ppid $PID'
    exec_cmd 'ls -l /proc/$PID/fd/3'
    exec_cmd 'lsof -p $PID 2>/dev/null | grep -E "COMMAND|/sys/|sysfs"'
    exec_cmd 'kill $PID'
    nota 'lsblk também busca no sysfs o que mostra: os arquivos que ele abre'
    exec_cmd 'strace -f -e trace=openat lsblk 2>&1 >/dev/null | grep -v ENOENT | grep -E "/sys|queue|size|dev" | head -n 8'
}

etapa ex05-1 'Armazenamento e entrada no sysfs' dispositivos
etapa ex05-2 'Processos que leem o sysfs' monitoramento
