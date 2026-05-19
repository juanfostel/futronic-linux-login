# Next steps

Estado actual:

- Carpeta del proyecto: `C:\Users\admin\Desktop\futronic\futronic-linux-login`
- Usuario CachyOS: `juan`
- Usuario GitHub: `juanfostel`
- Email GitHub indicado por el usuario: `juanfostel@gmail.com`
- Repo Git local inicializado.
- Repo GitHub publico creado: `https://github.com/juanfostel/futronic-linux-login`
- Remoto local configurado:

```text
origin https://github.com/juanfostel/futronic-linux-login.git
```

- Commit local creado:

```text
f2580ce Add Futronic KDE login integration
```

Commits locales pendientes de estar en GitHub:

```text
e465ce5 Record GitHub username
3739fae Record CachyOS and GitHub user details
e3366b8 Document GitHub deploy next steps
f2580ce Add Futronic KDE login integration
```

No se pudo completar el push a GitHub desde Codex porque:

- `gh auth status` indica que no hay sesion GitHub CLI iniciada.
- `git push -u origin main` fallo con `403`.
- Git Credential Manager intento subir como `chatgptparametrico`, pero el repo pertenece a `juanfostel`.
- Hay que autenticar Git/GitHub CLI como `juanfostel` y volver a ejecutar el push.

## Continuar deploy a GitHub

Opcion A, usando GitHub CLI:

```bash
cd /ruta/a/futronic-linux-login
gh auth login
gh auth setup-git
git push -u origin main
```

Si hay credenciales de otra cuenta guardadas, cerrar esa sesion primero:

```bash
gh auth logout --hostname github.com
git credential-manager github logout
```

Luego volver a iniciar sesion como `juanfostel`:

```bash
gh auth login --hostname github.com --git-protocol https --web --scopes repo
gh auth setup-git
git push -u origin main
```

Opcion B, si se trabaja desde otra maquina:

```bash
cd /ruta/a/futronic-linux-login
git remote add origin https://github.com/juanfostel/futronic-linux-login.git
git branch -M main
git push -u origin main
```

Si Git pide marcar el directorio como seguro en Windows:

```bash
git config --global --add safe.directory C:/Users/admin/Desktop/futronic/futronic-linux-login
```

## Instalar en CachyOS

```bash
sudo pacman -S --needed base-devel pam libusb-compat kwallet-pam git

git clone https://github.com/juanfostel/futronic-linux-login.git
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
