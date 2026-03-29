import firebase_admin
from firebase_admin import credentials, firestore
from app.config import get_settings

_db = None


def get_firestore_db() -> firestore.Client:
    global _db
    if _db is not None:
        return _db

    settings = get_settings()
    if not firebase_admin._apps:
        if settings.firebase_credentials_path and __import__("os").path.exists(
            settings.firebase_credentials_path
        ):
            cred = credentials.Certificate(settings.firebase_credentials_path)
            firebase_admin.initialize_app(cred)
        else:
            firebase_admin.initialize_app()

    _db = firestore.client()
    return _db
