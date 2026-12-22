# LLM'i container olarak buluta dağıtma

Açık kaynak bir dil modeli (Qwen2.5 1.5B), Ollama ve küçük bir web arayüzü tek bir container imajında paketlenir ve Azure Container Apps üzerinde çalışır.

```
Tarayıcı -> Azure Container Apps -> [ container: web arayüzü (8080) -> Ollama -> Qwen2.5 ]
```

| Dosya | Görevi |
|---|---|
| `Dockerfile` | İmajın tarifi: Ollama, model ve arayüz |
| `app.py` | Web sunucusu, soruyu modele iletir |
| `index.html` | Sohbet sayfası |
| `start.sh` | Container açılınca iki programı başlatır |
| `.github/workflows/build.yml` | İmajı oluşturur, test eder, ghcr.io'ya yükler |
| `deploy.sh` | İmajı Azure'a dağıtır |

Kendi bilgisayarında: `docker build -t llm . && docker run -p 8080:8080 llm`

Azure Cloud Shell'de: `bash deploy.sh GITHUB_KULLANICI_ADI`

Silmek için: `az group delete -n llm-odev`
