#!/usr/bin/env bash
# Compila y firma con la contraseña guardada en KeePassXC, sin password.txt en el disco.
# Uso: make firmar [MODO=apk|aab|all]   (o scripts/firmar-keepassxc.sh aab)
#
# Configuración (en firma.local.mk, que no se sube; ver firma.local.mk.example):
#   KEEPASSXC_DB       ruta del .kdbx (obligatoria)
#   KEEPASSXC_ENTRY    título de la entrada (por defecto «GamePad Mapper - firma Android»)
#   KEEPASSXC_KEYFILE  archivo llave, si la base lo usa
#   KEYSTORE_DIR       carpeta con gamepad-mapper.jks
#
# La contraseña maestra se pide una vez y solo pasa por la entrada estándar de keepassxc-cli;
# la de la clave va a build.sh por entorno (nunca como argumento ni a un archivo).
set -euo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
mode="${1:-aab}"
db="${KEEPASSXC_DB:-}"
entry="${KEEPASSXC_ENTRY:-GamePad Mapper - firma Android}"

[ -n "$db" ] || { echo "Falta KEEPASSXC_DB (ruta del .kdbx): copia firma.local.mk.example a firma.local.mk" >&2; exit 1; }
[ -f "$db" ] || { echo "No existe la base de KeePassXC: $db" >&2; exit 1; }
command -v keepassxc-cli >/dev/null || { echo "Falta keepassxc-cli (viene con KeePassXC)" >&2; exit 1; }

opts=(-q)
[ -z "${KEEPASSXC_KEYFILE:-}" ] || opts+=(-k "$KEEPASSXC_KEYFILE")

IFS= read -rsp "Contraseña maestra de KeePassXC: " master </dev/tty; echo >&2
kp() { printf '%s\n' "$master" | keepassxc-cli "$1" "${opts[@]}" "${@:2}"; }

# Ruta completa de la entrada (grupo/título), buscando por título exacto
path="$(kp search "$db" "$entry" | grep -Fx -m1 -- "$entry" ||
        kp search "$db" "$entry" | grep -F -m1 -- "/$entry" || true)"
[ -n "$path" ] || { unset master; echo "No se encontró la entrada «$entry» (o la contraseña no es correcta)" >&2; exit 1; }

KEYSTORE_PASSWORD="$(kp show "$db" "$path" -s -a Password)"
unset master
[ -n "$KEYSTORE_PASSWORD" ] || { echo "La entrada «$entry» no tiene contraseña" >&2; exit 1; }
export KEYSTORE_PASSWORD
exec "$root/app/build.sh" "$mode"
