"""Academy Repo Tools - OpenAPI tool server for Open WebUI.

Exposes read/write/edit/search operations over the academy-framework
repository so Open WebUI models can inspect and modify code through
the chat UI. All paths are confined to REPO_ROOT.
"""

import os
import re
from pathlib import Path

from fastapi import FastAPI, HTTPException, Query
from pydantic import BaseModel

REPO_ROOT = Path(
    os.environ.get("REPO_ROOT", "/workspace/academy-framework")
).resolve()

app = FastAPI(
    title="Academy Repo Tools",
    version="0.1.0",
    description=(
        "File tools for the academy-framework repository. All paths "
        "are relative to the repository root."
    ),
)


def resolve(path: str) -> Path:
    """Resolve a repo-relative path, rejecting traversal outside root."""
    candidate = (REPO_ROOT / path.lstrip("/\\")).resolve()
    if candidate != REPO_ROOT and REPO_ROOT not in candidate.parents:
        raise HTTPException(403, "path escapes the repository root")
    return candidate


def is_probably_binary(path: Path) -> bool:
    try:
        chunk = path.read_bytes()[:8192]
    except OSError:
        return True
    return b"\x00" in chunk


SKIP_DIRS = {".git", "node_modules", "__pycache__", ".venv", "site"}
MAX_SEARCH_RESULTS = 100


@app.get("/", tags=["meta"])
def service_info():
    return {
        "service": "academy-repo-tools",
        "repo_root": str(REPO_ROOT),
        "exists": REPO_ROOT.is_dir(),
    }


@app.get("/repo_list_directory", operation_id="repo_list_directory")
def repo_list_directory(
    path: str = Query(".", description="Directory path relative to repo root"),
):
    """List files and directories at a path inside the repository.

    Returns entries with name, type (file/dir), and size in bytes.
    """
    target = resolve(path)
    if not target.is_dir():
        raise HTTPException(404, f"not a directory: {path}")

    entries = []
    for child in sorted(target.iterdir(), key=lambda p: (not p.is_dir(), p.name.lower())):
        try:
            entries.append({
                "name": child.name,
                "type": "dir" if child.is_dir() else "file",
                "size": child.stat().st_size if child.is_file() else None,
            })
        except OSError:
            continue
    return {"path": path, "entries": entries}


@app.get("/repo_read_file", operation_id="repo_read_file")
def repo_read_file(
    path: str = Query(..., description="File path relative to repo root"),
    offset: int = Query(0, ge=0, description="First line to return (0-based)"),
    limit: int = Query(2000, ge=1, le=10000, description="Max lines to return"),
):
    """Read a text file from the repository.

    Returns lines with 1-based line numbers. Use offset/limit to page
    through large files.
    """
    target = resolve(path)
    if not target.is_file():
        raise HTTPException(404, f"not a file: {path}")
    if is_probably_binary(target):
        raise HTTPException(415, f"binary file: {path}")

    lines = target.read_text(encoding="utf-8", errors="replace").splitlines()
    total = len(lines)
    window = lines[offset:offset + limit]
    numbered = [f"{offset + i + 1}\t{line}" for i, line in enumerate(window)]

    return {
        "path": path,
        "total_lines": total,
        "offset": offset,
        "returned": len(window),
        "content": "\n".join(numbered),
    }


class WriteFileBody(BaseModel):
    path: str
    content: str


@app.post("/repo_write_file", operation_id="repo_write_file")
def repo_write_file(body: WriteFileBody):
    """Create or overwrite a text file in the repository.

    Parent directories are created automatically. Use for new files
    or full-file rewrites; prefer repo_edit_file for small changes.
    """
    target = resolve(body.path)
    if target.is_dir():
        raise HTTPException(400, f"path is a directory: {body.path}")

    target.parent.mkdir(parents=True, exist_ok=True)
    target.write_text(body.content, encoding="utf-8")
    return {"path": body.path, "bytes_written": len(body.content.encode("utf-8"))}


class EditFileBody(BaseModel):
    path: str
    old_string: str
    new_string: str
    replace_all: bool = False


@app.post("/repo_edit_file", operation_id="repo_edit_file")
def repo_edit_file(body: EditFileBody):
    """Replace an exact string in a repository file.

    old_string must match the file contents exactly, including
    whitespace. If it occurs more than once, the call fails unless
    replace_all is true or old_string is made more specific.
    """
    target = resolve(body.path)
    if not target.is_file():
        raise HTTPException(404, f"not a file: {body.path}")

    text = target.read_text(encoding="utf-8", errors="replace")
    count = text.count(body.old_string)

    if count == 0:
        raise HTTPException(404, "old_string not found in file")
    if count > 1 and not body.replace_all:
        raise HTTPException(
            409,
            f"old_string occurs {count} times; provide more context "
            "or set replace_all=true",
        )

    new_text = text.replace(body.old_string, body.new_string)
    target.write_text(new_text, encoding="utf-8")
    return {
        "path": body.path,
        "replacements": count if body.replace_all else 1,
    }


@app.get("/repo_search_files", operation_id="repo_search_files")
def repo_search_files(
    query: str = Query(..., description="Substring to search for"),
    path: str = Query(".", description="Directory to search, relative to repo root"),
    case_sensitive: bool = Query(False),
):
    """Search file contents in the repository for a substring.

    Returns matching lines with file path, line number, and a short
    snippet. Skips .git, node_modules, and binary files.
    """
    root = resolve(path)
    if not root.is_dir():
        raise HTTPException(404, f"not a directory: {path}")

    needle = query if case_sensitive else query.lower()
    flags = 0 if case_sensitive else re.IGNORECASE
    rx = re.compile(re.escape(needle), flags)

    results = []
    truncated = False
    for dirpath, dirnames, filenames in os.walk(root):
        dirnames[:] = [d for d in dirnames if d not in SKIP_DIRS]
        for name in filenames:
            if len(results) >= MAX_SEARCH_RESULTS:
                truncated = True
                break
            file_path = Path(dirpath) / name
            try:
                if file_path.stat().st_size > 2_000_000 or is_probably_binary(file_path):
                    continue
                rel = file_path.relative_to(REPO_ROOT).as_posix()
                for i, line in enumerate(
                    file_path.read_text(encoding="utf-8", errors="replace").splitlines(),
                    start=1,
                ):
                    if rx.search(line):
                        results.append({
                            "file": rel,
                            "line": i,
                            "snippet": line.strip()[:200],
                        })
                        if len(results) >= MAX_SEARCH_RESULTS:
                            truncated = True
                            break
            except OSError:
                continue
        if truncated:
            break

    return {
        "query": query,
        "path": path,
        "match_count": len(results),
        "truncated": truncated,
        "matches": results,
    }
