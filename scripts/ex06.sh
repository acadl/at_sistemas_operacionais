#!/usr/bin/env bash
# Exercício 6: discos, partições e sistemas de arquivos (somente leitura)
source "$(dirname "$0")/comum.sh"
exigir lsblk lsof iostat pidstat
pedir_sudo

particoes() {
    exec_cmd 'lsblk -e 7 -o NAME,TYPE,SIZE,FSTYPE,FSUSE%,MOUNTPOINTS,PARTTYPENAME'
    exec_cmd 'sudo fdisk -l 2>/dev/null | grep -vE "loop" | grep -E "^Disk /dev|^Disklabel|^Device|^/dev"'
    exec_cmd 'df -hT -x tmpfs -x squashfs -x efivarfs -x overlay'
    exec_cmd 'grep -vE "^#|^$" /etc/fstab'
    exec_cmd 'swapon --show'
}

processos_disco() {
    cd "$LAB" || return
    nota 'Gera escrita real em um arquivo comum (nunca direto no dispositivo)'
    exec_cmd "timeout 20 bash -c 'while :; do dd if=/dev/zero of=teste.bin bs=1M count=200 conv=fsync status=none; done' & PID=\$!"
    PROCESSOS+=("$PID")
    sleep 2
    exec_cmd 'lsof teste.bin'
    nota 'Leitura e escrita por processo (média de 3 s)'
    exec_cmd 'sudo pidstat -d 3 1 | grep -v Average'
    nota 'Uso por dispositivo no mesmo período'
    exec_cmd 'iostat -dxy -k 3 1 | grep -vE "loop|ram" | cut -c1-130'
    nota 'Processos com arquivos abertos na partição raiz'
    exec_cmd 'sudo lsof -w / 2>/dev/null | awk '"'"'NR > 1 {print $1}'"'"' | sort | uniq -c | sort -nr | head -n 8'
    kill "$PID" 2>/dev/null
    wait "$PID" 2>/dev/null
    rm -f teste.bin
}

etapa ex06-1 'Dispositivos, partições e montagens' particoes
etapa ex06-2 'Processos que acessam o armazenamento' processos_disco
