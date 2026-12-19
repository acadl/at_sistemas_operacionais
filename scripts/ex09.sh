#!/usr/bin/env bash
# Exercício 9: container simples visto pelo host
source "$(dirname "$0")/comum.sh"
detectar_docker
NOME=at-simples
$DOCKER rm -f "$NOME" >/dev/null 2>&1
$DOCKER pull -q ubuntu:24.04 >/dev/null 2>&1   # para o download não sujar o screenshot

execucao() {
    exec_cmd "$DOCKER run -d --name $NOME ubuntu:24.04 sleep 600"
    exec_cmd "$DOCKER ps"
    nota 'Visto de DENTRO do container: o sleep é o PID 1'
    exec_cmd "$DOCKER exec $NOME ps -ef"
    nota 'Visto do HOST: o mesmo sleep tem um PID comum'
    exec_cmd "PID=\$($DOCKER inspect -f '{{.State.Pid}}' $NOME); echo \$PID"
    exec_cmd 'ps -o pid,ppid,user,stat,%cpu,%mem,cmd -p $PID'
    exec_cmd 'grep NSpid /proc/$PID/status'
    nota 'Kernel: o mesmo nos dois lados'
    exec_cmd "uname -r; $DOCKER exec $NOME uname -r"
    nota 'Namespaces: shell do host x processo do container'
    exec_cmd 'sudo readlink /proc/$$/ns/{pid,mnt,net} /proc/$PID/ns/{pid,mnt,net}'
    exec_cmd 'cat /proc/$PID/cgroup | tail -n 1'
}

controle() {
    exec_cmd "$DOCKER top $NOME"
    exec_cmd "$DOCKER stats --no-stream $NOME"
    exec_cmd "$DOCKER pause $NOME; $DOCKER ps --format '{{.Names}}: {{.Status}}'"
    exec_cmd "$DOCKER unpause $NOME; $DOCKER ps --format '{{.Names}}: {{.Status}}'"
    nota 'stop envia SIGTERM e, se o processo não sair em 3 s, SIGKILL'
    exec_cmd "$DOCKER stop -t 3 $NOME"
    exec_cmd "$DOCKER ps -a --filter name=$NOME --format '{{.Names}}: {{.Status}}'"
    exec_cmd 'pgrep -fx "sleep 600" || echo "o processo também sumiu do host"'
    exec_cmd "$DOCKER rm $NOME"
}

etapa ex09-1 'O mesmo processo, dentro e fora do container' execucao
etapa ex09-2 'Monitorar e controlar o container' controle
