"""
Compte de démonstration : demo@smartagri.com / Demo1234!

Créé au démarrage avec quatre parcelles géolocalisées, sauf si DEMO_ACCOUNT=false.
Peut aussi être lancé seul : python seed.py
"""
import os

from auth import hash_password
from database import SessionLocal
from models import Parcelle, User

DEMO_EMAIL = "demo@smartagri.com"
DEMO_PASSWORD = "Demo1234!"

PARCELLES_DEMO = [
    # nom, surface (ha), sol, culture, ville, district, latitude, longitude
    ("Kossi Nord",       2.4, "limoneux",    "mais",     "Bouaké",  "vallee", 7.74, -5.07),
    ("Bas-fond Sud",     1.8, "argileux",    "riz",      "Bouaké",  "vallee", 7.62, -4.98),
    ("Plateau Est",      2.9, "lateritique", "anacarde", "Bouaké",  "vallee", 7.70, -4.90),
    ("Champ de Toumodi", 3.1, "sableux",     "igname",   "Toumodi", "lacs",   6.55, -5.02),
]


def demo_active() -> bool:
    return os.getenv("DEMO_ACCOUNT", "true").lower() not in ("0", "false", "non", "no")


def seed_demo() -> None:
    if not demo_active():
        return
    db = SessionLocal()
    try:
        demo = db.query(User).filter(User.email == DEMO_EMAIL).first()
        if not demo:
            demo = User(
                firstname="Joseph",
                lastname="Kouassi",
                email=DEMO_EMAIL,
                phone="+225 07 00 00 00 00",
                role="agriculteur",
                hashed_pwd=hash_password(DEMO_PASSWORD),
            )
            db.add(demo)
            db.commit()
            db.refresh(demo)
            print(f"Compte de démonstration créé : {DEMO_EMAIL} / {DEMO_PASSWORD}")
        if not db.query(Parcelle).filter(Parcelle.user_id == demo.id).first():
            for nom, ha, sol, culture, ville, region, lat, lon in PARCELLES_DEMO:
                db.add(Parcelle(user_id=demo.id, nom=nom, superficie=ha, type_sol=sol, culture=culture,
                                ville=ville, region=region, latitude=lat, longitude=lon))
            db.commit()
    finally:
        db.close()


if __name__ == "__main__":
    from db_setup import upgrade_database
    upgrade_database()
    seed_demo()
