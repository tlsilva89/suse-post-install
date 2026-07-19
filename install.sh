#!/bin/bash

set -e

# Diretório onde este script está (para localizar kitty.conf etc.)
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# Cores para output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Funções auxiliares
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

# Verifica se é root ou tem acesso a sudo
check_privileges() {
    if [[ $EUID -ne 0 ]] && ! sudo -n true 2>/dev/null; then
        print_error "Este script requer privilégios de root ou acesso a sudo sem senha"
        exit 1
    fi
}

# Função para executar comandos com sudo
run_sudo() {
    if [[ $EUID -ne 0 ]]; then
        sudo "$@"
    else
        "$@"
    fi
}

# Wrapper padrão do zypper (não-interativo, aceita licenças)
zypper_install() {
    run_sudo zypper --non-interactive install --auto-agree-with-licenses "$@"
}

# Verifica se um pacote RPM está instalado
is_installed() {
    rpm -q "$1" &> /dev/null
}

# Usuário e home reais (mesmo quando o script roda via sudo)
if [[ -n "$SUDO_USER" ]]; then
    TARGET_USER="$SUDO_USER"
else
    TARGET_USER="$USER"
fi
TARGET_HOME="$(getent passwd "$TARGET_USER" | cut -d: -f6)"

# Executa um comando como o usuário alvo (nunca como root)
run_as_user() {
    if [[ "$(id -un)" == "$TARGET_USER" ]]; then
        "$@"
    else
        run_sudo -u "$TARGET_USER" "$@"
    fi
}

# Atualiza o sistema (Tumbleweed é rolling release → usa 'dup')
update_system() {
    print_header "Atualizando sistema (zypper dup)"
    run_sudo zypper --non-interactive refresh
    run_sudo zypper --non-interactive dup --auto-agree-with-licenses
    print_success "Sistema atualizado"
}

# Habilita o repositório Packman (codecs multimídia, unrar, etc.)
enable_packman() {
    print_header "Habilitando repositório Packman"

    if zypper lr 2>/dev/null | grep -qi "packman"; then
        print_success "Packman já está habilitado"
    else
        print_info "Adicionando repositório Packman (Essentials)..."
        run_sudo zypper --non-interactive addrepo -cfp 90 \
            'https://ftp.gwdg.de/pub/linux/misc/packman/suse/openSUSE_Tumbleweed/Essentials/' packman \
            || print_error "Falha ao adicionar Packman"
        run_sudo zypper --non-interactive --gpg-auto-import-keys refresh
    fi

    # Troca de fornecedor para os codecs do Packman (VLC, ffmpeg completo, etc.)
    print_info "Sincronizando pacotes multimídia com o Packman..."
    run_sudo zypper --non-interactive dup --from packman --allow-vendor-change --auto-agree-with-licenses \
        || print_error "Falha ao sincronizar com o Packman"

    print_success "Packman configurado"
}

# Detecta e instala microcode da CPU + drivers de vídeo corretos
install_hardware_drivers() {
    print_header "Detectando hardware e instalando drivers"

    # --- Microcode da CPU ---
    if grep -q "GenuineIntel" /proc/cpuinfo; then
        print_info "CPU Intel detectada → ucode-intel"
        zypper_install ucode-intel || print_error "Falha ao instalar ucode-intel"
    elif grep -q "AuthenticAMD" /proc/cpuinfo; then
        print_info "CPU AMD detectada → ucode-amd"
        zypper_install ucode-amd || print_error "Falha ao instalar ucode-amd"
    fi

    # --- Drivers de vídeo (com libs 32-bit para Steam) ---
    local gpu_info
    gpu_info="$(lspci 2>/dev/null | grep -iE 'vga|3d|display')"

    if echo "$gpu_info" | grep -iq "intel"; then
        print_info "GPU Intel detectada → Mesa + Vulkan Intel"
        zypper_install Mesa Mesa-32bit libvulkan_intel libvulkan_intel-32bit \
            intel-media-driver || print_error "Falha nos drivers Intel"
    fi

    if echo "$gpu_info" | grep -iqE "amd|radeon|ati"; then
        print_info "GPU AMD detectada → Mesa + Vulkan Radeon"
        zypper_install Mesa Mesa-32bit libvulkan_radeon libvulkan_radeon-32bit \
            libva-mesa-driver || print_error "Falha nos drivers AMD"
    fi

    if echo "$gpu_info" | grep -iq "nvidia"; then
        print_info "GPU NVIDIA detectada → repositório NVIDIA + driver G06"
        if ! zypper lr 2>/dev/null | grep -qi "NVIDIA"; then
            run_sudo zypper --non-interactive addrepo --refresh \
                'https://download.nvidia.com/opensuse/tumbleweed' NVIDIA || true
            run_sudo zypper --non-interactive --gpg-auto-import-keys refresh
        fi
        # Instala o driver recomendado para a GPU detectada
        run_sudo zypper --non-interactive install --auto-agree-with-licenses \
            x11-video-nvidiaG06 nvidia-video-G06 nvidia-gl-G06 nvidia-gl-G06-32bit \
            || run_sudo zypper --non-interactive install-new-recommends --repo NVIDIA \
            || print_error "Falha nos drivers NVIDIA (verifique manualmente com 'zypper install-new-recommends')"
    fi

    print_success "Drivers de hardware instalados"
}

# Instala pacotes do repositório oficial (zypper)
install_zypper_packages() {
    print_header "Instalando pacotes do zypper"

    # Ferramentas de compilação → pattern devel_basis
    print_info "Instalando pattern de desenvolvimento (devel_basis)..."
    run_sudo zypper --non-interactive install -t pattern devel_basis \
        || print_error "Falha ao instalar o pattern devel_basis"

    local packages=(
        "git"
        "ark"
        "unrar"                     # requer Packman (habilitado antes)
        "kitty"
        "fish"
        "nodejs-default"
        "npm-default"
        "dotnet-sdk-10.0"           # LTS atual; inclui o runtime
        "python3"
        "python3-pip"
        "telegram-desktop"
        "qbittorrent"
        "MozillaThunderbird"
        "okular"
        "kate"
        "gwenview"
        "kcalc"
        "efibootmgr"
        "docker"
        "docker-compose"
        "steam"                     # repo padrão (non-oss) do Tumbleweed

        # --- Essenciais do sistema ---
        "sof-firmware"              # firmware de áudio (notebooks modernos)
        "power-profiles-daemon"     # gerenciamento de energia (KDE PowerDevil)
        "NetworkManager"            # gerência de rede/Wi-Fi
        "bluez"                     # stack Bluetooth (inclui utilitários)
        "xdg-desktop-portal-kde"    # integração de apps Flatpak no KDE
        "p7zip-full"                # backend do Ark (.7z)
        "unzip"                     # backend do Ark (.zip)
        "zip"
        "firewalld"                 # firewall
        "openssh"                   # cliente/servidor SSH
        "man"                       # páginas de manual
        "man-pages"
        "wget"

        # --- Impressão ---
        "cups"
        "cups-filters"
        "print-manager"
        "system-config-printer"

        # --- Fontes (renderização web/Discord) ---
        "google-noto-sans-cjk-fonts"    # caracteres asiáticos
        "google-noto-coloremoji-fonts"  # emojis coloridos
        "liberation-fonts"              # substitutos de Arial/Times
        "dejavu-fonts"
    )

    for package in "${packages[@]}"; do
        print_info "Instalando $package..."
        zypper_install "$package" || print_error "Falha ao instalar $package"
    done

    print_success "Pacotes do zypper instalados"
}

# Instala a JetBrainsMono Nerd Font (usada pelo kitty.conf / tema agnoster)
install_nerd_font() {
    print_header "Instalando JetBrainsMono Nerd Font"

    local font_dir="$TARGET_HOME/.local/share/fonts"
    if run_as_user fc-list 2>/dev/null | grep -qi "JetBrainsMono Nerd Font"; then
        print_success "JetBrainsMono Nerd Font já está instalada"
        return
    fi

    print_info "Baixando JetBrainsMono Nerd Font do GitHub..."
    local tmp_zip="/tmp/JetBrainsMono-nerd-$$.zip"
    if curl -fsSL \
        "https://github.com/ryanoasis/nerd-fonts/releases/latest/download/JetBrainsMono.zip" \
        -o "$tmp_zip"; then
        run_as_user mkdir -p "$font_dir"
        run_as_user unzip -o "$tmp_zip" -d "$font_dir/JetBrainsMonoNerd" > /dev/null
        rm -f "$tmp_zip"
        run_as_user fc-cache -f "$font_dir" > /dev/null 2>&1 || true
        print_success "JetBrainsMono Nerd Font instalada"
    else
        print_error "Não foi possível baixar a JetBrainsMono Nerd Font"
    fi
}

# Instala e configura Flatpak
install_flatpak() {
    print_header "Configurando Flatpak"

    if ! command -v flatpak &> /dev/null; then
        zypper_install flatpak
    fi

    print_info "Adicionando repositório Flathub..."
    run_sudo flatpak remote-add --if-not-exists flathub https://flathub.org/repo/flathub.flatpakrepo || true

    print_success "Flatpak configurado"
}

# Instala aplicações Flatpak
# (O Flatpak cobre vários apps proprietários não disponíveis nos repos oficiais)
install_flatpak_apps() {
    print_header "Instalando aplicações Flatpak"

    local flatpak_apps=(
        "org.videolan.VLC"
        "com.termius.Termius"
        "com.heroicgameslauncher.hgl"
        "com.spotify.Client"                 # Spotify
        "com.discordapp.Discord"             # Discord não está nos repos oficiais
        "io.podman_desktop.PodmanDesktop"    # Podman Desktop
        "io.dbeaver.DBeaverCommunity"        # DBeaver Community
        "org.onlyoffice.desktopeditors"      # OnlyOffice
    )

    for app in "${flatpak_apps[@]}"; do
        print_info "Instalando $app..."
        run_sudo flatpak install -y flathub "$app" || print_error "Falha ao instalar $app"
    done

    print_success "Aplicações Flatpak instaladas"
}

# Remove o LibreOffice (vem pré-instalado no KDE) já que usaremos o OnlyOffice
remove_libreoffice() {
    print_header "Removendo LibreOffice (usaremos o OnlyOffice)"

    # Lista todos os pacotes libreoffice-* atualmente instalados
    local lo_packages
    lo_packages="$(rpm -qa --qf '%{NAME}\n' 'libreoffice*' 2>/dev/null)"

    if [[ -z "$lo_packages" ]]; then
        print_success "LibreOffice não está instalado — nada a remover"
        return
    fi

    print_info "Removendo pacotes do LibreOffice..."
    # --clean-deps remove também as dependências que ficarem órfãs
    echo "$lo_packages" | xargs -r run_sudo zypper --non-interactive remove --clean-deps \
        || print_error "Falha ao remover o LibreOffice"

    print_success "LibreOffice removido"
}

# Instala pacotes de repositórios de terceiros (Brave, VS Code)
install_thirdparty_repos() {
    print_header "Instalando apps de repositórios de terceiros"

    # --- Brave Browser (repo oficial) ---
    if ! is_installed brave-browser; then
        print_info "Adicionando repositório do Brave Browser..."
        run_sudo rpm --import https://brave-browser-rpm-release.s3.brave.com/brave-core.asc || true
        run_sudo zypper --non-interactive addrepo --refresh \
            https://brave-browser-rpm-release.s3.brave.com/x86_64/ brave-browser || true
        run_sudo zypper --non-interactive --gpg-auto-import-keys refresh
        zypper_install brave-browser || print_error "Falha ao instalar o Brave"
    else
        print_success "Brave já está instalado"
    fi

    # --- Visual Studio Code (repo oficial da Microsoft) ---
    if ! is_installed code; then
        print_info "Adicionando repositório do Visual Studio Code..."
        run_sudo rpm --import https://packages.microsoft.com/keys/microsoft.asc || true
        echo -e "[code]\nname=Visual Studio Code\nbaseurl=https://packages.microsoft.com/yumrepos/vscode\nenabled=1\ntype=rpm-md\ngpgcheck=1\ngpgkey=https://packages.microsoft.com/keys/microsoft.asc" \
            | run_sudo tee /etc/zypp/repos.d/vscode.repo > /dev/null
        run_sudo zypper --non-interactive --gpg-auto-import-keys refresh
        zypper_install code || print_error "Falha ao instalar o VS Code"
    else
        print_success "VS Code já está instalado"
    fi

    print_success "Apps de terceiros instalados"
}

# Instala pacotes globais do npm
install_npm_packages() {
    print_header "Instalando pacotes globais do npm"

    if ! command -v npm &> /dev/null; then
        print_error "npm não está instalado. Abortando instalação de pacotes npm."
        return 1
    fi

    local npm_packages=(
        "@angular/cli"
    )

    for package in "${npm_packages[@]}"; do
        print_info "Instalando $package..."
        run_sudo npm install -g "$package" || print_error "Falha ao instalar $package"
    done

    print_success "Pacotes globais do npm instalados"
}

# Configura Kitty, Fish, Oh My Fish e tema agnoster
configure_terminal_shell() {
    print_header "Configurando terminal (Kitty) e shell (Fish)"

    local fish_path
    fish_path="$(command -v fish || echo /usr/bin/fish)"

    # --- 1. Aplica o kitty.conf ---
    if [[ -f "$SCRIPT_DIR/kitty.conf" ]]; then
        print_info "Aplicando kitty.conf em ~/.config/kitty/..."
        run_as_user mkdir -p "$TARGET_HOME/.config/kitty"
        run_as_user cp "$SCRIPT_DIR/kitty.conf" "$TARGET_HOME/.config/kitty/kitty.conf"
        print_success "kitty.conf aplicado"
    else
        print_error "kitty.conf não encontrado em $SCRIPT_DIR — pulando"
    fi

    # --- 2. Define Fish como shell padrão ---
    if ! grep -q "^$fish_path$" /etc/shells 2>/dev/null; then
        print_info "Registrando $fish_path em /etc/shells..."
        echo "$fish_path" | run_sudo tee -a /etc/shells > /dev/null
    fi
    print_info "Definindo Fish como shell padrão de $TARGET_USER..."
    run_sudo chsh -s "$fish_path" "$TARGET_USER" || print_error "Falha ao alterar o shell padrão"

    # --- 3. Define Kitty como terminal padrão ---
    print_info "Definindo Kitty como terminal padrão..."
    # KDE Plasma (kwriteconfig6 / kwriteconfig5)
    if command -v kwriteconfig6 &> /dev/null; then
        run_as_user kwriteconfig6 --file kdeglobals --group General --key TerminalApplication kitty || true
    elif command -v kwriteconfig5 &> /dev/null; then
        run_as_user kwriteconfig5 --file kdeglobals --group General --key TerminalApplication kitty || true
    fi
    # Fallback genérico: variável TERMINAL para o fish
    run_as_user mkdir -p "$TARGET_HOME/.config/fish"
    if ! run_as_user grep -q "set -gx TERMINAL kitty" "$TARGET_HOME/.config/fish/config.fish" 2>/dev/null; then
        echo "set -gx TERMINAL kitty" | run_as_user tee -a "$TARGET_HOME/.config/fish/config.fish" > /dev/null
    fi

    # --- 4. Instala Oh My Fish + tema agnoster ---
    if run_as_user test -d "$TARGET_HOME/.local/share/omf"; then
        print_success "Oh My Fish já está instalado"
    else
        print_info "Instalando Oh My Fish..."
        local omf_installer="/tmp/omf-install-$$"
        if curl -fsSL https://raw.githubusercontent.com/oh-my-fish/oh-my-fish/master/bin/install -o "$omf_installer"; then
            chmod +r "$omf_installer"
            run_as_user fish "$omf_installer" --noninteractive --yes || print_error "Falha ao instalar Oh My Fish"
            rm -f "$omf_installer"
        else
            print_error "Não foi possível baixar o instalador do Oh My Fish"
        fi
    fi

    print_info "Instalando e ativando o tema agnoster..."
    run_as_user fish -c "omf install agnoster; omf theme agnoster" || print_error "Falha ao configurar o tema agnoster"

    print_success "Terminal e shell configurados"
}

# Configurações pós-instalação
post_install_config() {
    print_header "Configurações pós-instalação"

    # Habilita serviços do sistema (apenas se o pacote estiver instalado)
    enable_service_if_installed() {
        local pkg="$1" svc="$2"
        if is_installed "$pkg"; then
            print_info "Habilitando $svc..."
            run_sudo systemctl enable "$svc" || print_error "Falha ao habilitar $svc"
        fi
    }

    enable_service_if_installed docker docker.service
    enable_service_if_installed NetworkManager NetworkManager.service
    enable_service_if_installed bluez bluetooth.service
    enable_service_if_installed cups cups.service
    enable_service_if_installed firewalld firewalld.service
    enable_service_if_installed power-profiles-daemon power-profiles-daemon.service

    # Inicia o Docker imediatamente (os demais sobem no próximo boot)
    if is_installed docker; then
        run_sudo systemctl start docker || true
    fi

    # Adiciona o usuário ao grupo docker
    print_info "Adicionando $TARGET_USER ao grupo docker..."
    run_sudo usermod -aG docker "$TARGET_USER"
    print_info "Necessário logout/login para as mudanças de grupo terem efeito"

    print_success "Configurações pós-instalação concluídas"
}

# Função principal
main() {
    print_header "SCRIPT DE PÓS-INSTALAÇÃO OPENSUSE TUMBLEWEED"
    echo ""

    check_privileges

    update_system
    echo ""

    enable_packman
    echo ""

    install_hardware_drivers
    echo ""

    install_zypper_packages
    echo ""

    install_nerd_font
    echo ""

    install_flatpak
    echo ""

    install_flatpak_apps
    echo ""

    remove_libreoffice
    echo ""

    install_thirdparty_repos
    echo ""

    install_npm_packages
    echo ""

    configure_terminal_shell
    echo ""

    post_install_config
    echo ""

    print_header "INSTALAÇÃO CONCLUÍDA"
    echo -e "${GREEN}Todos os pacotes foram instalados com sucesso!${NC}"
    echo ""
    echo "Já configurado automaticamente:"
    echo "  • Fish definido como shell padrão"
    echo "  • Kitty definido como terminal padrão (+ kitty.conf aplicado)"
    echo "  • Oh My Fish instalado com o tema agnoster"
    echo "  • Repositório Packman (codecs multimídia) habilitado"
    echo ""
    echo "Próximos passos recomendados:"
    echo "1. Faça logout e login novamente para aplicar o shell padrão e os grupos"
    echo "2. Abra o Kitty para ver o tema agnoster + Dracula Purple"
}

main "$@"
