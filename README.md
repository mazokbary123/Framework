# Framework

## Branche Extra : projet complet

| Dossier / fichier | Contenu |
|---|---|
| `src/`, `lib/`, `out/` | Le framework (`mg.itu.myframework`) |
| `App-Test/S3.PROG-SYS-Servlet-main/` | Application de test : CRUD Patient base sur le framework |
| `Autonome/` | Generation et verification des QR codes des patients (Python) |
| `run-projet.bat` | Build et demarrage de tout le projet |

### Prerequis (Windows)

- JDK 21 : `C:\Program Files\Java\jdk-21.0.11`
- Tomcat 10.1 : `C:\Tomcat10\apache-tomcat-10.1.24`
- XAMPP (MySQL/MariaDB + Apache)
- Python 3 (commande `py`)
- Apache : VirtualHost sur le port 7777 avec `DocumentRoot "C:\Users\local\cdn"`
  et `AllowOverride All` (le port 77 est bloque par Chrome/Edge : `ERR_UNSAFE_PORT`)

Les chemins se modifient en haut de `run-projet.bat`.

### Lancement

```bat
run-projet.bat          :: build + base hopital + Tomcat + surveillance QR + navigateur
run-projet.bat stop     :: arrete Tomcat
```

- Application : http://localhost:8080/hello/patients
- API JSON : http://localhost:8080/hello/api/patients
- Fiche via QR code : http://localhost:7777/patient/{id}

### QR codes (Autonome)

`run-projet.bat` lance `Autonome\run.bat --surveiller` dans une fenetre separee :
chaque patient cree ou modifie obtient son QR code en quelques secondes, sans
relancer Autonome ni redemarrer Apache.

```bat
Autonome\run.bat                 :: un seul passage de verification
Autonome\run.bat --surveiller    :: surveillance continue
Autonome\run.bat --force         :: regenere tous les QR codes
Autonome\run.bat --nettoyer      :: supprime les dossiers des patients supprimes
```

QR code : `C:\Users\local\cdn\patients\{id}\qrcode\{id}-qrcode.jpg`,
lien encode : `http://localhost:7777/patient/{id}`.
