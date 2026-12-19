#!/usr/bin/env bash
# Exercício 12: o programa do Exercício 11 dentro de um container
# Mesmas variáveis do ex11.sh: SAMPLES, WORKERS, N_TASKS
source "$(dirname "$0")/comum.sh"
exigir pidstat pstree
pedir_sudo
detectar_docker
IMAGEM=at-monte-carlo
NOME=at-mc
WORKERS=${WORKERS:-$(nproc)}
SAMPLES=${SAMPLES:-$((WORKERS * 20000000))}
N_TASKS=${N_TASKS:-$((WORKERS * 8))}
# --user: o log nasce no host com o seu usuário como dono, não como root
OPCOES="--user $(id -u):$(id -g) -v \"$RAIZ/logs:/app/logs\""
$DOCKER rm -f "$NOME" >/dev/null 2>&1

construcao() {
    exec_cmd 'cat Dockerfile | grep -vE "^#|^$"'
    exec_cmd "$DOCKER build -q -t $IMAGEM ."
    exec_cmd "$DOCKER images $IMAGEM"
    nota 'Os parâmetros depois do nome da imagem vão para o programa'
    exec_cmd "$DOCKER run --rm $OPCOES $IMAGEM --modo paralelo --samples 4000000 --workers 2 --n-tasks 10 --log-file logs/ex12-teste.log"
}

monitoramento() {
    exec_cmd "$DOCKER run -d --name $NOME $OPCOES $IMAGEM --modo paralelo --samples $((SAMPLES * 4)) --workers $WORKERS --n-tasks $((N_TASKS * 4)) --log-file logs/ex12.log"
    sleep 2
    nota 'Processo principal do container, com o PID que ele tem no host'
    exec_cmd "PID=\$($DOCKER inspect -f '{{.State.Pid}}' $NOME); echo \$PID"
    exec_cmd 'pstree -p $PID'
    exec_cmd 'ps -o pid,ppid,user,psr,stat,%cpu,%mem,rss,cmd -p $PID --ppid $PID'
    nota 'NSpid: PID no host e PID dentro do container (o principal é o 1)'
    exec_cmd 'grep -H NSpid /proc/$PID/status $(pgrep -P $PID | sed "s|.*|/proc/&/status|")'
    exec_cmd 'pidstat -u -r -p $PID,$(pgrep -d, -P $PID) 3 1 | grep -v Average'
    exec_cmd "$DOCKER stats --no-stream $NOME"
    nota 'O log, escrito dentro do container, já aparece no host'
    exec_cmd 'ls -l logs/ex12.log; grep PROGRESSO logs/ex12.log | tail -n 2'
}

persistencia() {
    nota 'Espera o container da etapa anterior terminar'
    exec_cmd "$DOCKER wait $NOME"
    exec_cmd "$DOCKER logs $NOME"
    exec_cmd "$DOCKER rm $NOME"
    nota 'O container foi removido, o log continua no host. pid=1 é o PID no namespace.'
    exec_cmd 'grep -v MONITOR logs/ex12.log | tail -n 4'
}

comparacao() {
    local i
    nota "Mesma carga nos dois ambientes, 3 vezes, alternando: $SAMPLES pontos, $WORKERS workers"
    printf '%10s %14s %14s\n' rodada host container
    local args="--modo paralelo --samples $SAMPLES --workers $WORKERS --n-tasks $N_TASKS"
    for i in 1 2 3; do
        printf '%10s %14s %14s\n' "$i" \
            "$(eval "python3 src/monte_carlo.py $args --log-file laboratorio/host.log" | awk '/Tempo/ {print $3 " s"}')" \
            "$(eval "$DOCKER run --rm $OPCOES $IMAGEM $args --log-file logs/ex12-comp.log" | awk '/Tempo/ {print $3 " s"}')"
    done
    exec_cmd 'python3 --version'
    exec_cmd "$DOCKER run --rm --entrypoint python3 $IMAGEM --version"
    nota 'Limite de recursos: mesmos workers, mas só 1 núcleo de CPU permitido pelo cgroup'
    exec_cmd "$DOCKER run --rm --cpus 1 --memory 512m $OPCOES $IMAGEM $args --log-file logs/ex12-limite.log | grep -E 'núcleo|Tempo'"
}

etapa ex12-1 'Build e execução parametrizada' construcao
etapa ex12-2 'Processos do container vistos do host' monitoramento
etapa ex12-3 'Resultado e log persistido' persistencia
etapa ex12-4 'Host x container e limite de CPU' comparacao
