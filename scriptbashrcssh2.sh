#!/bin/bash
# Script complet : création utilisateur, installation SSH, sécurisation, config bashrc
# Usage : sudo bash setup_ssh_devuser.sh

set -euo pipefail

USER="devuser1"
SSH_CONFIG="/etc/ssh/sshd_config"
USER_HOME="/home/$USER"
BASHRC="$USER_HOME/.bashrc"

echo "### 1. Saisie du mot de passe sécurisé pour l'utilisateur $USER"
while true; do
    read -s -p "Entrez un mot de passe pour l'utilisateur $USER : " PASSWORD
    echo
    read -s -p "Confirmez le mot de passe : " PASSWORD_CONFIRM
    echo
    if [[ "$PASSWORD" == "$PASSWORD_CONFIRM" && -n "$PASSWORD" ]]; then
        break
    else
        echo " Les mots de passe ne correspondent pas ou sont vides. Réessayez."
    fi
done

echo "### 2. Création de l'utilisateur $USER"
if id "$USER" &>/dev/null; then
    echo " L'utilisateur $USER existe déjà."
else
    adduser --disabled-password --gecos "" "$USER"
    echo "$USER:$PASSWORD" | chpasswd
    chage -d 0 "$USER"  # Force le changement de mot de passe
    echo " Utilisateur $USER créé."
fi

echo "### 3. Installation et activation du serveur SSH"
apt update
apt install -y openssh-server
systemctl enable ssh
systemctl restart ssh

echo "### 4. Sécurisation SSH"
if grep -q "^PermitRootLogin" "$SSH_CONFIG"; then
    sed -i "s/^PermitRootLogin.*/PermitRootLogin no/" "$SSH_CONFIG"
else
    echo "PermitRootLogin no" >> "$SSH_CONFIG"
fi

if grep -q "^AllowUsers" "$SSH_CONFIG"; then
    sed -i "s/^AllowUsers.*/AllowUsers $USER/" "$SSH_CONFIG"
else
    echo "AllowUsers $USER" >> "$SSH_CONFIG"
fi

systemctl restart ssh

echo "### 5. Configuration de $BASHRC"
if [ ! -f "$BASHRC" ]; then
    touch "$BASHRC"
    chown "$USER:$USER" "$BASHRC"
fi

# Contenu personnalisé à ajouter si pas déjà présent
CUSTOM_MARKER="# ==== CONFIG PERSO AUTO ===="
if ! grep -q "$CUSTOM_MARKER" "$BASHRC"; then
    cat << 'EOF' >> "$BASHRC"

# ==== CONFIG PERSO AUTO ====
# Message de bienvenue
echo "Bienvenue $(whoami) sur $(hostname) ! Nous sommes le $(date)"

# Alias utiles
alias ll='ls -lAh --color=auto'
alias gs='git status'
alias ..='cd ..'

# Définir une variable perso
export PROJET_DIR=~/mes_projets

# Affiche un message spécial si la session est une connexion SSH
if [ -n "$SSH_CONNECTION" ]; then
    echo "⚡ Vous êtes connecté en SSH depuis $SSH_CLIENT"
    echo "Bienvenue $USER sur $HOSTNAME ! Connexion SSH détectée."

    # Liste des commandes interdites
    forbidden_commands=("rm" "shutdown" "reboot" "init" "systemctl")

    for cmd in "${forbidden_commands[@]}"; do
        alias "$cmd"="echo 'Commande $cmd désactivée en SSH pour raison de sécurité.'"
    done
fi
# ==== FIN CONFIG PERSO ====
EOF

    chown "$USER:$USER" "$BASHRC"
    echo " Configuration bash personnalisée ajoutée à $BASHRC"
else
    echo "ℹ Configuration bash déjà présente, rien ajouté."
fi

echo "### 6. Informations finales"
IP=$(ip a | grep inet | grep -v '127.0.0.1' | grep -v 'docker0' | head -1 | awk '{print $2}' | cut -d/ -f1)
echo " Connexion SSH possible avec :"
echo "ssh $USER@$IP"
echo " Le mot de passe a été défini manuellement. L'utilisateur devra le changer à sa première connexion."
