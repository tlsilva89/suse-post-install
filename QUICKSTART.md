# 🚀 Quick Start - openSUSE Post-Install

Guia rápido para usar o script de pós-instalação do openSUSE Tumbleweed.

## Opção 1️⃣: Instalação Padrão (Recomendado)

```bash
./install.sh
```

Instala todos os pacotes pré-configurados listados no script.

**Tempo estimado**: 30-60 minutos (depende de sua conexão)

## Opção 2️⃣: Instalação Customizável

### Passo 1: Edite os pacotes desejados
```bash
nano packages.conf
# ou
vim packages.conf
```

Descomente os pacotes que deseja instalar e comente o resto.

### Passo 2: Execute o script customizado
```bash
./install-from-config.sh
```

Ou use um arquivo de configuração diferente:
```bash
./install-from-config.sh seu-arquivo.conf
```

## Opção 3️⃣: Desinstalação

Se precisar remover os pacotes instalados:

```bash
./uninstall.sh
```

> ⚠️ Você será pedido para confirmar com a palavra "sim"

## 📋 Checklist Pós-Instalação

> ✅ O `install.sh` já configura **automaticamente**: shell padrão (Fish), terminal padrão (Kitty + kitty.conf), Oh My Fish com tema agnoster, grupo Docker e serviços do sistema.

### 1. Faça logout e login
Necessário para aplicar o **shell padrão (Fish)** e as **permissões de grupo (Docker)**.

### 2. Teste a instalação
```bash
git --version
node --version
ng version          # Angular CLI
docker --version
flatpak --version
echo $SHELL         # deve apontar para o fish
```

### 3. Configure o Git
```bash
git config --global user.name "Seu Nome"
git config --global user.email "seu@email.com"
```

## 🐛 Problemas Comuns

### "Permission denied"
```bash
chmod +x install.sh
chmod +x install-from-config.sh
chmod +x uninstall.sh
```

### Conflito de fornecedor ao atualizar (Packman)
Mantenha os pacotes do Packman para ter codecs completos:
```bash
sudo zypper dup --from packman --allow-vendor-change
```

### Docker não funciona
```bash
sudo systemctl start docker
sudo systemctl enable docker
sudo usermod -aG docker $USER
# Faça logout e login
```

### Steam não instala pelo zypper
Use o Flatpak como alternativa:
```bash
flatpak install flathub com.valvesoftware.Steam
```

### Falta espaço em disco
O script requer ~5-10GB de espaço livre durante a instalação.

## 📦 Estrutura dos Arquivos

```
suse-post-install/
├── install.sh                 # Script principal de instalação
├── install-from-config.sh     # Script customizável via packages.conf
├── packages.conf              # Arquivo de configuração de pacotes
├── uninstall.sh               # Script para desinstalar
├── kitty.conf                 # Config do terminal Kitty (Dracula Purple)
├── README.md                  # Documentação completa
└── QUICKSTART.md              # Este arquivo
```

## ⚡ Dicas Rápidas

- **Buscar pacotes**: `zypper search nome`
- **Info do pacote**: `zypper info nome`
- **Monitorar progresso**: Execute em um terminal multiplexado (tmux/screen)
- **Reinstalar um pacote**: `sudo zypper install --force nome`
- **Limpar cache**: `sudo zypper clean --all`
- **Listar repositórios**: `zypper lr`

## 📚 Próximos Passos

1. Personalize sua configuração de shell (Fish)
2. Configure Git: `git config --global user.name "Seu Nome"`
3. Autentique no GitHub/GitLab se necessário
4. Instale extensões/plugins para suas ferramentas

## 🔗 Recursos Úteis

- [openSUSE Wiki](https://en.opensuse.org/)
- [Portal do zypper](https://en.opensuse.org/SDB:Zypper_usage)
- [Packman](https://pmbs.links2linux.org/)
- [Fish Shell Docs](https://fishshell.com/docs/current/)
- [Flatpak](https://flatpak.org/)

---

**Precisa de ajuda?** Verifique o README.md para documentação completa.
