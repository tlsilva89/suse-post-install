#!/bin/bash

set -e

# Script para desinstalar pacotes instalados pelo suse-post-install

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

print_header() {
    echo -e "${BLUE}=== $1 ===${NC}"
}

print_success() {
    echo -e "${GREEN}✓ $1${NC}"
}

print_error() {
    echo -e "${RED}✗ $1${NC}"
}

print_info() {
    echo -e "${YELLOW}→ $1${NC}"
}

print_warning() {
    echo -e "${RED}⚠ $1${NC}"
}

run_sudo() {
    if [[ $EUID -ne 0 ]]; then
        sudo "$@"
    else
        "$@"
    fi
}

is_installed() {
    rpm -q "$1" &> /dev/null
}

# Verifica privilégios
if [[ $EUID -ne 0 ]] && ! sudo -n true 2>/dev/null; then
    print_error "Este script requer privilégios de root ou acesso a sudo"
    exit 1
fi

print_header "OPENSUSE POST-INSTALL - DESINSTALAÇÃO"
echo ""
print_warning "Esta ação removerá pacotes instalados. Tenha cuidado!"
echo ""

# Pacotes para desinstalar (zypper)
ZYPPER_PACKAGES=(
    "git"
    "ark"
    "unrar"
    "kitty"
    "fish"
    "nodejs-default"
    "npm-default"
    "dotnet-sdk-10.0"
    "python3-pip"
    "telegram-desktop"
    "qbittorrent"
    "MozillaThunderbird"
    "okular"
    "kate"
    "gwenview"
    "kcalc"
    "efibootmgr"
    "steam"
    "docker"
    "docker-compose"
    "brave-browser"
    "code"
)

FLATPAK_APPS=(
    "org.videolan.VLC"
    "com.termius.Termius"
    "com.heroicgameslauncher.hgl"
    "com.spotify.Client"
    "com.discordapp.Discord"
    "io.podman_desktop.PodmanDesktop"
    "io.dbeaver.DBeaverCommunity"
    "org.onlyoffice.desktopeditors"
)

echo "Pacotes do zypper: ${#ZYPPER_PACKAGES[@]}"
echo "Apps Flatpak: ${#FLATPAK_APPS[@]}"
echo ""

read -p "Deseja continuar com a desinstalação? Digite 'sim' para confirmar: " confirmation

if [[ "$confirmation" != "sim" ]]; then
    print_info "Desinstalação cancelada"
    exit 0
fi

echo ""

# Remove apps Flatpak
if command -v flatpak &> /dev/null; then
    if [[ ${#FLATPAK_APPS[@]} -gt 0 ]]; then
        print_header "Removendo aplicações Flatpak"
        for app in "${FLATPAK_APPS[@]}"; do
            print_info "Removendo $app..."
            run_sudo flatpak remove -y "$app" || print_error "Falha ao remover $app"
        done
        print_success "Aplicações Flatpak removidas"
    fi
fi

echo ""

# Remove pacotes do zypper
print_header "Removendo pacotes do zypper"

# Filtra apenas pacotes instalados
installed_packages=()
for package in "${ZYPPER_PACKAGES[@]}"; do
    if is_installed "$package"; then
        installed_packages+=("$package")
    fi
done

if [[ ${#installed_packages[@]} -gt 0 ]]; then
    # --clean-deps remove dependências que ficaram órfãs junto com os pacotes
    run_sudo zypper --non-interactive remove --clean-deps "${installed_packages[@]}"
    print_success "${#installed_packages[@]} pacotes do zypper removidos"
else
    print_info "Nenhum pacote do zypper instalado para remover"
fi

echo ""

# Limpeza de dependências órfãs
print_header "Limpeza"
print_info "Removendo pacotes órfãos não utilizados..."
run_sudo zypper --non-interactive packages --orphaned 2>/dev/null | awk -F'|' 'NR>2 {gsub(/ /,"",$3); if($3!="") print $3}' \
    | xargs -r run_sudo zypper --non-interactive remove --clean-deps || true

print_success "Limpeza concluída"

echo ""
print_header "DESINSTALAÇÃO CONCLUÍDA"
echo "Todos os pacotes foram removidos"
