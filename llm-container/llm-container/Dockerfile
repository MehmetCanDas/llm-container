# 1. AŞAMA: Ollama ile modeli indir
FROM ollama/ollama:latest AS model
ENV OLLAMA_MODELS=/models OLLAMA_HOST=127.0.0.1:11434
RUN ollama serve & \
    until ollama list >/dev/null 2>&1; do sleep 1; done; \
    ollama pull qwen2.5:1.5b
# Ekran kartı kütüphanelerini sil (işlemci ile çalışacağız, paket küçülsün)
RUN rm -rf /usr/lib/ollama/cuda* /usr/lib/ollama/mlx* /usr/lib/ollama/rocm* /usr/lib/ollama/vulkan*

# 2. AŞAMA: Sadece gerekenleri içeren son paket
FROM ubuntu:24.04
RUN apt-get update \
 && apt-get install -y --no-install-recommends python3 ca-certificates libgomp1 libopenblas0 libvulkan1 \
 && rm -rf /var/lib/apt/lists/*
COPY --from=model /usr/bin/ollama /usr/bin/ollama
COPY --from=model /usr/lib/ollama /usr/lib/ollama
COPY --from=model /models /models
COPY app.py index.html start.sh /app/
ENV OLLAMA_MODELS=/models OLLAMA_HOST=127.0.0.1:11434 MODEL=qwen2.5:1.5b PORT=8080
EXPOSE 8080
CMD ["sh", "/app/start.sh"]
