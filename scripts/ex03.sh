#!/usr/bin/env bash
# Exercício 3: manipulação de arquivos, pipelines e controle de processos
source "$(dirname "$0")/comum.sh"

manipulacao() {
    exec_cmd 'cd laboratorio && pwd'
    exec_cmd 'mkdir -p ex03/logs ex03/saida && cd ex03'
    nota 'Trabalha em uma cópia do log do sistema; o original não é tocado'
    exec_cmd 'journalctl -n 5000 --no-pager > logs/sistema.log 2>/dev/null; wc -l logs/sistema.log'
    exec_cmd 'cp /var/log/dpkg.log logs/ && touch saida/vazio.txt && mv saida/vazio.txt saida/rascunho.txt'
    exec_cmd 'find . -type f | sort'
    exec_cmd 'find . -type f -name "*.log" | xargs wc -l'
    exec_cmd 'rm saida/rascunho.txt && ls saida | wc -l'
    nota 'Pipeline 1: quantas operações de cada tipo o dpkg registrou'
    exec_cmd "cat logs/dpkg.log | awk '{print \$3}' | sort | uniq -c | sort -nr | head -n 6"
    nota 'Pipeline 2: quais programas mais registraram erros, falhas ou avisos'
    exec_cmd "grep -iE 'error|fail|warn' logs/sistema.log | awk '{print \$5}' | sed -E 's/\\[[0-9]+\\]?:?//; s/:\$//' | sort | uniq -c | sort -nr | head -n 8 | tee saida/resumo.txt"
}

# Alimenta um log próprio, para o pipeline contínuo sempre ter o que filtrar.
gerar_log() {
    local niveis=(INFO INFO INFO WARN ERROR) i=0
    while true; do
        i=$((i + 1))
        echo "$(date +%T) ${niveis[i % 5]} aplicacao: evento $i"
        sleep 0.2
    done
}

segundo_plano() {
    cd "$LAB" || return
    mkdir -p ex03/saida
    : > ex03/app.log
    gerar_log >> ex03/app.log &
    PROCESSOS+=("$!")

    nota 'app.log recebe 5 linhas por segundo. O pipeline filtra só WARN e ERROR.'
    nota 'setsid põe o pipeline em um grupo próprio: PGID = PID do líder'
    exec_cmd "setsid bash -c 'tail -n 0 -F ex03/app.log | grep --line-buffered -E \"WARN|ERROR\" > ex03/saida/alertas.txt' & PID=\$!"
    PROCESSOS+=("-$PID")
    sleep 3
    nota 'Um processo para cada comando do pipeline, rodando ao mesmo tempo'
    exec_cmd 'ps -o pid,ppid,pgid,stat,%cpu,%mem,etime,cmd -g $PID'
    nota 'O pipe que liga tail (saída 1) ao grep (entrada 0)'
    exec_cmd 'for p in $(pgrep -g $PID "tail|grep"); do echo "$p $(cat /proc/$p/comm): 0=$(readlink /proc/$p/fd/0) 1=$(readlink /proc/$p/fd/1)"; done'
    exec_cmd 'tail -n 4 ex03/saida/alertas.txt'

    nota '--- Controle do pipeline por sinais (o "-" antes do PID atinge o grupo todo) ---'
    exec_cmd 'kill -STOP -- -$PID; sleep 0.3; ps -o pid,stat,cmd -g $PID'
    exec_cmd 'wc -l < ex03/saida/alertas.txt; sleep 2; wc -l < ex03/saida/alertas.txt'
    nota 'Pausado: o arquivo não cresceu. Agora, retomar.'
    exec_cmd 'kill -CONT -- -$PID; sleep 2; wc -l < ex03/saida/alertas.txt; ps -o pid,stat,cmd -g $PID'
    exec_cmd 'kill -TERM -- -$PID; sleep 0.5; pgrep -g $PID -r R,S,T || echo "pipeline encerrado"'
}

etapa ex03-1 'Arquivos e pipelines de filtragem' manipulacao
etapa ex03-2 'Pipeline em segundo plano: monitorar e controlar' segundo_plano

if [[ -t 1 && -z ${SEM_PAUSA:-} ]]; then
    echo "Falta o ex03-3, feito à mão no terminal (jobs, fg, bg, Ctrl+Z e Ctrl+C)."
    echo "O passo a passo está em ROTEIRO.md."
fi
