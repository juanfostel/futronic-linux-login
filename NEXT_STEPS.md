# Next steps

Estado actual:

- Carpeta del proyecto: `C:\Users\admin\Desktop\futronic\futronic-linux-login`
- Usuario CachyOS: `juan`
- GitHub login/email indicado por el usuario: `juanfostel@gmail.com`
- Repo Git local inicializado.
- Commit local creado:

```text
f2580ce Add Futronic KDE login integration
```

No se pudo hacer push a GitHub desde Codex porque:

- `gh auth status` indica que no hay sesion GitHub iniciada.
- La integracion GitHub de Codex fallo por red.
- El navegador controlado por Codex abre `https://github.com/new`, pero queda en login.

## Continuar deploy a GitHub

Opcion A, usando GitHub CLI:

```bash
cd /ruta/a/futronic-linux-login
gh auth login
gh repo create futronic-linux-login --public --source=. --remote=origin --push
```

Opcion B, si el repo ya existe en GitHub:

```bash
cd /ruta/a/futronic-linux-login
git remote add origin https://github.com/TU_USUARIO_GITHUB/futronic-linux-login.git
git branch -M main
git push -u origin main
```

Nota: `juanfostel@gmail.com` es el login/email indicado. Para la URL
`https://github.com/TU_USUARIO_GITHUB/futronic-linux-login.git` usar el nombre
de usuario real de GitHub si no coincide con el email.

Si Git pide marcar el directorio como seguro en Windows:

```bash
git config --global --add safe.directory C:/Users/admin/Desktop/futronic/futronic-linux-login
```

## Instalar en CachyOS

```bash
sudo pacman -S --needed base-devel pam libusb-compat kwallet-pam git

git clone https://github.com/TU_USUARIO_GITHUB/futronic-linux-login.git
cd futronic-linux-login

bash -n scripts/install-cachy.sh
sudo ./scripts/install-cachy.sh --enable-kwallet-prompt juan --fingerprint-and-password --pam sddm --pam kde

sudo futronic-auth enroll juan
sudo futronic-auth verify juan

systemctl --user daemon-reload
systemctl --user enable --now futronic-lockwatch.service
systemctl --user status futronic-lockwatch.service
```

## Nota Brave/KWallet

Para que Brave guarde contrasenas en KWallet sin mostrar cartel aparte, no usar
`--password-store=basic`. El modo recomendado es:

```bash
sudo ./scripts/install-cachy.sh --enable-kwallet-prompt juan --fingerprint-and-password --pam sddm --pam kde
```

Esto exige huella y despues contrasena. PAM recibe la contrasena real,
`pam_kwallet5` puede abrir KDE Wallet, y Brave puede usarlo como almacenes seguro.
