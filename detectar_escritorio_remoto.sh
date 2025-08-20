#!/usr/bin/env bash
# Detecta posibles servicios de escritorio remoto en Linux
# Probado en Ubuntu 24.04.3
set -euo pipefail

# Intenta usar sudo sin pedir contraseña. Si no, ejecuta sin sudo.
SUDO=""
if command -v sudo >/dev/null 2>&1; then
    if sudo -n true 2>/dev/null; then
        SUDO="sudo"
    fi
fi

# Ejecuta comando con o sin sudo
run() {
    if [[ -n "$SUDO" ]]; then
        $SUDO bash -c "$*"
    else
        bash -c "$*"
    fi
}

# Cabecera
printf "\n%-24s | %-6s | %-10s | %s\n" "Herramienta" "Hallado" "Método" "Detalles"
printf "%0.s-" {1..90}
echo

# Utilidad para imprimir fila
row() {
    local tool="$1" found="$2" how="$3" details="$4"
    printf "%-24s | %-6s | %-10s | %s\n" "$tool" "$found" "$how" "$details"
}

# Helpers de detección
has_service() { run "systemctl list-unit-files --type=service | awk '{print \$1}' | grep -Fxq \"$1\""; }
is_service_active() { run "systemctl is-active \"$1\" >/dev/null 2>&1"; }
has_user_service() { systemctl --user list-units --type=service 2>/dev/null | awk '{print $1}' | grep -Fxq "$1"; }
is_user_service_active() { systemctl --user is-active "$1" >/dev/null 2>&1; }

has_proc() { pgrep -f -x "$1" >/dev/null 2>&1 || pgrep -f "$1" >/dev/null 2>&1; }
has_pkg() { dpkg -l 2>/dev/null | awk '{print tolower($2)}' | grep -Fxq "$(echo "$1" | tr '[:upper:]' '[:lower:]')"; }
has_snap() { snap list 2>/dev/null | awk '{print tolower($1)}' | grep -Fxq "$(echo "$1" | tr '[:upper:]' '[:lower:]')"; }
has_flatpak() { flatpak list 2>/dev/null | awk -F'\t' '{print tolower($1)}' | grep -Fq "$(echo "$1" | tr '[:upper:]' '[:lower:]')"; }
port_listening() { ss -ltnup 2>/dev/null | awk '{print $5}' | grep -E "(^|:)$1$" -q; }

# Detecciones

# AnyDesk
detect_anydesk() {
    local found="No" how="" details=""
    if has_service "anydesk.service"; then
        found="Sí"
        how="service"
        is_service_active "anydesk.service" && details="anydesk.service activo" || details="anydesk.service instalado"
    elif has_proc "anydesk"; then
        found="Sí"
        how="process"
        details="proceso anydesk"
    elif has_pkg "anydesk"; then
        found="Sí"
        how="paquete"
        details="deb anydesk"
    elif has_snap "anydesk"; then
        found="Sí"
        how="snap"
        details="snap anydesk"
    fi
    row "AnyDesk" "$found" "${how:-n/a}" "${details:-no detectado}"
}

# TeamViewer
detect_teamviewer() {
    local found="No" how="" details=""
    if has_service "teamviewerd.service"; then
        found="Sí"
        how="service"
        is_service_active "teamviewerd.service" && details="teamviewerd activo" || details="teamviewerd instalado"
    elif has_proc "teamviewerd"; then
        found="Sí"
        how="process"
        details="proceso teamviewerd"
    elif has_pkg "teamviewer"; then
        found="Sí"
        how="paquete"
        details="deb teamviewer"
    fi
    if port_listening 5938; then
        found="Sí"
        how="${how:-puerto}"
        details="${details:+$details; }tcp-udp 5938 en escucha"
    fi
    row "TeamViewer" "$found" "${how:-n/a}" "${details:-no detectado}"
}

# Chrome Remote Desktop
detect_crd() {
    local found="No" how="" details=""
    if has_service "chrome-remote-desktop.service"; then
        found="Sí"
        how="service"
        is_service_active "chrome-remote-desktop.service" && details="crd activo" || details="crd instalado"
    elif has_proc "chrome-remote-desktop"; then
        found="Sí"
        how="process"
        details="proceso chrome-remote-desktop"
    elif has_pkg "chrome-remote-desktop"; then
        found="Sí"
        how="paquete"
        details="deb chrome-remote-desktop"
    fi
    row "Chrome Remote Desktop" "$found" "${how:-n/a}" "${details:-no detectado}"
}

# RustDesk
detect_rustdesk() {
    local found="No" how="" details=""
    if has_service "rustdesk.service"; then
        found="Sí"
        how="service"
        is_service_active "rustdesk.service" && details="rustdesk activo" || details="rustdesk instalado"
    elif has_proc "rustdesk"; then
        found="Sí"
        how="process"
        details="proceso rustdesk"
    elif has_pkg "rustdesk"; then
        found="Sí"
        how="paquete"
        details="deb rustdesk"
    fi
    # Puertos por defecto
    for p in 21115 21116 21117 21118 21119; do
        if port_listening "$p"; then
            found="Sí"
            how="${how:-puerto}"
            details="${details:+$details; }tcp-udp $p en escucha"
        fi
    done
    row "RustDesk" "$found" "${how:-n/a}" "${details:-no detectado}"
}

# xRDP
detect_xrdp() {
    local found="No" how="" details=""
    if has_service "xrdp.service"; then
        found="Sí"
        how="service"
        is_service_active "xrdp.service" && details="xrdp activo" || details="xrdp instalado"
    elif has_proc "xrdp"; then
        found="Sí"
        how="process"
        details="proceso xrdp"
    elif has_pkg "xrdp"; then
        found="Sí"
        how="paquete"
        details="deb xrdp"
    fi
    if port_listening 3389; then
        found="Sí"
        how="${how:-puerto}"
        details="${details:+$details; }tcp 3389 en escucha"
        end_if=true
    fi
    row "RDP xrdp" "$found" "${how:-n/a}" "${details:-no detectado}"
}

# GNOME Remote Desktop RDP o VNC
detect_gnome_remote_desktop() {
    local found="No" how="" details=""
    if has_user_service "gnome-remote-desktop.service" || has_service "gnome-remote-desktop.service"; then
        found="Sí"
        how="service"
        if is_user_service_active "gnome-remote-desktop.service" 2>/dev/null || is_service_active "gnome-remote-desktop.service"; then
            details="gnome-remote-desktop activo"
        else
            details="gnome-remote-desktop instalado"
        fi
    elif has_proc "gnome-remote-desktop"; then
        found="Sí"
        how="process"
        details="proceso gnome-remote-desktop"
    fi
    # Puertos típicos
    if port_listening 3389; then
        found="Sí"
        how="${how:-puerto}"
        details="${details:+$details; }tcp 3389 en escucha"
    fi
    for p in 5900 5901 5902 5910; do
        if port_listening "$p"; then
            found="Sí"
            how="${how:-puerto}"
            details="${details:+$details; }tcp $p en escucha"
        fi
    done
    row "GNOME Remote Desktop" "$found" "${how:-n/a}" "${details:-no detectado}"
}

# VNC: TigerVNC, x11vnc, RealVNC
detect_vnc() {
    local found="No" how="" details=""
    # servicios comunes
    for svc in "x11vnc.service" "vncserver@:1.service" "vncserver-x11-serviced.service" "vncserver-virtuald.service"; do
        if has_service "$svc"; then
            found="Sí"
            how="service"
            if is_service_active "$svc"; then details="$svc activo"; else details="$svc instalado"; fi
        fi
    done
    # procesos
    for proc in "x11vnc" "Xtightvnc" "Xvnc" "Xvnc4" "vncserver-x11" "vncagent"; do
        if has_proc "$proc"; then
            found="Sí"
            how="${how:-process}"
            details="${details:+$details; }proceso $proc"
        fi
    done
    # paquetes
    for pkg in "tigervnc-standalone-server" "tigervnc-scraping-server" "tightvncserver" "realvnc-vnc-server" "x11vnc"; do
        if has_pkg "$pkg"; then
            found="Sí"
            how="${how:-paquete}"
            details="${details:+$details; }deb $pkg"
        fi
    done
    # puertos VNC típicos
    for p in 5900 5901 5902 5903 5910 5920 5999; do
        if port_listening "$p"; then
            found="Sí"
            how="${how:-puerto}"
            details="${details:+$details; }tcp $p en escucha"
        fi
    done
    row "VNC servidores" "$found" "${how:-n/a}" "${details:-no detectado}"
}

# NoMachine
detect_nomachine() {
    local found="No" how="" details=""
    if has_service "nxserver.service"; then
        found="Sí"
        how="service"
        is_service_active "nxserver.service" && details="nxserver activo" || details="nxserver instalado"
    elif has_proc "nxserver"; then
        found="Sí"
        how="process"
        details="proceso nxserver"
    elif has_pkg "nomachine"; then
        found="Sí"
        how="paquete"
        details="deb nomachine"
    fi
    if port_listening 4000; then
        found="Sí"
        how="${how:-puerto}"
        details="${details:+$details; }tcp 4000 en escucha"
    fi
    row "NoMachine" "$found" "${how:-n/a}" "${details:-no detectado}"
}

# DWService Agent
detect_dwservice() {
    local found="No" how="" details=""
    if has_service "dwagent.service"; then
        found="Sí"
        how="service"
        is_service_active "dwagent.service" && details="dwagent activo" || details="dwagent instalado"
    elif has_proc "dwagent"; then
        found="Sí"
        how="process"
        details="proceso dwagent"
    elif has_pkg "dwagent"; then
        found="Sí"
        how="paquete"
        details="deb dwagent"
    fi
    row "DWService" "$found" "${how:-n/a}" "${details:-no detectado}"
}

# Splashtop Streamer
detect_splashtop() {
    local found="No" how="" details=""
    for svc in "splashtop-streamer.service" "splashtop-streamer"; do
        if has_service "$svc"; then
            found="Sí"
            how="service"
            if is_service_active "$svc"; then details="$svc activo"; else details="$svc instalado"; fi
        fi
    done
    if has_proc "Splashtop Streamer" || has_proc "SRFeature"; then
        found="Sí"
        how="${how:-process}"
        details="${details:+$details; }procesos splashtop"
    fi
    row "Splashtop" "$found" "${how:-n/a}" "${details:-no detectado}"
}

# Ejecución de detectores
detect_anydesk
detect_teamviewer
detect_crd
detect_rustdesk
detect_xrdp
detect_gnome_remote_desktop
detect_vnc
detect_nomachine
detect_dwservice
detect_splashtop

echo
echo "Tip: para más detalle de puertos escucha ejecuta: ss -ltnup | sed -n '1,50p'"
echo "Tip: si falta privilegio para systemctl, reintenta con sudo: sudo $0"
