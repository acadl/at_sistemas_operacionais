# Imagem oficial do Python sobre Debian (Linux), variante enxuta
FROM python:3.12-slim

# Mostra os prints na hora em `docker logs`, sem esperar o buffer encher
ENV PYTHONUNBUFFERED=1

WORKDIR /app

# O mesmo arquivo do Exercício 11, sem nenhuma alteração
COPY src/monte_carlo.py .

# Ponto de montagem do volume de logs (-v "$PWD/logs:/app/logs")
RUN mkdir logs

# ENTRYPOINT fixa o programa; CMD traz os parâmetros padrão, que são trocados
# pelos argumentos escritos depois do nome da imagem no `docker run`
ENTRYPOINT ["python3", "monte_carlo.py"]
CMD ["--modo", "paralelo", "--samples", "20000000", "--n-tasks", "32"]
