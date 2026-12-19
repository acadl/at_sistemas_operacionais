#!/usr/bin/env bash
# Exercício 2: navegação e inspeção de arquivos do sistema
source "$(dirname "$0")/comum.sh"
exigir file lsof

navegacao() {
    exec_cmd 'pwd'
    exec_cmd 'cd /etc && pwd'
    exec_cmd 'ls -lh | head -n 8'
    exec_cmd 'cd ../var/log && pwd'
    exec_cmd 'ls -lah | head -n 14'
    exec_cmd 'cd - && cd ~ && pwd'
    exec_cmd 'cd /usr/bin && ls | wc -l'
}

inspecao() {
    nota 'file lê o conteúdo, não a extensão'
    exec_cmd 'file /etc/hosts /etc/os-release /usr/bin/ls /bin/sh /var/log/dpkg.log /var/log/wtmp /dev/null'
    exec_cmd 'file -L /bin/sh'
    nota 'Leitura sem edição'
    exec_cmd 'cat /etc/os-release'
    exec_cmd 'head -n 5 /etc/passwd'
    exec_cmd 'tail -n 5 /var/log/dpkg.log'
    nota 'A data de modificação não muda com a leitura'
    exec_cmd 'stat -c "%n | modificado: %y | permissões: %A | dono: %U" /etc/passwd /var/log/dpkg.log'
}

monitoramento() {
    nota 'tail -F mantém o log aberto em segundo plano, só para leitura'
    exec_cmd 'tail -F /var/log/dpkg.log > /dev/null 2>&1 & PID=$!'
    PROCESSOS+=("$PID")
    sleep 1
    exec_cmd 'ps -o pid,ppid,user,%cpu,%mem,stat,cmd -p $PID'
    nota 'Na coluna FD, o "r" indica arquivo aberto só para leitura'
    exec_cmd 'lsof -p $PID 2>/dev/null | grep -E "COMMAND|dpkg.log"'
    exec_cmd 'ls -l /proc/$PID/fd'
    nota 'Caminho inverso: partindo do arquivo, achar quem o lê'
    exec_cmd 'lsof /var/log/dpkg.log 2>/dev/null'
    exec_cmd 'kill $PID; sleep 0.5; ps -p $PID || echo "processo encerrado"'
}

etapa ex02-1 'Navegação por /etc, /var/log e /usr/bin' navegacao
etapa ex02-2 'Tipo e conteúdo dos arquivos' inspecao
etapa ex02-3 'Processos que leem os arquivos' monitoramento
