#!/usr/bin/env bash
# Exercício 1: inspeção inicial do sistema e processos ativos
source "$(dirname "$0")/comum.sh"

estado() {
    exec_cmd 'date'
    exec_cmd 'uptime'
    exec_cmd 'nproc'
    exec_cmd 'free -h'
    exec_cmd 'df -h -x tmpfs -x squashfs -x efivarfs'
}

processos() {
    exec_cmd 'ps -e --no-headers | wc -l'
    nota 'Os 12 processos que mais usam CPU'
    exec_cmd 'ps -eo pid,ppid,user,%cpu,%mem,rss,stat,comm --sort=-%cpu | head -n 13'
    nota 'Os 8 que mais usam memória'
    exec_cmd 'ps -eo pid,user,%cpu,%mem,rss,comm --sort=-%mem | head -n 9'
    nota 'Processos críticos presentes neste sistema'
    exec_cmd 'ps -eo pid,ppid,user,%cpu,%mem,comm | grep -E "PID|systemd|kthreadd|dbus-daemon|NetworkManager|sshd|dockerd|containerd$"'
}

etapa ex01-1 'Data, uptime, memória e disco' estado
etapa ex01-2 'Processos ativos' processos
