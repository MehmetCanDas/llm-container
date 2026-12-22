#!/bin/bash
# Azure Cloud Shell'de calistir:  bash deploy.sh GITHUB_KULLANICI_ADIN
if [ -z "$1" ]; then echo "Kullanim: bash deploy.sh GITHUB_KULLANICI_ADIN"; exit 1; fi
OWNER="${1,,}"
IMAGE="ghcr.io/$OWNER/llm-container:v1"
GROUP=llm-odev
APP=llm-container

echo "1/4 Imaj herkese acik mi, kontrol ediliyor: $IMAGE"
TOKEN=$(curl -s "https://ghcr.io/token?scope=repository:$OWNER/llm-container:pull" | sed -n 's/.*"token":"\([^"]*\)".*/\1/p')
CODE=$(curl -s -o /dev/null -w '%{http_code}' -H "Authorization: Bearer $TOKEN" \
  -H "Accept: application/vnd.oci.image.index.v1+json, application/vnd.oci.image.manifest.v1+json, application/vnd.docker.distribution.manifest.v2+json" \
  "https://ghcr.io/v2/$OWNER/llm-container/manifests/v1")
if [ "$CODE" != 200 ]; then
  echo "HATA: Imaja ulasilamadi (kod $CODE). GitHub'daki paketi Public yaptin mi, kullanici adin dogru mu?"; exit 1
fi

echo "2/4 Azure servisleri hazirlaniyor (birkac dakika surebilir)"
az config set extension.use_dynamic_install=yes_without_prompt extension.dynamic_install_allow_preview=true --only-show-errors
az provider register -n Microsoft.App --wait || exit 1
az provider register -n Microsoft.OperationalInsights --wait || exit 1

# Ogrenci hesaplari yalnizca birkac bolgeye izin verir; izinli bolgeleri hesaptan oku.
REGIONS=$(az policy assignment list --query "[?name=='sys.regionrestriction'].parameters.listOfAllowedLocations.value[]" -o tsv 2>/dev/null)
[ -z "$REGIONS" ] && REGIONS="westeurope northeurope swedencentral germanywestcentral francecentral polandcentral italynorth eastus"
echo "    Denenecek bolgeler: $(echo $REGIONS)"

echo "3/4 Calisma ortami olusturuluyor (5 dakika kadar surebilir)"
ENVNAME=$(az containerapp env list -g $GROUP --query "[?properties.provisioningState=='Succeeded'].name | [0]" -o tsv 2>/dev/null)
if [ -z "$ENVNAME" ]; then
  for R in $REGIONS; do
    echo "    Deneniyor: $R"
    if [ "$(az group exists -n $GROUP)" != true ]; then
      az group create -n $GROUP -l "$R" -o none || continue
    fi
    if az containerapp env create -n "llm-ortam-$R" -g $GROUP -l "$R" --logs-destination none -o none; then
      ENVNAME="llm-ortam-$R"; break
    fi
  done
fi
if [ -z "$ENVNAME" ]; then echo "HATA: Hicbir bolgede ortam olusturulamadi. Yukaridaki hatayi kopyala."; exit 1; fi

echo "4/4 Container buluta dagitiliyor"
az containerapp create -n $APP -g $GROUP --environment "$ENVNAME" --image "$IMAGE" \
  --cpu 2 --memory 4Gi --min-replicas 1 --max-replicas 1 \
  --target-port 8080 --ingress external -o none || exit 1
URL="https://$(az containerapp show -n $APP -g $GROUP --query properties.configuration.ingress.fqdn -o tsv)"

echo "Container'in acilmasi bekleniyor..."
for i in $(seq 60); do
  if curl -sf -m 10 "$URL/health" >/dev/null; then
    echo; echo "TAMAM! LLM'in adresi: $URL"; exit 0
  fi
  sleep 5
done
echo "Dagitildi ama henuz cevap vermiyor. 2-3 dakika sonra ac: $URL"
