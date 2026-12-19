#!/usr/bin/env bash
# Exercício 8: gerenciador de pacotes. Nada é instalado: a instalação é só
# simulada (-s) e o `apt-get update` atualiza apenas a lista de pacotes.
source "$(dirname "$0")/comum.sh"
pedir_sudo

simulacao() {
    exec_cmd 'grep -E "^(PRETTY_NAME|ID|ID_LIKE)=" /etc/os-release'
    exec_cmd 'command -v apt apt-get dpkg'
    exec_cmd 'apt --version; dpkg --version | head -n 1'
    exec_cmd 'dpkg -l | grep -c ^ii'
    nota 'Inst = desempacotar, Conf = configurar. Com -s, nada é alterado.'
    exec_cmd 'apt-get install -s cowsay | tail -n 8'
    exec_cmd 'dpkg -s cowsay 2>&1 | head -n 1'
    exec_cmd 'apt-get upgrade -s | grep -E "^[0-9]+ upgraded"'
}

processos_apt() {
    exec_cmd 'sudo apt-get update > laboratorio/apt-update.txt 2>&1 & PID=$!'
    nota 'Fotografias dos processos enquanto o comando roda: PID, PPID, usuário, estado, %CPU, comando'
    local i=0 foto anterior=''
    while kill -0 "$PID" 2>/dev/null && ((i < 100)); do
        foto=$(ps -eo pid,ppid,user,stat,%cpu,args | grep -E 'apt-get update|/apt/methods/|/bin/dpkg|appstreamcli|cnf-update-db' | grep -v grep | cut -c1-120)
        # Mostra só quando o conjunto de PIDs muda
        if [[ -n $foto && $(awk '{print $1}' <<<"$foto") != "$anterior" ]]; then
            printf '\n[%s]\n%s\n' "$(date +%T.%1N)" "$foto"
            anterior=$(awk '{print $1}' <<<"$foto")
        fi
        i=$((i + 1))
        sleep 0.2
    done
    wait "$PID"
    exec_cmd 'tail -n 3 laboratorio/apt-update.txt'
    exec_cmd 'pgrep -a apt-get || echo "nenhum processo do apt-get restante"'
}

etapa ex08-1 'Gerenciador de pacotes e simulação' simulacao
etapa ex08-2 'Processos criados pelo apt-get' processos_apt
