#!/usr/bin/env bash
# Instala no Ubuntu tudo o que os exercícios usam. Rode uma vez.
set -euo pipefail

sudo apt-get update
sudo apt-get install -y \
    python3 git file tree lsof psmisc procps strace sysstat util-linux fdisk \
    pandoc weasyprint fonts-dejavu

# Mantém um Docker já instalado (docker-ce); senão, usa o pacote do Ubuntu.
if ! command -v docker >/dev/null; then
    sudo apt-get install -y docker.io
fi
sudo systemctl enable --now docker

if ! id -nG "$USER" | grep -qw docker; then
    sudo usermod -aG docker "$USER"
    echo
    echo "Você entrou no grupo docker. Saia da sessão e entre de novo para valer."
    echo "Atenção: quem está nesse grupo tem, na prática, poder de root na máquina."
fi

echo
python3 --version
docker --version
echo "Ambiente pronto."
