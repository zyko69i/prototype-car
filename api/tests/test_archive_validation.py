import io
import json
import zipfile

import pytest
from fastapi import HTTPException

from api.main import validate_archive


def make_zip(entries):
    stream = io.BytesIO()
    with zipfile.ZipFile(stream, "w", zipfile.ZIP_DEFLATED) as archive:
        for name, value in entries:
            archive.writestr(name, value)
    return stream.getvalue()


def test_accepts_complete_backup_manifest():
    data = make_zip([
        ("manifest.json", json.dumps({"format_version": 1, "files": []})),
        ("database/vehicles.json", "[]"),
    ])
    assert validate_archive(data)["format_version"] == 1


def test_rejects_missing_manifest():
    with pytest.raises(HTTPException) as error:
        validate_archive(make_zip([("database/vehicles.json", "[]")]))
    assert error.value.status_code == 422


def test_rejects_path_traversal():
    data = make_zip([
        ("manifest.json", json.dumps({"format_version": 1})),
        ("../outside.txt", "not allowed"),
    ])
    with pytest.raises(HTTPException) as error:
        validate_archive(data)
    assert error.value.status_code == 422


def test_rejects_invalid_zip():
    with pytest.raises(HTTPException) as error:
        validate_archive(b"not a zip")
    assert error.value.status_code == 422
