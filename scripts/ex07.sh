#!/usr/bin/env bash
# Exercício 7: inicialização e systemd
source "$(dirname "$0")/comum.sh"

if [[ $(ps -p 1 -o comm=) != systemd ]]; then
    echo "O PID 1 deste sistema não é o systemd; o Exercício 7 precisa dele." >&2
    echo "Use uma máquina ou VM Ubuntu. No WSL, ative systemd=true em /etc/wsl.conf." >&2
    exit 1
fi
pedir_sudo

servicos() {
    exec_cmd 'ps -p 1 -o pid,ppid,user,comm,args'
    exec_cmd 'systemctl get-default'
    exec_cmd 'systemd-analyze'
    exec_cmd 'systemd-analyze blame | head -n 6'
    exec_cmd 'systemctl list-units --type=service --state=running --no-legend --plain | cut -c1-120'
    exec_cmd 'systemctl --failed --no-legend'
}

servico_essencial() {
    exec_cmd 'systemctl status systemd-journald --no-pager -l -n 4 | cut -c1-130'
    exec_cmd 'systemctl is-active systemd-journald; systemctl is-enabled systemd-journald'
    exec_cmd 'systemctl show systemd-journald -p MainPID,ActiveState,SubState,Restart,ActiveEnterTimestamp,ControlGroup'
    exec_cmd 'sudo journalctl -u systemd-journald --no-pager -n 5 | cut -c1-130'
}

processos_servico() {
    exec_cmd 'PID=$(systemctl show -p MainPID --value systemd-journald); echo $PID'
    exec_cmd 'ps -o pid,ppid,user,stat,%cpu,%mem,etime,cmd -p $PID'
    exec_cmd 'cat /proc/$PID/cgroup'
    exec_cmd 'top -b -d 1 -n 2 -p $PID | tail -n 2'
    nota 'Controle: reiniciar o cron (serviço não crítico) troca o processo por outro'
    exec_cmd 'systemctl show cron -p MainPID,ActiveState'
    exec_cmd 'sudo systemctl restart cron'
    exec_cmd 'systemctl show cron -p MainPID,ActiveState'
}

etapa ex07-1 'PID 1 e serviços ativos' servicos
etapa ex07-2 'Estado de um serviço essencial' servico_essencial
etapa ex07-3 'Processos do serviço' processos_servico
