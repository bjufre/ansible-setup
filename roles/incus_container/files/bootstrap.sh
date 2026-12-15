# Runs once as root inside a fresh Incus container (stdin of `incus exec`).
# Env: NAME, DEVUSER, DEVHOME (optional; default /home/$DEVUSER), PUBKEY, TS_AUTHKEY.
set -euo pipefail
export DEBIAN_FRONTEND=noninteractive
# The ansible task is no_log (auth key); read this inside the container on failure.
exec >/var/log/devbox-bootstrap.log 2>&1

apt-get update -qq
apt-get install -y -qq openssh-server sudo curl ca-certificates python3 >/dev/null

if ! id "$DEVUSER" >/dev/null 2>&1; then
  # A custom home (e.g. /Users/bj) keeps absolute paths identical to the Mac.
  if [ -n "${DEVHOME:-}" ]; then
    mkdir -p "$(dirname "$DEVHOME")"
    useradd -m -d "$DEVHOME" -s /bin/bash -G sudo "$DEVUSER"
    [ "$DEVHOME" = "/home/$DEVUSER" ] || ln -sfn "$DEVHOME" "/home/$DEVUSER"
  else
    useradd -m -s /bin/bash -G sudo "$DEVUSER"
  fi
fi
echo "$DEVUSER ALL=(ALL) NOPASSWD:ALL" >/etc/sudoers.d/90-devuser
chmod 440 /etc/sudoers.d/90-devuser

home="$(getent passwd "$DEVUSER" | cut -d: -f6)"
install -d -m 700 -o "$DEVUSER" -g "$DEVUSER" "$home/.ssh"
printf '%s\n' "$PUBKEY" >"$home/.ssh/authorized_keys"
chown "$DEVUSER:$DEVUSER" "$home/.ssh/authorized_keys"
chmod 600 "$home/.ssh/authorized_keys"

# Keys only.
printf 'PasswordAuthentication no\nKbdInteractiveAuthentication no\n' >/etc/ssh/sshd_config.d/90-devbox.conf
systemctl enable --now ssh

if [ -n "$TS_AUTHKEY" ]; then
  curl -fsSL https://tailscale.com/install.sh | sh
  tailscale up --hostname="$NAME" --authkey="$TS_AUTHKEY"
fi

touch /etc/devbox-bootstrapped
