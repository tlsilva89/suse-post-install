# Script de Pós-Instalação openSUSE Tumbleweed

Script automatizado para configurar um sistema **openSUSE Tumbleweed + KDE Plasma** pronto para uso, com foco em **desenvolvimento web**. Instala pacotes, drivers, configura terminal/shell e habilita serviços essenciais.

> 🔧 Usa o ecossistema openSUSE (`zypper`, Packman, Flatpak e repositórios oficiais de terceiros) para deixar o sistema pronto para desenvolvimento.

## 📋 O que o script instala

### Pacotes dos Repositórios Oficiais (zypper)
- **Desenvolvimento**: git, pattern `devel_basis` (equivalente ao `base-devel`), nodejs-default, npm-default, python3, python3-pip, dotnet-sdk-10.0 (.NET LTS)
- **Terminal & Shell**: kitty, fish
- **Fontes**: JetBrainsMono Nerd Font (instalada do GitHub), google-noto-coloremoji-fonts, google-noto-sans-cjk-fonts, liberation-fonts, dejavu-fonts
- **Compressão**: ark, unrar, p7zip-full, unzip, zip
- **Comunicação**: telegram-desktop, MozillaThunderbird
- **Multimídia**: qbittorrent
- **Gaming**: steam
- **Aplicações KDE**: okular, kate, gwenview, kcalc
- **Container**: docker, docker-compose
- **Sistema/Boot**: efibootmgr
- **Essenciais**: sof-firmware, power-profiles-daemon, NetworkManager, bluez, xdg-desktop-portal-kde, firewalld, openssh, man, man-pages, wget
- **Impressão**: cups, cups-filters, print-manager, system-config-printer

### Drivers detectados automaticamente
O script detecta seu hardware e instala os drivers corretos:
- **Microcode da CPU**: `ucode-intel` ou `ucode-amd`
- **GPU**: Mesa + Vulkan adequado (Intel / AMD / NVIDIA) com libs 32-bit para Steam/Proton
  - NVIDIA: adiciona o repositório oficial da NVIDIA e instala o driver G06

### Repositório Packman
Habilita o **Packman** e faz a troca de fornecedor dos pacotes multimídia (`zypper dup --from packman`), garantindo **codecs completos** (ffmpeg, VLC etc.) e o `unrar`.

### Pacotes globais do npm
- Angular CLI (`@angular/cli`)

### Aplicações Flatpak
O **Flatpak** cobre vários apps proprietários não disponíveis nos repositórios oficiais:
- VLC
- Termius
- Heroic Games Launcher (Epic Games / GOG / Amazon Prime)
- Spotify
- Discord *(não está nos repos oficiais)*
- Podman Desktop
- DBeaver Community
- OnlyOffice *(o **LibreOffice**, pré-instalado no KDE, é removido em favor dele)*

### Apps de Repositórios de Terceiros
Instalados a partir dos repositórios oficiais dos próprios fornecedores:
- Brave Browser (repo oficial da Brave)
- Visual Studio Code (repo oficial da Microsoft)

## ⚙️ Configuração automática do terminal

Além de instalar pacotes, o script deixa o ambiente pronto:
- ✅ **Fish** definido como shell padrão
- ✅ **Kitty** definido como terminal padrão + `kitty.conf` aplicado (tema Dracula Purple)
- ✅ **Oh My Fish** instalado com o tema **agnoster**

## 🔌 Serviços habilitados automaticamente

O script habilita (e inicia, quando aplicável) os serviços — apenas se o pacote correspondente estiver instalado:
- `docker`
- `NetworkManager`
- `bluetooth`
- `cups` (impressão)
- `firewalld`
- `power-profiles-daemon`

## 🚀 Como usar

### 1. Prepare o repositório
```bash
git clone https://github.com/seu-usuario/suse-post-install.git
cd suse-post-install
```

### 2. Execute o script (como usuário normal)
```bash
./install.sh
```

> 💡 Rode como **seu usuário** (não como root). O script usa `sudo` internamente quando precisa, e detecta o usuário real via `$SUDO_USER` caso rode com sudo — assim as configurações de shell/terminal vão para o seu perfil, e não para o root.

### 3. Ao final
Faça **logout e login** para aplicar o shell padrão (Fish) e as permissões de grupo (Docker).

## 🔀 Modo alternativo: instalação customizável

Em vez do `install.sh`, você pode escolher exatamente o que instalar editando um arquivo de configuração:

```bash
nano packages.conf          # comente/descomente os pacotes desejados
./install-from-config.sh
```

O `packages.conf` separa os pacotes em seções: **ZYPPER**, **FLATPAK**, **REPO** (terceiros) e **NPM**.

> ⚠️ O modo config instala **apenas os pacotes** listados. A auto-detecção de drivers, o Packman, a Nerd Font, a configuração de terminal e a habilitação de serviços existem **somente no `install.sh`**.

## 🗑️ Desinstalação

```bash
./uninstall.sh
```

Você precisará confirmar digitando `sim`. Remove os pacotes zypper/Flatpak principais e limpa dependências órfãs (`--clean-deps`).

> ℹ️ A desinstalação **não** reverte as configurações de shell/terminal, não remove drivers/microcode, os pacotes essenciais do sistema, nem os repositórios adicionados (Packman/NVIDIA/Brave/VS Code).

## ⚙️ Requisitos

- openSUSE Tumbleweed + KDE Plasma recém-instalado
- Acesso a `sudo`
- Conexão com a internet

## 📝 Ordem de execução do script

1. ✅ Atualiza o sistema (`zypper dup` — Tumbleweed é rolling release)
2. ✅ Habilita o **Packman** e sincroniza codecs multimídia
3. ✅ Detecta hardware e instala **microcode + drivers de vídeo**
4. ✅ Instala pacotes dos repositórios oficiais (+ pattern `devel_basis`)
5. ✅ Instala a **JetBrainsMono Nerd Font**
6. ✅ Configura Flatpak (Flathub) e instala aplicações Flatpak
7. ✅ Remove o **LibreOffice** (usaremos o OnlyOffice)
8. ✅ Instala apps de repositórios de terceiros (Brave, VS Code)
9. ✅ Instala pacotes globais do npm (Angular CLI)
10. ✅ Configura Kitty + Fish + Oh My Fish (tema agnoster)
11. ✅ Habilita serviços e adiciona o usuário ao grupo `docker`

## 🐛 Solução de Problemas

### "Falha ao instalar [pacote]"
- Verifique se o pacote existe: `zypper search nome`
- Tente instalar manualmente: `sudo zypper install nome`
- Alguns nomes mudam entre versões (ex.: `dotnet-sdk-10.0` vs `dotnet-sdk-9.0`). Ajuste no `install.sh`/`packages.conf` se necessário.

### Conflitos de fornecedor com o Packman
Ao rodar `zypper dup`, se aparecer pergunta sobre troca de fornecedor, mantenha os pacotes do Packman para ter os codecs completos:
```bash
sudo zypper dup --from packman --allow-vendor-change
```

### Steam não instala
O `steam` vem do repositório `non-oss` do Tumbleweed. Se não estiver disponível, use o Flatpak:
```bash
flatpak install flathub com.valvesoftware.Steam
```

### Tema agnoster com símbolos quebrados
O agnoster precisa de uma Nerd Font. O script instala a `JetBrainsMono Nerd Font` em `~/.local/share/fonts`. Se ainda aparecer quebrado, confirme: `fc-list | grep -i "JetBrainsMono Nerd"`.

### GPU NVIDIA
O script adiciona o repositório oficial da NVIDIA e instala o driver **G06** (GPUs Maxwell/GTX 900 em diante). Para placas mais antigas, consulte a [wiki do openSUSE sobre NVIDIA](https://en.opensuse.org/SDB:NVIDIA_drivers) e ajuste a função `install_hardware_drivers` do `install.sh`.

## 📦 Customizando o Script

Edite os arrays no `install.sh`:
- `packages` — pacotes do zypper
- `flatpak_apps` — aplicações Flatpak
- `install_thirdparty_repos` — apps de repositórios de terceiros
- `npm_packages` — pacotes globais do npm

Ou use o `packages.conf` com o `install-from-config.sh`.

## 📂 Estrutura dos Arquivos

```
suse-post-install/
├── install.sh                 # Script principal (completo)
├── install-from-config.sh     # Instalação customizável via packages.conf
├── packages.conf              # Lista de pacotes configurável
├── uninstall.sh               # Desinstalação
├── kitty.conf                 # Configuração do terminal Kitty (Dracula Purple)
├── README.md                  # Este arquivo
└── QUICKSTART.md              # Guia rápido
```

## 💡 Dicas

- Rode em um terminal multiplexado (tmux/screen) para não perder progresso
- Mantenha a conexão estável — alguns pacotes são grandes
- Após instalar, faça logout/login para aplicar shell e grupos
- Configure o Git: `git config --global user.name "Seu Nome"`

## 📄 Licença

Sinta-se livre para usar e modificar este script conforme necessário.

---

**Criado para simplificar a configuração inicial do openSUSE Tumbleweed + KDE Plasma**
