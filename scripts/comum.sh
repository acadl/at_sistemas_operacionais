# Funções usadas por todos os scripts exNN.sh (carregado com `source`).
#
# Cada etapa tem um ID (ex.: ex03-2) que liga as três evidências:
#   evidencias/logs/ex03-2.txt         saída em texto, gravada pelo script
#   evidencias/screenshots/ex03-2.png  screenshot, tirado por você
#   relatorio/03.md                    análise, que referencia os dois

RAIZ="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
LAB="$RAIZ/laboratorio"   # área de testes descartável (fora do git)
cd "$RAIZ" || exit 1
mkdir -p "$LAB" evidencias/logs evidencias/screenshots logs

export LC_ALL=C.UTF-8 COLUMNS=130 PAGER=cat SYSTEMD_PAGER=cat SYSTEMD_COLORS=0

# exec_cmd 'comando': mostra o comando como no terminal e executa.
# Roda no shell atual, então variáveis como $PID funcionam.
exec_cmd() {
    printf '\n$ %s\n' "$1"
    eval "$1"
}

# nota 'texto': comentário dentro da saída.
nota() { printf '\n# %s\n' "$1"; }

# Mata, ao fim da etapa, o que ela tiver deixado em segundo plano.
PROCESSOS=()
limpar_etapa() {
    local p
    for p in "${PROCESSOS[@]}"; do
        kill -CONT -- "$p" 2>/dev/null
        kill -TERM -- "$p" 2>/dev/null
    done
    return 0
}

# etapa ID 'título' função: roda a função, grava o log e pausa para o screenshot.
etapa() {
    local id=$1 titulo=$2 funcao=$3
    if [[ -n ${SO_ETAPA:-} && $SO_ETAPA != "$id" ]]; then return; fi
    [[ -t 1 && -z ${SEM_PAUSA:-} ]] && clear
    (
        trap limpar_etapa EXIT
        printf '=== %s | %s ===\n' "$id" "$titulo"
        "$funcao"
    ) 2>&1 | tee "evidencias/logs/$id.txt"
    if [[ -t 1 && -z ${SEM_PAUSA:-} ]]; then
        printf '\n>>> Tire o screenshot e salve em evidencias/screenshots/%s.png\n' "$id"
        read -r -p '>>> Enter para continuar... ' </dev/tty
    fi
}

# exigir cmd...: para o script se faltar alguma ferramenta.
exigir() {
    local c
    for c in "$@"; do
        if ! command -v "$c" >/dev/null; then
            echo "Falta o comando '$c'. Rode antes: bash scripts/00-preparar-ubuntu.sh" >&2
            exit 1
        fi
    done
}

# Pede a senha do sudo no começo, para ela não aparecer no meio da etapa.
pedir_sudo() { sudo -v || exit 1; }

# Define DOCKER, com sudo se o usuário ainda não estiver no grupo docker.
detectar_docker() {
    exigir docker
    if docker info >/dev/null 2>&1; then
        DOCKER="docker"
    elif sudo docker info >/dev/null 2>&1; then
        DOCKER="sudo docker"
    else
        echo "O Docker não está respondendo. Tente: sudo systemctl start docker" >&2
        exit 1
    fi
}
