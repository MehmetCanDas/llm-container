#!/bin/sh
# Container açılınca çalışır: önce Ollama'yı (model sunucusu), sonra web arayüzünü başlatır.
ollama serve &
exec python3 /app/app.py
