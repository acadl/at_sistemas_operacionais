# AT: Sistemas Operacionais com Linux e Python

Assessment da turma 26E4_2, Instituto Infnet. Autor: Ailton Costa.

| Caminho | Conteúdo |
|---|---|
| `ROTEIRO.md` | **comece por aqui no Ubuntu**: o que rodar, observar e fotografar |
| `src/monte_carlo.py` | programa dos exercícios 11 e 12 |
| `Dockerfile` | container do exercício 12 |
| `scripts/ex01.sh` a `ex12.sh` | comandos de cada exercício, com saída gravada |
| `scripts/gerar_relatorio.py` | junta textos, screenshots e saídas em um PDF |
| `relatorio/` | textos técnicos, um arquivo por exercício |
| `evidencias/` | saídas (`logs/`) e screenshots |

## 1. No Windows: enviar ao GitHub

Crie no GitHub um repositório **privado** e vazio. As evidências vão mostrar usuário, nome da máquina e serviços instalados. Depois, no Git Bash ou PowerShell, dentro desta pasta:

```bash
git init -b main
git add .
git commit -m "Estrutura inicial do AT"
git remote add origin https://github.com/acadl-dev/at-sistemas-operacionais.git
git push -u origin main
```

O `.gitattributes` mantém os scripts com o fim de linha do Linux. Sem ele, o bash do Ubuntu poderia falhar com `$'\r': command not found`.

## 2. No Ubuntu: baixar e preparar

```bash
sudo apt-get update && sudo apt-get install -y git
git clone https://github.com/acadl-dev/at-sistemas-operacionais.git
cd at-sistemas-operacionais
bash scripts/00-preparar-ubuntu.sh
```

Saia da sessão e entre de novo, para o grupo `docker` valer. Depois siga o `ROTEIRO.md`.

**Qual Ubuntu usar.** Uma instalação real ou uma máquina virtual, com pelo menos 2 núcleos (4 mostram melhor o speedup). Evite:

- fazer tudo dentro de um container: sem systemd, o Exercício 7 não funciona;
- Docker Desktop: os containers rodam em outra máquina virtual, e os processos não aparecem no host, como pede o Exercício 12. Use o Docker Engine, que o script de preparação instala.

## Uso rápido do programa

```bash
python3 src/monte_carlo.py                                     # serial e paralelo, com speedup
python3 src/monte_carlo.py --modo paralelo --samples 50000000 --workers 4 --n-tasks 32
python3 src/monte_carlo.py --n-tasks 40 --chunk-size 500000    # total = 40 x 500000
python3 src/monte_carlo.py --help
```

```bash
docker build -t at-monte-carlo .
docker run --rm --user $(id -u):$(id -g) -v "$PWD/logs:/app/logs" at-monte-carlo \
    --modo paralelo --samples 50000000 --workers 4 --n-tasks 32
```
