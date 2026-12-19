# Roteiro de execução no Ubuntu

Pré-requisito: `bash scripts/00-preparar-ubuntu.sh` já rodou e você entrou de novo na sessão.

## Como funciona

Rode um script por exercício, sempre a partir da raiz do projeto:

```bash
bash scripts/ex01.sh
```

Cada etapa limpa a tela, mostra cada comando seguido da saída e **para**, dizendo o nome do screenshot. Tire a foto, salve em `evidencias/screenshots/` com esse nome e aperte Enter.

- A saída em texto já fica gravada em `evidencias/logs/`.
- Se não couber na tela, diminua a fonte (`Ctrl` e `-`) ou tire mais fotos: `ex01-1.png`, `ex01-1b.png`, `ex01-1c.png`. O PDF inclui todas.
- Para repetir só uma etapa: `SO_ETAPA=ex04-2 bash scripts/ex04.sh`
- Para rodar sem pausas: `SEM_PAUSA=1 bash scripts/ex01.sh`

Vale digitar à mão os comandos principais ao menos uma vez. Os scripts garantem que nada fique de fora, mas é você quem precisa saber explicar cada um.

## O que observar em cada etapa

| Etapa | Observe |
|---|---|
| ex01-1 | carga média comparada ao `nproc`; coluna `available`; `Use%` da raiz |
| ex01-2 | quem mais usa CPU e memória; PID 1 e PID 2 |
| ex02-1 | caminho absoluto, relativo, `~` e `cd -` |
| ex02-2 | tipos do `file`; data de modificação não muda com a leitura |
| ex02-3 | o `3r` no `lsof`: arquivo aberto só para leitura |
| ex03-1 | programas no topo da contagem de erros |
| ex03-2 | mesmo PGID; mesmo número de pipe; contagem parada após STOP |
| **ex03-3** | **feito à mão, veja abaixo** |
| ex04-1 | quantidade de syscalls do `ls`; classe `FF`; valores de nice |
| ex04-2 | CPU perto de 90/10 e, depois do `renice`, 50/50 |
| ex05-1 | tamanho, rotacional e escalonador do disco; nomes dos dispositivos de entrada |
| ex05-2 | arquivo do sysfs aberto; `lsblk` lendo `/sys/block` |
| ex06-1 | partições, tipos e pontos de montagem |
| ex06-2 | `dd` escrevendo; mesmo disco ocupado no `iostat` |
| ex07-1 | PID 1 é o systemd; serviços em execução; falhas |
| ex07-2 | `Active`, `Main PID`, `Restart` |
| ex07-3 | PPID 1; `MainPID` do cron muda após o restart |
| ex08-1 | linhas `Inst` e `Conf`; o pacote não foi instalado |
| ex08-2 | processos `methods` com o usuário `_apt` |
| ex09-1 | PID 1 dentro, outro PID fora; mesmo kernel; namespaces diferentes |
| ex09-2 | `(Paused)`; saída 137 após o stop |
| ex10-1 | estados `R`, `T`, `R`; CPU 100%, 0%, 100%; saída 143 |
| ex10-2 | processo sobrevive ao TERM; saída 137 após o KILL |
| ex11-1 | workers com o mesmo PPID, perto de 100%, em núcleos diferentes |
| ex11-2 | tempos, π, erro absoluto, speedup |
| ex11-3 | tempo dispara com blocos minúsculos; ganho para no número de núcleos |
| ex12-1 | build e parâmetros passados no `docker run` |
| ex12-2 | `NSpid` com dois números; CPU dos workers; log já no host |
| ex12-3 | log continua após o `docker rm`; `pid=1` |
| ex12-4 | tempos parecidos; com `--cpus 1`, mais lento |

## ex03-3: controle interativo, à mão

Atalhos de teclado precisam de um terminal de verdade. Digite, uma linha por vez:

```bash
clear
tail -F /var/log/dpkg.log | grep status      # o terminal fica preso
# aperte Ctrl+Z                               -> Stopped
jobs -l                                      # lista o job 1 e os PIDs
bg %1                                        # continua em segundo plano
jobs -l                                      # Running
fg %1                                        # volta para o terminal
# aperte Ctrl+C                               -> encerra
jobs -l                                      # nada
```

Screenshot: `evidencias/screenshots/ex03-3.png`.

## Se o Exercício 11 ou 12 ficar lento ou rápido demais

A carga acompanha o número de núcleos. Para mudar:

```bash
SAMPLES=20000000 WORKERS=2 bash scripts/ex11.sh
```

A etapa ex11-1 precisa durar mais de 10 segundos. Se ela terminar antes, aumente `SAMPLES`. Feche outros programas pesados, pois eles distorcem o speedup.

Um worker não deve ser morto com `kill -9`: o Pool cria outro no lugar, mas o bloco perdido nunca chega e o programa espera para sempre. Para interromper, use `Ctrl+C` ou `kill` no processo principal.

## Finalizar o relatório

1. Gere uma primeira versão: `python3 scripts/gerar_relatorio.py`. Ele lista o que falta, e as pendências saem em vermelho no PDF.
2. Nos arquivos de `relatorio/`, troque cada linha `{{preencher:...}}` por uma ou duas frases com os **seus** números. Revise também os textos, para que digam o que a sua máquina mostrou.
3. Gere de novo até não sobrar pendência e confira o `relatorio_AT.pdf` inteiro.
