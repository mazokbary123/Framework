"""
Autonome - Generation et verification des QR codes des patients.

A chaque execution :
  1. recupere la liste des patients depuis l'API du projet (Framework / Tomcat) ;
  2. pour chaque patient, verifie son QR code :
        C:\\Users\\local\\cdn\\patients\\{id}\\qrcode\\{id}-qrcode.jpg
     - absent                         -> genere
     - illisible ou mauvais lien      -> regenere
     - lisible et lien correct        -> OK
     Le lien encode est : http://localhost:7777/patient/{id}
  3. genere la page fiche du patient (cdn\\patients\\{id}\\index.html) et la regle
     .htaccess qui fait pointer http://localhost:7777/patient/{id} vers cette page ;
  4. signale les dossiers de patients qui n'existent plus dans l'API.

Usage :
    python qrcode_patients.py                 verification + generation si besoin
    python qrcode_patients.py --force         regenere tous les QR codes
    python qrcode_patients.py --nettoyer      supprime aussi les dossiers orphelins
    python qrcode_patients.py --surveiller    reste actif : QR code genere automatiquement
                                              pour chaque nouveau patient (toutes les 3 s)
    python qrcode_patients.py --help          toutes les options
"""

from __future__ import annotations

import argparse
import datetime as dt
import html
import json
import shutil
import socket
import sys
import time
import urllib.error
import urllib.request
from dataclasses import dataclass
from pathlib import Path

import cv2
import numpy as np
import qrcode
from qrcode.constants import ERROR_CORRECT_M

# ---------------------------------------------------------------------------
# Configuration par defaut (modifiable en ligne de commande)
# ---------------------------------------------------------------------------
API_URL = "http://localhost:8080/hello/api/patients"
CDN_DIR = Path(r"C:\Users\local\cdn")
# Port 7777 (le port 77 est bloque par Chrome/Edge : ERR_UNSAFE_PORT)
QR_LINK = "http://localhost:7777/patient/{id}"

# Port local reserve par le mode --surveiller pour empecher deux instances simultanees
PORT_VERROU = 47777

HTACCESS_DEBUT ="# --- Autonome QR patients (debut) ---"
HTACCESS_FIN = "# --- Autonome QR patients (fin) ---"
HTACCESS_REGLES = f"""{HTACCESS_DEBUT}
RewriteEngine On
RewriteBase /
RewriteRule ^patient/([0-9]+)/?$ patients/$1/index.html [L]
{HTACCESS_FIN}
"""


@dataclass
class Patient:
    id: int
    nom: str
    prenom: str
    date_naissance: dt.date | None
    sexe: str
    email: str | None

    @staticmethod
    def depuis_json(d: dict) -> "Patient":
        return Patient(
            id=int(d["id"]),
            nom=d.get("nom") or "",
            prenom=d.get("prenom") or "",
            date_naissance=_convertir_date(d.get("dateNaissance")),
            sexe=d.get("sexe") or "",
            email=d.get("email"),
        )


def _convertir_date(valeur) -> dt.date | None:
    """L'API (Jackson) renvoie java.util.Date en millisecondes ; on accepte aussi 'AAAA-MM-JJ'."""
    if valeur is None:
        return None
    if isinstance(valeur, (int, float)):
        # Minuit heure locale cote serveur -> conversion en heure locale
        return dt.datetime.fromtimestamp(valeur / 1000).date()
    try:
        return dt.date.fromisoformat(str(valeur)[:10])
    except ValueError:
        return None


# ---------------------------------------------------------------------------
# API
# ---------------------------------------------------------------------------
class ApiErreur(Exception):
    pass


def recuperer_patients(api_url: str) -> list[Patient]:
    try:
        with urllib.request.urlopen(api_url, timeout=15) as rep:
            donnees = json.loads(rep.read().decode("utf-8"))
    except urllib.error.URLError as e:
        raise ApiErreur(
            f"API injoignable ({api_url}) : {getattr(e, 'reason', e)}\n"
            "Demarrez d'abord l'application (run.bat a la racine du Sprint)."
        )
    except (json.JSONDecodeError, UnicodeDecodeError) as e:
        raise ApiErreur(f"reponse de l'API invalide (JSON attendu) : {e}")
    except OSError as e:  # timeout, connexion coupee...
        raise ApiErreur(f"API injoignable ({api_url}) : {e}")

    if not isinstance(donnees, list):
        raise ApiErreur("l'API doit renvoyer une liste de patients.")
    return [Patient.depuis_json(d) for d in donnees]


# ---------------------------------------------------------------------------
# QR code
# ---------------------------------------------------------------------------
def chemin_qrcode(cdn: Path, patient_id: int) -> Path:
    return cdn / "patients" / str(patient_id) / "qrcode" / f"{patient_id}-qrcode.jpg"


def generer_qrcode(lien: str, fichier: Path) -> None:
    qr = qrcode.QRCode(error_correction=ERROR_CORRECT_M, box_size=10, border=4)
    qr.add_data(lien)
    qr.make(fit=True)
    image = qr.make_image(fill_color="black", back_color="white").convert("RGB")
    fichier.parent.mkdir(parents=True, exist_ok=True)
    image.save(fichier, format="JPEG", quality=95)


_detecteur = cv2.QRCodeDetector()


def lire_qrcode(fichier: Path) -> str | None:
    """Decode le QR code d'une image. Renvoie le texte, ou None s'il est illisible."""
    try:
        octets = np.fromfile(str(fichier), dtype=np.uint8)
    except OSError:
        return None
    image = cv2.imdecode(octets, cv2.IMREAD_GRAYSCALE)
    if image is None:
        return None
    texte, points, _ = _detecteur.detectAndDecode(image)
    if not texte:
        # Seconde tentative apres binarisation (artefacts JPEG)
        _, binaire = cv2.threshold(image, 0, 255, cv2.THRESH_BINARY + cv2.THRESH_OTSU)
        texte, points, _ = _detecteur.detectAndDecode(binaire)
    return texte or None


def _empreinte(fichier: Path) -> tuple[int, int] | None:
    try:
        st = fichier.stat()
        return st.st_mtime_ns, st.st_size
    except OSError:
        return None


def verifier_patient(patient: Patient, cdn: Path, modele_lien: str, force: bool,
                     cache: dict[int, tuple] | None = None) -> tuple[str, str]:
    """Verifie (et corrige si besoin) le QR code d'un patient. Renvoie (statut, detail).

    `cache` (mode surveillance) : memorise l'empreinte des QR deja verifies pour ne pas
    les redecoder a chaque passage tant que le fichier n'a pas change.
    """
    lien = modele_lien.format(id=patient.id)
    fichier = chemin_qrcode(cdn, patient.id)

    if not force and cache is not None:
        emp = _empreinte(fichier)
        if emp is not None and cache.get(patient.id) == (emp, lien):
            return "OK", lien

    if force:
        raison = "regeneration forcee"
    elif not fichier.exists():
        raison = None
    else:
        contenu = lire_qrcode(fichier)
        if contenu == lien:
            if cache is not None:
                cache[patient.id] = (_empreinte(fichier), lien)
            return "OK", lien
        raison = "illisible" if contenu is None else f"lien incorrect ({contenu})"

    generer_qrcode(lien, fichier)

    # Controle apres generation
    if lire_qrcode(fichier) != lien:
        if cache is not None:
            cache.pop(patient.id, None)
        return "ERREUR", f"le QR code genere ne contient pas {lien}"
    if cache is not None:
        cache[patient.id] = (_empreinte(fichier), lien)
    if raison is None:
        return "CREE", lien
    return "REGENERE", f"{raison} -> {lien}"


# ---------------------------------------------------------------------------
# Page fiche + .htaccess (pour que le lien du QR code fonctionne sous Apache)
# ---------------------------------------------------------------------------
def generer_fiche(patient: Patient, cdn: Path) -> bool:
    """Ecrit la fiche HTML du patient. Renvoie True si elle a ete creee ou modifiee."""
    sexe = {"M": "Masculin", "F": "Féminin"}.get(patient.sexe, patient.sexe)
    naissance = patient.date_naissance.strftime("%d/%m/%Y") if patient.date_naissance else "-"
    e = html.escape
    page = f"""<!DOCTYPE html>
<html lang="fr">
<head>
<meta charset="UTF-8">
<meta name="viewport" content="width=device-width, initial-scale=1.0">
<title>Patient #{patient.id} - {e(patient.nom)} {e(patient.prenom)}</title>
<style>
  body {{ margin:0; font-family:system-ui,-apple-system,"Segoe UI",Roboto,sans-serif; background:#f4f6f9; color:#1f2933; }}
  .card {{ max-width:520px; margin:32px auto; background:#fff; border:1px solid #e5e7eb; border-radius:12px; padding:24px; }}
  h1 {{ margin:0 0 16px; font-size:1.4rem; }}
  dl {{ display:grid; grid-template-columns:160px 1fr; gap:10px; margin:0 0 20px; }}
  dt {{ color:#6b7280; }} dd {{ margin:0; font-weight:500; }}
  img {{ display:block; margin:0 auto; width:200px; height:200px; }}
</style>
</head>
<body>
<div class="card">
  <h1>Patient #{patient.id}</h1>
  <dl>
    <dt>Nom</dt><dd>{e(patient.nom)}</dd>
    <dt>Prénom</dt><dd>{e(patient.prenom)}</dd>
    <dt>Date de naissance</dt><dd>{naissance}</dd>
    <dt>Sexe</dt><dd>{e(sexe)}</dd>
    <dt>Email</dt><dd>{e(patient.email or "-")}</dd>
  </dl>
  <img src="/patients/{patient.id}/qrcode/{patient.id}-qrcode.jpg" alt="QR code du patient {patient.id}">
</div>
</body>
</html>
"""
    fichier = cdn / "patients" / str(patient.id) / "index.html"
    try:
        if fichier.read_text(encoding="utf-8") == page:
            return False
    except OSError:
        pass
    fichier.parent.mkdir(parents=True, exist_ok=True)
    fichier.write_text(page, encoding="utf-8")
    return True


def installer_htaccess(cdn: Path) -> str:
    """Ajoute la regle /patient/{id} -> patients/{id}/index.html sans ecraser un .htaccess existant."""
    fichier = cdn / ".htaccess"
    existant = fichier.read_text(encoding="utf-8") if fichier.exists() else ""
    if HTACCESS_DEBUT in existant:
        return "deja present"
    separateur = "" if not existant or existant.endswith("\n") else "\n"
    fichier.write_text(existant + separateur + HTACCESS_REGLES, encoding="utf-8")
    return "cree" if not existant else "regle ajoutee"


# ---------------------------------------------------------------------------
# Orphelins
# ---------------------------------------------------------------------------
def dossiers_orphelins(cdn: Path, ids: set[int]) -> list[Path]:
    racine = cdn / "patients"
    if not racine.is_dir():
        return []
    return sorted(
        d for d in racine.iterdir()
        if d.is_dir() and d.name.isdigit() and int(d.name) not in ids
    )


def verifier_droits_ecriture(cdn: Path) -> None:
    """Arrete le script avec un message clair si le dossier CDN n'est pas modifiable."""
    test = cdn / "patients" / ".test_ecriture"
    try:
        test.parent.mkdir(parents=True, exist_ok=True)
        test.write_text("ok", encoding="utf-8")
        test.unlink()
    except PermissionError:
        raise SystemExit(
            f"ERREUR : acces refuse en ecriture sur {cdn}.\n"
            "Donnez les droits de modification a votre compte, dans une invite de commandes\n"
            "lancee EN ADMINISTRATEUR :\n"
            f'    icacls "{cdn}" /grant "%USERDOMAIN%\\%USERNAME%:(OI)(CI)M"\n'
            "puis relancez run.bat."
        )


# ---------------------------------------------------------------------------
# Execution
# ---------------------------------------------------------------------------
def _horodatage() -> str:
    return dt.datetime.now().strftime("%H:%M:%S")


def passage(args, cdn: Path, cache: dict[int, tuple] | None, silencieux: bool) -> dict[str, int]:
    """Un passage complet : API -> verification/generation -> fiches -> .htaccess -> orphelins.

    silencieux=True (mode surveillance) : n'affiche que ce qui change.
    """
    patients = recuperer_patients(args.api)
    if not silencieux:
        print(f"{len(patients)} patient(s) recupere(s).\n")

    compteur: dict[str, int] = {}
    for p in sorted(patients, key=lambda x: x.id):
        try:
            statut, detail = verifier_patient(p, cdn, args.lien, args.force, cache)
            fiche_modifiee = generer_fiche(p, cdn)
        except Exception as ex:  # un patient en erreur ne bloque pas les autres
            statut, detail, fiche_modifiee = "ERREUR", str(ex), False
        compteur[statut] = compteur.get(statut, 0) + 1
        if not silencieux:
            print(f"  [{statut:<8}] #{p.id:<4} {p.nom} {p.prenom} : {detail}")
        elif statut != "OK":
            print(f"{_horodatage()} [{statut:<8}] #{p.id:<4} {p.nom} {p.prenom} : {detail}")
        elif fiche_modifiee:
            print(f"{_horodatage()} [FICHE   ] #{p.id:<4} {p.nom} {p.prenom} : fiche mise a jour")

    try:
        etat_htaccess = installer_htaccess(cdn)
    except OSError as ex:
        etat_htaccess = f"ERREUR ({ex})"
        compteur["ERREUR"] = compteur.get("ERREUR", 0) + 1
    if not silencieux or etat_htaccess != "deja present":
        print(f"\n.htaccess ({cdn / '.htaccess'}) : {etat_htaccess}")

    ids = {p.id for p in patients}
    for d in dossiers_orphelins(cdn, ids):
        if args.nettoyer:
            shutil.rmtree(d, ignore_errors=True)
            print(f"{_horodatage()} [SUPPRIME] {d} (patient absent de l'API)")
        elif not silencieux:
            print(f"  [ORPHELIN] {d}   (relancer avec --nettoyer pour supprimer)")
    if cache is not None:
        for pid in [k for k in cache if k not in ids]:
            del cache[pid]
    return compteur


def surveiller(args, cdn: Path) -> int:
    """Boucle infinie : un nouveau patient (ou une modification) a son QR code en quelques secondes."""
    # Verrou : une seule surveillance a la fois (le port local sert de verrou systeme)
    verrou = socket.socket(socket.AF_INET, socket.SOCK_STREAM)
    try:
        verrou.bind(("127.0.0.1", PORT_VERROU))
    except OSError:
        print("Une surveillance est deja en cours (autre fenetre) : rien a faire.")
        return 0

    print(f"Surveillance active : verification toutes les {args.intervalle} s (Ctrl+C pour arreter).\n")
    cache: dict[int, tuple] = {}
    api_ok = None
    premier = True
    while True:
        try:
            compteur = passage(args, cdn, cache, silencieux=not premier)
            if api_ok is False:
                print(f"{_horodatage()} API de nouveau disponible.")
            if premier:
                resume = ", ".join(f"{k}={v}" for k, v in sorted(compteur.items())) or "aucun patient"
                print(f"\nResume : {resume}\n\n{_horodatage()} En attente de nouveaux patients...")
                premier = False
            api_ok = True
            args.force = False  # --force ne s'applique qu'au premier passage
        except ApiErreur as ex:
            if api_ok is not False:  # n'affiche le message qu'une fois
                print(f"{_horodatage()} En attente de l'API : {ex}".splitlines()[0])
            api_ok = False
        except Exception as ex:
            print(f"{_horodatage()} ERREUR inattendue : {ex}")
        try:
            time.sleep(args.intervalle)
        except KeyboardInterrupt:
            print("\nSurveillance arretee.")
            return 0


def main() -> int:
    parser = argparse.ArgumentParser(description="Genere et verifie les QR codes des patients.")
    parser.add_argument("--api", default=API_URL, help=f"URL de l'API (defaut : {API_URL})")
    parser.add_argument("--cdn", default=str(CDN_DIR), help=f"Dossier CDN (defaut : {CDN_DIR})")
    parser.add_argument("--lien", default=QR_LINK, help=f"Modele du lien encode (defaut : {QR_LINK})")
    parser.add_argument("--force", action="store_true", help="Regenere tous les QR codes")
    parser.add_argument("--nettoyer", action="store_true",
                        help="Supprime les dossiers de patients absents de l'API")
    parser.add_argument("--surveiller", action="store_true",
                        help="Reste actif et genere automatiquement le QR code des nouveaux patients")
    parser.add_argument("--intervalle", type=float, default=3.0,
                        help="Mode surveillance : secondes entre deux verifications (defaut : 3)")
    args = parser.parse_args()

    # Evite un plantage sur les accents si la console n'est pas en UTF-8
    for flux in (sys.stdout, sys.stderr):
        if hasattr(flux, "reconfigure"):
            flux.reconfigure(errors="replace", line_buffering=True)

    cdn = Path(args.cdn)
    print(f"API : {args.api}")
    print(f"CDN : {cdn}")
    print(f"Lien: {args.lien}")
    print()

    verifier_droits_ecriture(cdn)

    if args.surveiller:
        try:
            return surveiller(args, cdn)
        except KeyboardInterrupt:
            print("\nSurveillance arretee.")
            return 0

    try:
        compteur = passage(args, cdn, cache=None, silencieux=False)
    except ApiErreur as ex:
        print(f"ERREUR : {ex}")
        return 1
    resume = ", ".join(f"{k}={v}" for k, v in sorted(compteur.items())) or "aucun patient"
    print(f"\nResume : {resume}")
    return 1 if compteur.get("ERREUR") else 0


if __name__ == "__main__":
    sys.exit(main())
