#!/usr/bin/env python3
"""Загружает проект в GitHub, запускает workflow сборки и скачивает APK/EXE.

Использование:
  export GITHUB_TOKEN=ghp_...
  export GITHUB_REPO=username/offline-board
  python3 tools/github_build.py

Переменные:
  GITHUB_TOKEN   — personal access token со скоупами repo + workflow
  GITHUB_REPO    — owner/repo
  CREATE_REPO=1  — создать пустой репозиторий автоматически
  WORKFLOW_FILE  — имя workflow (по умолчанию build.yml)
  BRANCH         — ветка для push (по умолчанию main)
"""
import json
import os
import shutil
import subprocess
import sys
import time
import urllib.error
import urllib.request
import zipfile
from pathlib import Path

API = "https://api.github.com"
TOKEN = os.environ.get("GITHUB_TOKEN", "").strip()
REPO = os.environ.get("GITHUB_REPO", "").strip()
WORKFLOW = os.environ.get("WORKFLOW_FILE", "build.yml")
BRANCH = os.environ.get("BRANCH", "main")
CREATE_REPO = os.environ.get("CREATE_REPO", "0") == "1"
ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT.parent / "artifacts"


def die(msg):
    print(f"ОШИБКА: {msg}", file=sys.stderr)
    sys.exit(1)


class _StripAuthOnRedirect(urllib.request.HTTPRedirectHandler):
    """GitHub отдаёт артефакт редиректом на Azure Blob.

    Подписанный URL Azure не принимает заголовок Authorization, поэтому при
    переходе на другой хост его нужно убрать (иначе 401).
    """

    def redirect_request(self, req, fp, code, msg, headers, newurl):
        new = super().redirect_request(req, fp, code, msg, headers, newurl)
        if new is not None:
            new.remove_header("Authorization")
        return new


def api(path, method="GET", payload=None, allow_404=False):
    data = json.dumps(payload).encode() if payload is not None else None
    req = urllib.request.Request(
        f"{API}{path}",
        data=data,
        method=method,
        headers={
            "Authorization": f"Bearer {TOKEN}",
            "Accept": "application/vnd.github+json",
            "X-GitHub-Api-Version": "2022-11-28",
            "User-Agent": "offline-board-build",
        },
    )
    try:
        with urllib.request.urlopen(req, timeout=60) as resp:
            body = resp.read().decode("utf-8")
            return json.loads(body) if body else {}
    except urllib.error.HTTPError as e:
        detail = e.read().decode()[:400]
        if e.code == 404 and allow_404:
            return None
        die(f"GitHub API {method} {path}: HTTP {e.code}: {detail}")


def redact(text):
    return text.replace(TOKEN, "<token>") if TOKEN else text


def run(cmd, cwd=None, check=True):
    safe = ["<remote>" if "x-access-token" in c else redact(c) for c in cmd]
    print("$", " ".join(safe))
    return subprocess.run(cmd, cwd=cwd, check=check, text=True, capture_output=True)


def main():
    if not TOKEN:
        die("Не задан GITHUB_TOKEN")
    if not REPO or "/" not in REPO:
        die("Не задан GITHUB_REPO в формате owner/repo")

    user = api("/user")
    print(f"Авторизован как: {user.get('login')}")

    repo_info = api(f"/repos/{REPO}", allow_404=True)
    if repo_info is None:
        if not CREATE_REPO:
            die("Репозиторий не найден. Создайте его на github.com/new или задайте CREATE_REPO=1")
        api("/user/repos", method="POST", payload={
            "name": REPO.split("/", 1)[1],
            "private": False,
            "description": "Offline Board — офлайн-доска для Android и Windows",
            "auto_init": False,
        })
        print(f"Репозиторий {REPO} создан")
        repo_info = {}

    branch = repo_info.get("default_branch") or BRANCH
    print(f"Ветка: {branch}")

    if not (ROOT / ".git").exists():
        run(["git", "init", "-b", branch], cwd=ROOT)
    run(["git", "config", "user.name", "Offline Board Builder"], cwd=ROOT)
    run(["git", "config", "user.email", "build@local"], cwd=ROOT)
    run(["git", "add", "-A"], cwd=ROOT)
    status = subprocess.run(["git", "status", "--porcelain"], cwd=ROOT, capture_output=True, text=True).stdout
    if status.strip():
        run(["git", "commit", "-m", "Offline Board build"], cwd=ROOT)

    remote = f"https://x-access-token:{TOKEN}@github.com/{REPO}.git"
    remotes = subprocess.run(["git", "remote"], cwd=ROOT, capture_output=True, text=True).stdout.split()
    if "origin" in remotes:
        run(["git", "remote", "set-url", "origin", remote], cwd=ROOT)
    else:
        run(["git", "remote", "add", "origin", remote], cwd=ROOT)
    push = run(["git", "push", "-f", "origin", f"HEAD:{branch}"], cwd=ROOT, check=False)
    clean_remote = f"https://github.com/{REPO}.git"
    if push.returncode != 0:
        run(["git", "remote", "set-url", "origin", clean_remote], cwd=ROOT, check=False)
        die(f"git push failed: {redact(push.stderr[-400:])}")
    # Не оставляем токен в .git/config после сборки.
    run(["git", "remote", "set-url", "origin", clean_remote], cwd=ROOT, check=False)
    print("Код загружен")

    dispatched = False
    for attempt in range(12):
        try:
            api(f"/repos/{REPO}/actions/workflows/{WORKFLOW}/dispatches",
                method="POST", payload={"ref": branch})
            dispatched = True
            break
        except SystemExit:
            if attempt == 11:
                die("Не удалось запустить workflow. Убедитесь, что .github/workflows/build.yml есть в ветке " + branch)
            time.sleep(5)
    if not dispatched:
        die("Не удалось запустить workflow")
    print("Workflow запущен")
    time.sleep(8)

    run_id = None
    for _ in range(60):
        runs = api(f"/repos/{REPO}/actions/runs?event=workflow_dispatch&per_page=10")
        for r in runs.get("workflow_runs", []):
            if r.get("head_branch") == branch:
                run_id = r["id"]
                break
        if run_id:
            break
        time.sleep(5)
    if not run_id:
        die("Не удалось найти запуск workflow")

    print(f"Run #{run_id}: ожидание завершения…")
    last = ""
    for _ in range(240):
        info = api(f"/repos/{REPO}/actions/runs/{run_id}")
        status = info.get("status")
        conclusion = info.get("conclusion")
        if status != last:
            print(f"  статус: {status} {conclusion or ''}")
            last = status
        if status == "completed":
            if conclusion != "success":
                die(f"Сборка завершилась с результатом {conclusion}")
            break
        time.sleep(10)
    else:
        die("Таймаут ожидания сборки")

    OUT.mkdir(parents=True, exist_ok=True)
    artifacts = api(f"/repos/{REPO}/actions/runs/{run_id}/artifacts").get("artifacts", [])
    if not artifacts:
        die("Артефакты не найдены")
    for a in artifacts:
        name = a["name"]
        req = urllib.request.Request(
            a["archive_download_url"],
            headers={"Authorization": f"Bearer {TOKEN}", "User-Agent": "offline-board-build"},
        )
        target_dir = OUT / name
        target_dir.mkdir(parents=True, exist_ok=True)
        zip_path = target_dir / f"{name}.zip"
        opener = urllib.request.build_opener(_StripAuthOnRedirect)
        with opener.open(req, timeout=300) as resp, open(zip_path, "wb") as f:
            shutil.copyfileobj(resp, f)
        with zipfile.ZipFile(zip_path) as z:
            z.extractall(target_dir)
        print(f"Артефакт: {target_dir}")

    print("\nГотово. Файлы в:", OUT.resolve())
    for p in sorted(OUT.rglob("*")):
        if p.is_file() and p.suffix in (".apk", ".exe", ".zip"):
            print("  ", p)


if __name__ == "__main__":
    main()
