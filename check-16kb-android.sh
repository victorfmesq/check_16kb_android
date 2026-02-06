#!/usr/bin/env bash
set -euo pipefail

PAGE=16384
ABI="arm64-v8a"

need() { command -v "$1" >/dev/null || { echo "❌ faltando: $1"; exit 1; }; }
need unzip
need awk
need find
need sort
need head
need tail
need mktemp
need java
need bundletool

if [[ -z "${ANDROID_HOME:-}" ]]; then
  echo "❌ ANDROID_HOME não definido"
  exit 1
fi

NDK28_DIR="$(find "$ANDROID_HOME/ndk" -maxdepth 1 -type d -name '28.*' 2>/dev/null | sort -V | tail -n 1 || true)"
if [[ -z "${NDK28_DIR}" ]]; then
  echo "❌ NDK 28.x não encontrado em $ANDROID_HOME/ndk"
  exit 1
fi

READELF="$(find "$NDK28_DIR" -path '*toolchains/llvm/prebuilt/*/bin/llvm-readelf' 2>/dev/null | head -n 1 || true)"
if [[ -z "${READELF}" ]]; then
  echo "❌ llvm-readelf não encontrado no NDK 28"
  exit 1
fi

AAB="${1:-}"
if [[ -z "$AAB" || ! -f "$AAB" ]]; then
  echo "Uso: $0 caminho/do/app.aab"
  exit 1
fi

WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

APKS="$WORK/app.apks"
APKS_DIR="$WORK/apks"
SPEC="$WORK/device-spec.json"
LIBWORK="$WORK/libs"
FAILS="$WORK/fails.txt"
: > "$FAILS"

cat > "$SPEC" <<EOF
{
  "supportedAbis": ["$ABI"],
  "supportedLocales": ["en"],
  "screenDensity": 480,
  "sdkVersion": 34
}
EOF

echo "==> AAB: $AAB"
echo "==> Gerando .apks (ABI=$ABI) via bundletool..."
bundletool build-apks \
  --bundle "$AAB" \
  --output "$APKS" \
  --device-spec "$SPEC" \
  --overwrite >/dev/null

mkdir -p "$APKS_DIR"
unzip -oq "$APKS" -d "$APKS_DIR"

# Alguns .apks vêm com APKs em /splits; outros podem variar — então buscamos todos.
APK_LIST="$(find "$APKS_DIR" -type f -name "*.apk" | sort)"
if [[ -z "$APK_LIST" ]]; then
  echo "❌ Nenhum .apk encontrado dentro do .apks gerado."
  exit 1
fi

mkdir -p "$LIBWORK"

TOTAL_SO=0
TOTAL_APK=0

# Para cada APK: extrai lib/arm64-v8a/*.so (se existir) e valida
while IFS= read -r apk; do
  ((TOTAL_APK+=1))
  APK_OUT="$LIBWORK/apk-$TOTAL_APK"
  mkdir -p "$APK_OUT"

  # Extrai apenas as .so do ABI alvo; se não tiver, segue.
  unzip -oq "$apk" "lib/$ABI/*.so" -d "$APK_OUT" >/dev/null 2>&1 || true

  LIBDIR="$APK_OUT/lib/$ABI"
  if [[ ! -d "$LIBDIR" ]] || ! find "$LIBDIR" -type f -name "*.so" | grep -q .; then
    continue
  fi

  while IFS= read -r so; do
    ((TOTAL_SO+=1))

    # Validação: p_offset%16KB == p_vaddr%16KB para cada PT_LOAD
    bad=0
    while IFS= read -r off_vaddr; do
      off_hex="$(awk '{print $1}' <<<"$off_vaddr")"
      vaddr_hex="$(awk '{print $2}' <<<"$off_vaddr")"

      off_dec=$((off_hex))
      vaddr_dec=$((vaddr_hex))

      if (( (off_dec % PAGE) != (vaddr_dec % PAGE) )); then
        bad=1
        break
      fi
    done < <("$READELF" -lW "$so" 2>/dev/null | awk '$1=="LOAD"{print $2" "$3}')

    if [[ "$bad" -eq 1 ]]; then
      echo "$(basename "$so")" >> "$FAILS"
      echo "❌ $(basename "$so") (APK=$(basename "$apk"))"
    else
      echo "✅ $(basename "$so")"
    fi

  done < <(find "$LIBDIR" -type f -name "*.so" | sort)

done <<< "$APK_LIST"

if [[ "$TOTAL_SO" -eq 0 ]]; then
  echo "❌ Nenhuma .so $ABI encontrada nos APKs gerados a partir do AAB."
  echo "   (Confirme se o AAB realmente contém arm64-v8a ou ajuste o device-spec.)"
  exit 1
fi

echo
echo "==> Resumo:"
echo "   APKs analisados:       $TOTAL_APK"
echo "   .so analisadas ($ABI): $TOTAL_SO"

if [[ ! -s "$FAILS" ]]; then
  echo "✅ 16KB SAFE ($ABI): nenhuma .so com PT_LOAD incompatível."
  exit 0
fi

echo "❌ NÃO 16KB SAFE ($ABI). Bibliotecas com problema:"
sort "$FAILS" | uniq -c | sort -nr | head -n 30 | awk '{print " - " $2}'
echo
echo "Ação objetiva:"
echo "1) As libs acima precisam ser recompiladas/alinhadas para 16KB (toolchain/linker)."
echo "2) Se alguma delas vier de AAR/prebuilt, atualize para uma versão 16KB-safe."
exit 2
