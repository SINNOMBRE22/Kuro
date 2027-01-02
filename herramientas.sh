#!/usr/bin/env bash
# Instala y mantiene al día yt-dlp y Deno (los necesita Kuro para descargar).
# YouTube pide Deno desde noviembre de 2025: sin él las descargas fallan.
# Lo usan el instalador, /actualizar y la propia Kuro una vez al día.
set -u
cd "$(dirname "${BASH_SOURCE[0]}")"
[ -d ../src ] && cd ..          # en el código fuente este archivo vive en scripts/
exec 9>.herramientas.lock; flock -n 9 || { echo "Ya se están actualizando."; exit 0; }

BIN=/usr/local/bin
[ -w "$BIN" ] || { BIN="$PWD/tools"; mkdir -p "$BIN"; }
export PATH="$BIN:/usr/local/bin:$PATH"
TMP="$(mktemp -d)"; trap 'rm -rf "$TMP"' EXIT
baja() { curl -fsSL --retry 2 --connect-timeout 20 -m 900 "$1" -o "$2"; }
case "$(uname -m)" in
  x86_64)        Y=yt-dlp_linux;         D=x86_64 ;;
  aarch64|arm64) Y=yt-dlp_linux_aarch64; D=aarch64 ;;
  *)             Y=yt-dlp;               D="" ;;
esac
MAL=0

# yt-dlp: se actualiza solo; si no puede (instalado con apt o pip), se baja el oficial.
if ! { [ -x "$BIN/yt-dlp" ] && "$BIN/yt-dlp" -U >/dev/null 2>&1; }; then
  if baja "https://github.com/yt-dlp/yt-dlp/releases/latest/download/$Y" "$TMP/yt-dlp" && chmod 755 "$TMP/yt-dlp" &&
     "$TMP/yt-dlp" --version >/dev/null 2>&1; then mv -f "$TMP/yt-dlp" "$BIN/yt-dlp"
  else MAL=1; fi
fi
echo "yt-dlp $(yt-dlp --version 2>/dev/null || echo 'no se pudo instalar')"

# Deno 2.3 o más nuevo.
sirve() { local v; v="$("$1" --version 2>/dev/null | awk 'NR==1{print $2}')"; [ -n "$v" ] && [ "$(printf '2.3.0\n%s\n' "$v" | sort -V | head -1)" = 2.3.0 ]; }
if ! sirve deno && [ -n "$D" ]; then
  if [ "$(df -Pk "$BIN" | awk 'NR==2{print $4}')" -lt 250000 ]; then
    echo "deno: faltan 250 MB libres en el disco"; exit 1
  fi
  if baja "https://github.com/denoland/deno/releases/latest/download/deno-$D-unknown-linux-gnu.zip" "$TMP/deno.zip"; then
    (cd "$TMP" && { unzip -qo deno.zip 2>/dev/null || python3 -I -m zipfile -e deno.zip . 2>/dev/null ||
      { [ "$(id -u)" = 0 ] && { apt-get update -qq; apt-get install -y -qq unzip; } >/dev/null 2>&1 && unzip -qo deno.zip; }; })
    [ -f "$TMP/deno" ] && chmod 755 "$TMP/deno" && sirve "$TMP/deno" && mv -f "$TMP/deno" "$BIN/deno"
  fi
fi
if sirve deno; then echo "deno $(deno --version | awk 'NR==1{print $2}')"; else echo "deno no se pudo instalar"; MAL=1; fi
exit $MAL
