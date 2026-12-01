from __future__ import annotations

import hashlib
import hmac
import io
import json
import os
import re
import uuid
import zipfile
from contextlib import asynccontextmanager
from pathlib import PurePosixPath
from typing import Any

from fastapi import Depends, FastAPI, File, Header, HTTPException, UploadFile
from fastapi.responses import Response
from psycopg.rows import dict_row
from psycopg.types.json import Jsonb
from psycopg_pool import ConnectionPool

DATABASE_URL = os.environ.get("DATABASE_URL", "")
APP_API_TOKEN = os.environ.get("APP_API_TOKEN", "")
MAX_ARCHIVE_BYTES = 100 * 1024 * 1024
pool: ConnectionPool | None = None


@asynccontextmanager
async def lifespan(_: FastAPI):
    global pool
    if not DATABASE_URL:
        raise RuntimeError("DATABASE_URL is required")
    if not APP_API_TOKEN:
        raise RuntimeError("APP_API_TOKEN is required")
    pool = ConnectionPool(DATABASE_URL, min_size=1, max_size=4, kwargs={"row_factory": dict_row})
    with pool.connection() as conn:
        conn.execute((__import__("pathlib").Path(__file__).parent / "schema.sql").read_text())
    yield
    pool.close()


app = FastAPI(
    title="Magasin Pièces Auto — Cloud Backup API",
    version="1.0.0",
    description="Point de sauvegarde distant. Les opérations métier restent locales sur l’iPhone.",
    lifespan=lifespan,
)


def require_token(authorization: str | None = Header(default=None)) -> None:
    if not APP_API_TOKEN or not authorization:
        raise HTTPException(status_code=401, detail="Authentification requise")
    scheme, _, supplied = authorization.partition(" ")
    if scheme.lower() != "bearer" or not hmac.compare_digest(supplied, APP_API_TOKEN):
        raise HTTPException(status_code=401, detail="Jeton invalide")


def db_pool() -> ConnectionPool:
    if pool is None:
        raise HTTPException(status_code=503, detail="Base de données indisponible")
    return pool


def validate_archive(data: bytes) -> dict[str, Any]:
    try:
        with zipfile.ZipFile(io.BytesIO(data)) as archive:
            bad_member = archive.testzip()
            if bad_member:
                raise HTTPException(status_code=422, detail=f"Archive corrompue : {bad_member}")
            names = archive.namelist()
            if "manifest.json" not in names:
                raise HTTPException(status_code=422, detail="manifest.json absent")
            for name in names:
                path = PurePosixPath(name)
                if path.is_absolute() or ".." in path.parts or re.match(r"^[A-Za-z]:", name):
                    raise HTTPException(status_code=422, detail="Chemin interdit dans l’archive")
            raw = archive.read("manifest.json")
            manifest = json.loads(raw.decode("utf-8"))
            if not isinstance(manifest, dict):
                raise ValueError("manifest must be an object")
            return manifest
    except HTTPException:
        raise
    except (zipfile.BadZipFile, UnicodeDecodeError, json.JSONDecodeError, ValueError) as exc:
        raise HTTPException(status_code=422, detail="Archive ZIP ou manifest invalide") from exc


@app.get("/health")
def health(db: ConnectionPool = Depends(db_pool)):
    try:
        with db.connection() as conn:
            conn.execute("SELECT 1")
        return {"status": "ok", "service": "magasin-pieces-auto-backup"}
    except Exception as exc:
        raise HTTPException(status_code=503, detail="Database unavailable") from exc


@app.post("/api/v1/backups", status_code=201, dependencies=[Depends(require_token)])
async def upload_backup(file: UploadFile = File(...), db: ConnectionPool = Depends(db_pool)):
    filename = PurePosixPath(file.filename or "backup.zip").name
    if not filename.lower().endswith(".zip"):
        raise HTTPException(status_code=415, detail="Seules les archives .zip sont acceptées")
    data = await file.read(MAX_ARCHIVE_BYTES + 1)
    if len(data) > MAX_ARCHIVE_BYTES:
        raise HTTPException(status_code=413, detail="Archive limitée à 100 Mo")
    if not data:
        raise HTTPException(status_code=400, detail="Archive vide")
    manifest = validate_archive(data)
    checksum = hashlib.sha256(data).hexdigest()
    backup_id = uuid.uuid4()
    with db.connection() as conn:
        conn.execute(
            """INSERT INTO cloud_backups
               (id, filename, content_type, size_bytes, sha256, manifest, payload)
               VALUES (%s, %s, 'application/zip', %s, %s, %s, %s)""",
            (backup_id, filename, len(data), checksum, Jsonb(manifest), data),
        )
    return {
        "id": str(backup_id),
        "filename": filename,
        "size_bytes": len(data),
        "sha256": checksum,
        "created": True,
    }


@app.get("/api/v1/backups", dependencies=[Depends(require_token)])
def list_backups(db: ConnectionPool = Depends(db_pool)):
    with db.connection() as conn:
        rows = conn.execute(
            """SELECT id, filename, size_bytes, sha256, manifest, created_at
               FROM cloud_backups ORDER BY created_at DESC LIMIT 100"""
        ).fetchall()
    return [
        {
            "id": str(row["id"]),
            "filename": row["filename"],
            "size_bytes": row["size_bytes"],
            "sha256": row["sha256"],
            "manifest": row["manifest"],
            "created_at": row["created_at"].isoformat(),
        }
        for row in rows
    ]


@app.get("/api/v1/backups/{backup_id}/download", dependencies=[Depends(require_token)])
def download_backup(backup_id: uuid.UUID, db: ConnectionPool = Depends(db_pool)):
    with db.connection() as conn:
        row = conn.execute(
            "SELECT filename, payload, sha256 FROM cloud_backups WHERE id = %s",
            (backup_id,),
        ).fetchone()
    if row is None:
        raise HTTPException(status_code=404, detail="Sauvegarde introuvable")
    actual = hashlib.sha256(row["payload"]).hexdigest()
    if not hmac.compare_digest(actual, row["sha256"]):
        raise HTTPException(status_code=500, detail="Contrôle d’intégrité échoué")
    safe_name = re.sub(r"[^A-Za-z0-9._-]", "_", row["filename"])
    return Response(
        content=bytes(row["payload"]),
        media_type="application/zip",
        headers={"Content-Disposition": f'attachment; filename="{safe_name}"',
                 "X-Checksum-SHA256": actual},
    )
