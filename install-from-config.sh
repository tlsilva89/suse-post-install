#!/bin/bash

set -e

# Script de instalação que lê a configuração de packages.conf
# Uso: ./install-from-config.sh [config-file]

CONFIG_FILE="${1:-./packages.conf}"
BLUE='\033[0;34m'
GREEN='\033[0;32m'
RED='\033[0;31m'
YELLOW='\033[1;33m'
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

# Verifica se arquivo de configuração existe
if [[ ! -f "$CONFIG_FILE" ]]; then
    print_error "Arquivo de configuração não encontrado: $CONFIG_FILE"
    exit 1
fi

# Função para executar comandos com sudo
run_sudo() {
    if [[ $EUID -ne 0 ]]; then
        sudo "$@"
    else
        "$@"
    fi
}

zypper_install() {
    run_sudo zypper --non-interactive install --auto-agree-with-licenses "$@"
}

is_installed() {
    rpm -q "$1" &> /dev/null
}

# Separa pacotes por tipo
declare -a ZYPPER_PACKAGES
declare -a FLATPAK_APPS
declare -a REPO_PACKAGES
declare -a NPM_PACKAGES

# Seção atual: zypper | flatpak | repo | npm
section="zypper"

while IFS= read -r line; do
    # Detecta seções pelos cabeçalhos (linhas de comentário) ANTES de pular comentários
    if [[ "$line" =~ FLATPAK ]]; then
        section="flatpak"
        continue
    elif [[ "$line" =~ REPO ]]; then
        section="repo"
        continue
    elif [[ "$line" =~ NPM ]]; then
        section="npm"
        continue
    fi

    # Pula comentários e linhas vazias
    [[ "$line" =~ ^[[:space:]]*# ]] && continue
    [[ -z "$line" ]] && continue

    # Remove comentários inline e espaços nas pontas
    line="${line%%#*}"
    line="${line#"${line%%[![:space:]]*}"}"
    line="${line%"${line##*[![:space:]]}"}"

    [[ -z "$line" ]] && continue

    # Classifica o pacote pela seção atual
    case "$section" in
        flatpak) FLATPAK_APPS+=("$line") ;;
        repo)    REPO_PACKAGES+=("$line") ;;
        npm)     NPM_PACKAGES+=("$line") ;;
        *)       ZYPPER_PACKAGES+=("$line") ;;
    esac
done < "$CONFIG_FILE"

# Atualiza sistema (Tumbleweed → dup)
update_system() {
    print_header "Atualizando sistema (zypper dup)"
    run_sudo zypper --non-interactive refresh
    run_sudo zypper --non-interactive dup --auto-agree-with-licenses
    print_success "Sistema atualizado"
}

# Instala pacotes do zypper
install_zypper() {
    if [[ ${#ZYPPER_PACKAGES[@]} -eq 0 ]]; then
        print_info "Nenhum pacote do zypper para instalar"
        return
    fi

    print_header "Instalando ${#ZYPPER_PACKAGES[@]} pacotes do zypper"

    for package in "${ZYPPER_PACKAGES[@]}"; do
        # 'devel_basis' é um PATTERN, não um pacote comum
        if [[ "$package" == "devel_basis" ]]; then
            print_info "Instalando pattern devel_basis..."
            run_sudo zypper --non-interactive install -t pattern devel_basis \
                || print_error "Falha ao instalar o pattern devel_basis"
            continue
        fi
        print_info "Instalando $package..."
        zypper_install "$package" || print_error "Falha ao instalar $package"
    done

    print_success "Pacotes do zypper instalados"
}

# Configura Flatpak
setup_flatpak() {
    if [[ ${#FLATPAK_APPS[@]} -eq 0 ]]; then
        print_info "Nenhuma aplicação Flatpak para instalar"
        return
    fi

    print_header "Configurando Flatpak"

    if ! command -v flatpak &> /dev/null; then
        zypper_install flatpak
    fi

    print_info "Adicionando repositório Flathub..."
    run_sudo flatpak remote-add --if-not-exists flathub https://flathub.org/repo/flathub.flatpakrepo || true

    print_info "Instalando ${#FLATPAK_APPS[@]} aplicações Flatpak..."
    for app in "${FLATPAK_APPS[@]}"; do
        print_info "Instalando $app..."
        run_sudo flatpak install -y flathub "$app" || print_error "Falha ao instalar $app"
    done

    print_success "Flatpak configurado e aplicações instaladas"
}

# Instala apps de repositórios de terceiros (Brave, VS Code)
install_repo_packages() {
    if [[ ${#REPO_PACKAGES[@]} -eq 0 ]]; then
        print_info "Nenhum pacote de repositório de terceiros para instalar"
        return
    fi

    print_header "Instalando ${#REPO_PACKAGES[@]} apps de repositórios de terceiros"

    for package in "${REPO_PACKAGES[@]}"; do
        case "$package" in
            brave-browser)
                if is_installed brave-browser; then
                    print_success "Brave já está instalado"; continue
                fi
                print_info "Adicionando repositório do Brave..."
                run_sudo rpm --import https://brave-browser-rpm-release.s3.brave.com/brave-core.asc || true
                run_sudo zypper --non-interactive addrepo --refresh \
                    https://brave-browser-rpm-release.s3.brave.com/x86_64/ brave-browser || true
                run_sudo zypper --non-interactive --gpg-auto-import-keys refresh
                zypper_install brave-browser || print_error "Falha ao instalar o Brave"
                ;;
            code)
                if is_installed code; then
                    print_success "VS Code já está instalado"; continue
                fi
                print_info "Adicionando repositório do VS Code..."
                run_sudo rpm --import https://packages.microsoft.com/keys/microsoft.asc || true
                echo -e "[code]\nname=Visual Studio Code\nbaseurl=https://packages.microsoft.com/yumrepos/vscode\nenabled=1\ntype=rpm-md\ngpgcheck=1\ngpgkey=https://packages.microsoft.com/keys/microsoft.asc" \
                    | run_sudo tee /etc/zypp/repos.d/vscode.repo > /dev/null
                run_sudo zypper --non-interactive --gpg-auto-import-keys refresh
                zypper_install code || print_error "Falha ao instalar o VS Code"
                ;;
            *)
                print_info "Instalando $package via zypper..."
                zypper_install "$package" || print_error "Falha ao instalar $package"
                ;;
        esac
    done

    print_success "Apps de repositórios de terceiros instalados"
}

# Instala pacotes globais do npm
install_npm() {
    if [[ ${#NPM_PACKAGES[@]} -eq 0 ]]; then
        print_info "Nenhum pacote npm para instalar"
        return
    fi

    if ! command -v npm &> /dev/null; then
        print_error "npm não está instalado. Abortando instalação de pacotes npm."
        return 1
    fi

    print_header "Instalando ${#NPM_PACKAGES[@]} pacotes globais do npm"

    for package in "${NPM_PACKAGES[@]}"; do
        print_info "Instalando $package..."
        run_sudo npm install -g "$package" || print_error "Falha ao instalar $package"
    done

    print_success "Pacotes globais do npm instalados"
}

# Configurações pós-instalação
post_install() {
    print_header "Configurações pós-instalação"

    # Docker
    if is_installed docker; then
        print_info "Habilitando Docker..."
        run_sudo systemctl enable docker
        run_sudo systemctl start docker || true

        if [[ $EUID -ne 0 ]]; then
            print_info "Adicionando usuário ao grupo docker..."
            run_sudo usermod -aG docker "$USER"
        fi
    fi

    print_success "Configurações pós-instalação concluídas"
}

# Main
main() {
    print_header "OPENSUSE POST-INSTALL (Config)"
    echo "Usando configuração: $CONFIG_FILE"
    echo "Pacotes zypper: ${#ZYPPER_PACKAGES[@]}"
    echo "Apps Flatpak: ${#FLATPAK_APPS[@]}"
    echo "Apps de repositório: ${#REPO_PACKAGES[@]}"
    echo "Pacotes npm: ${#NPM_PACKAGES[@]}"
    echo ""

    if [[ $EUID -ne 0 ]] && ! sudo -n true 2>/dev/null; then
        print_error "Este script requer privilégios de root ou acesso a sudo"
        exit 1
    fi

    read -p "Continuar com a instalação? (s/n) " -n 1 -r
    echo
    if [[ ! $REPLY =~ ^[Ss]$ ]]; then
        print_info "Instalação cancelada"
        exit 0
    fi

    update_system
    echo ""
    install_zypper
    echo ""
    setup_flatpak
    echo ""
    install_repo_packages
    echo ""
    install_npm
    echo ""
    post_install
    echo ""

    print_header "INSTALAÇÃO CONCLUÍDA"
}

main "$@"
