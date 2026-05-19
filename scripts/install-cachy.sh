#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PAM_FILES=("sddm" "login" "kde")
KWALLET_PAM_FILES=("sddm" "kde")
DISABLE_KWALLET_USER=""
ENABLE_KWALLET_USER=""
PAM_LINE='auth sufficient pam_exec.so quiet /usr/local/bin/futronic-auth verify --pam-user'
PAM_MODE="passwordless"
MARKER_BEGIN='# futronic-fs81 begin'
MARKER_END='# futronic-fs81 end'
KWALLET_MARKER_BEGIN='# futronic-kwallet begin'
KWALLET_MARKER_END='# futronic-kwallet end'

usage() {
  cat <<'EOF'
Uso:
  sudo ./scripts/install-cachy.sh [--fingerprint-and-password] [--pam sddm] [--pam login] [--no-pam] [--no-kwallet]
  sudo ./scripts/install-cachy.sh --disable-kwallet-prompt TU_USUARIO
  sudo ./scripts/install-cachy.sh --enable-kwallet-prompt TU_USUARIO

Por defecto instala el binario y agrega la huella como metodo suficiente en:
  /etc/pam.d/sddm
  /etc/pam.d/login
  /etc/pam.d/kde

Tambien agrega pam_kwallet5 en sddm/kde para abrir KDE Wallet cuando el
inicio de sesion use la contrasena normal.

--disable-kwallet-prompt desactiva KDE Wallet para ese usuario y quita el
bloque pam_kwallet5 agregado por este instalador. Es la opcion practica para
que no aparezca el cartel al iniciar sesion solamente con huella.

--enable-kwallet-prompt vuelve a activar KDE Wallet para ese usuario.

--fingerprint-and-password exige huella y despues contrasena. KWallet puede
abrirse automaticamente porque PAM recibe la contrasena real.
EOF
}

require_root() {
  if [[ "$(id -u)" != "0" ]]; then
    echo "Ejecute con sudo." >&2
    exit 1
  fi
}

parse_args() {
  local custom_pam=0
  while [[ $# -gt 0 ]]; do
    case "$1" in
      --pam)
        [[ $# -ge 2 ]] || { usage; exit 2; }
        if [[ "$custom_pam" == 0 ]]; then
          PAM_FILES=()
          KWALLET_PAM_FILES=()
          custom_pam=1
        fi
        PAM_FILES+=("$2")
        if [[ "$2" == "sddm" || "$2" == "kde" ]]; then
          KWALLET_PAM_FILES+=("$2")
        fi
        shift 2
        ;;
      --no-pam)
        PAM_FILES=()
        KWALLET_PAM_FILES=()
        shift
        ;;
      --no-kwallet)
        KWALLET_PAM_FILES=()
        shift
        ;;
      --disable-kwallet-prompt)
        [[ $# -ge 2 ]] || { usage; exit 2; }
        DISABLE_KWALLET_USER="$2"
        KWALLET_PAM_FILES=()
        shift 2
        ;;
      --enable-kwallet-prompt)
        [[ $# -ge 2 ]] || { usage; exit 2; }
        ENABLE_KWALLET_USER="$2"
        shift 2
        ;;
      --fingerprint-and-password)
        PAM_LINE='auth required pam_exec.so quiet /usr/local/bin/futronic-auth verify --pam-user'
        PAM_MODE="fingerprint-and-password"
        shift
        ;;
      -h|--help)
        usage
        exit 0
        ;;
      *)
        usage
        exit 2
        ;;
    esac
  done
}

target_home_for_user() {
  local user="$1"
  local entry
  entry="$(getent passwd "$user" || true)"
  [[ -n "$entry" ]] || return 0
  echo "$entry" | cut -d: -f6
}

install_binary() {
  make -C "$ROOT" install
}

patch_pam_file() {
  local name="$1"
  local path="/etc/pam.d/$name"
  local vendor_path="/usr/lib/pam.d/$name"

  if [[ ! -f "$path" ]]; then
    if [[ -f "$vendor_path" ]]; then
      install -m 0644 "$vendor_path" "$path"
      echo "Creado $path desde $vendor_path"
    else
      echo "Saltando $path: no existe." >&2
      return
    fi
  fi

  if grep -qF "$MARKER_BEGIN" "$path"; then
    if grep -qF "$PAM_LINE" "$path"; then
      echo "$path ya contiene la configuracion Futronic."
      return
    fi
    remove_marked_block "$path" "$MARKER_BEGIN" "$MARKER_END"
  fi

  cp -a "$path" "$path.futronic-backup.$(date +%Y%m%d%H%M%S)"
  local tmp
  tmp="$(mktemp)"
  {
    echo "$MARKER_BEGIN"
    echo "$PAM_LINE"
    echo "$MARKER_END"
    cat "$path"
  } > "$tmp"
  install -m 0644 "$tmp" "$path"
  rm -f "$tmp"
  echo "Actualizado $path"
}

patch_kwallet_pam_file() {
  local name="$1"
  local path="/etc/pam.d/$name"
  local vendor_path="/usr/lib/pam.d/$name"

  if [[ ! -f "$path" ]]; then
    if [[ -f "$vendor_path" ]]; then
      install -m 0644 "$vendor_path" "$path"
      echo "Creado $path desde $vendor_path"
    else
      echo "Saltando $path: no existe." >&2
      return
    fi
  fi

  if grep -qF "$KWALLET_MARKER_BEGIN" "$path"; then
    echo "$path ya contiene la configuracion KWallet."
    return
  fi

  cp -a "$path" "$path.kwallet-backup.$(date +%Y%m%d%H%M%S)"
  local tmp
  tmp="$(mktemp)"
  {
    cat "$path"
    echo
    echo "$KWALLET_MARKER_BEGIN"
    echo "-auth optional pam_kwallet5.so"
    echo "-session optional pam_kwallet5.so auto_start"
    echo "$KWALLET_MARKER_END"
  } > "$tmp"
  install -m 0644 "$tmp" "$path"
  rm -f "$tmp"
  echo "Actualizado KWallet en $path"
}

remove_marked_block() {
  local path="$1"
  local begin="$2"
  local end="$3"

  if [[ ! -f "$path" ]] || ! grep -qF "$begin" "$path"; then
    return
  fi

  cp -a "$path" "$path.futronic-remove-backup.$(date +%Y%m%d%H%M%S)"
  local tmp
  tmp="$(mktemp)"
  awk -v begin="$begin" -v end="$end" '
    $0 == begin { skip = 1; next }
    $0 == end { skip = 0; next }
    !skip { print }
  ' "$path" > "$tmp"
  install -m 0644 "$tmp" "$path"
  rm -f "$tmp"
  echo "Quitado bloque marcado en $path"
}

set_kwallet_enabled() {
  local user="$1"
  local enabled="$2"
  local home
  home="$(target_home_for_user "$user")"

  if [[ -z "$home" || ! -d "$home" ]]; then
    echo "No se encontro el home de $user." >&2
    exit 2
  fi

  local config_dir="$home/.config"
  local config_file="$config_dir/kwalletrc"
  local group
  group="$(id -gn "$user")"
  install -d -m 0700 -o "$user" -g "$group" "$config_dir"

  if [[ -f "$config_file" ]]; then
    cp -a "$config_file" "$config_file.futronic-backup.$(date +%Y%m%d%H%M%S)"
  fi

  local tmp
  tmp="$(mktemp)"
  if [[ -f "$config_file" ]]; then
    awk '
      /^\[Wallet\]$/ { in_wallet = 1; printed_wallet = 1; print; print enabled_line; next }
      /^\[/ && $0 != "[Wallet]" { in_wallet = 0 }
      in_wallet && /^Enabled=/ { next }
      { print }
      END {
        if (!printed_wallet) {
          print "[Wallet]"
          print enabled_line
        }
      }
    ' enabled_line="Enabled=$enabled" "$config_file" > "$tmp"
  else
    {
      echo "[Wallet]"
      echo "Enabled=$enabled"
    } > "$tmp"
  fi

  install -m 0600 -o "$user" -g "$group" "$tmp" "$config_file"
  rm -f "$tmp"
  echo "KDE Wallet Enabled=$enabled en $config_file"
}

disable_kwallet_prompt() {
  local user="$1"
  set_kwallet_enabled "$user" "false"

  remove_marked_block "/etc/pam.d/sddm" "$KWALLET_MARKER_BEGIN" "$KWALLET_MARKER_END"
  remove_marked_block "/etc/pam.d/kde" "$KWALLET_MARKER_BEGIN" "$KWALLET_MARKER_END"
}

enable_kwallet_prompt() {
  local user="$1"
  set_kwallet_enabled "$user" "true"
}

main() {
  parse_args "$@"
  require_root
  install_binary

  for pam_file in "${PAM_FILES[@]}"; do
    patch_pam_file "$pam_file"
  done

  for pam_file in "${KWALLET_PAM_FILES[@]}"; do
    patch_kwallet_pam_file "$pam_file"
  done

  if [[ -n "$DISABLE_KWALLET_USER" ]]; then
    disable_kwallet_prompt "$DISABLE_KWALLET_USER"
  fi

  if [[ -n "$ENABLE_KWALLET_USER" ]]; then
    enable_kwallet_prompt "$ENABLE_KWALLET_USER"
  fi

  echo
  echo "Modo PAM instalado: $PAM_MODE"

  cat <<'EOF'

Listo.

Siguiente prueba recomendada:
  sudo futronic-auth enroll TU_USUARIO
  sudo futronic-auth verify TU_USUARIO

Para desbloqueo automatico de KDE:
  systemctl --user daemon-reload
  systemctl --user enable --now futronic-lockwatch.service

Para KWallet:
  sudo pacman -S --needed kwallet-pam

KWallet se abre automaticamente si la contrasena del wallet coincide con la
contrasena de usuario y el inicio de sesion pasa por contrasena. Si entra solo
con huella, PAM no tiene esa contrasena y KWallet todavia puede pedirla.

Si quiere eliminar ese cartel con login por huella:
  sudo ./scripts/install-cachy.sh --disable-kwallet-prompt TU_USUARIO

Abra otra TTY o mantenga una sesion root activa antes de probar el login grafico.
EOF
}

main "$@"
