# -*- coding: utf-8 -*-
"""
全仓架构与边界门禁检查

检查项目：
  1. engine-internal         调用 engine/scripts/check_architecture.py
  2. engine-no-harness-echo  engine/quillforge/src 下不得导入 harness 或引用 ECHO 专有符号
  3. echo-no-quillforge      projects/echo 下文本文件不得出现 quillforge（忽略大小写）
  4. shell-lf-eol            scripts/*.sh 必须使用 LF 换行（不含 CRLF）
  5. env-example-hygiene     .env.example 类模板文件不得包含真实密钥值
  6. tracked-secrets-guard   Git 跟踪文件中不得出现 .env*（排除 .example）或运行期产物

用法：
    python scripts/check_architecture.py

退出码：
    0 — 全部通过
    1 — 存在违规
"""

from __future__ import annotations

import re
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
ENGINE_DIR = ROOT / "engine"
ENGINE_SRC = ENGINE_DIR / "quillforge" / "src"
ENGINE_ARCH_SCRIPT = ENGINE_DIR / "scripts" / "check_architecture.py"
ECHO_DIR = ROOT / "projects" / "echo"
SCRIPTS_DIR = ROOT / "scripts"

SKIP_DIRS = {
    ".git",
    ".venv",
    "venv",
    "node_modules",
    "dist",
    "dist-server",
    ".run",
    "__pycache__",
    ".pytest_cache",
    ".ruff_cache",
    ".mypy_cache",
}

FORBIDDEN_ENGINE_IMPORT_RE = re.compile(
    r"^\s*(?:from\s+harness(?:\.|\s+import)|import\s+harness\b)",
    re.MULTILINE,
)
FORBIDDEN_ENGINE_TOKEN_RE = re.compile(
    r"\b(?:echo_host|echo_launcher|minigame_generator|debate_generator|echo_beats)\b",
    re.IGNORECASE,
)
SECRET_ASSIGNMENT_RE = re.compile(
    r"^\s*([A-Z0-9_]*(?:API_KEY|TOKEN|SECRET|PASSWORD))\s*=\s*(.*)$"
)
INTERPOLATION_RE = re.compile(r"^\$\{[A-Za-z0-9_]+\}$")

ENV_EXAMPLE_FILES = [
    ROOT / ".env.example",
    ENGINE_DIR / ".env.example",
    ECHO_DIR / ".env.example",
    ECHO_DIR / "apps" / "echo" / "config" / "gewuzaojing.env.example",
]

TRACKED_FORBIDDEN_PREFIXES = (
    "var/",
    "var-smoke/",
    "projects/echo/.run/",
    "uploads/",
    "generated_images/",
    "generated_audio/",
)

violations: list[str] = []


def _rel(path: Path) -> str:
    try:
        return path.relative_to(ROOT).as_posix()
    except ValueError:
        return str(path)


def check_engine_internal() -> None:
    if not ENGINE_ARCH_SCRIPT.is_file():
        violations.append(f"[engine-internal] 缺少引擎检查脚本: {_rel(ENGINE_ARCH_SCRIPT)}")
        return
    proc = subprocess.run(
        [sys.executable, str(ENGINE_ARCH_SCRIPT)],
        cwd=str(ENGINE_DIR),
        capture_output=True,
        text=True,
        encoding="utf-8",
        errors="replace",
    )
    if proc.returncode != 0:
        detail = (proc.stdout + "\n" + proc.stderr).strip()
        violations.append(f"[engine-internal] 引擎内部架构检查失败 (code {proc.returncode}):\n{detail}")


def check_engine_no_harness_or_echo() -> None:
    if not ENGINE_SRC.is_dir():
        violations.append(f"[engine-no-harness-echo] 目录不存在: {_rel(ENGINE_SRC)}")
        return
    for py_file in sorted(ENGINE_SRC.rglob("*.py")):
        if any(part in SKIP_DIRS for part in py_file.parts):
            continue
        text = py_file.read_text(encoding="utf-8", errors="replace")
        if FORBIDDEN_ENGINE_IMPORT_RE.search(text):
            violations.append(f"[engine-no-harness-echo] {_rel(py_file)}: 不得导入 harness")
        match = FORBIDDEN_ENGINE_TOKEN_RE.search(text)
        if match:
            violations.append(
                f"[engine-no-harness-echo] {_rel(py_file)}: 出现 ECHO 专有符号 '{match.group(0)}'"
            )


def _iter_text_files(base_dir: Path):
    for path in sorted(base_dir.rglob("*")):
        if not path.is_file():
            continue
        rel_parts = path.relative_to(base_dir).parts
        if any(part in SKIP_DIRS for part in rel_parts):
            continue
        yield path


def check_echo_no_quillforge() -> None:
    if not ECHO_DIR.is_dir():
        violations.append(f"[echo-no-quillforge] 目录不存在: {_rel(ECHO_DIR)}")
        return
    for path in _iter_text_files(ECHO_DIR):
        raw = path.read_bytes()
        if b"\x00" in raw:
            continue
        text = raw.decode("utf-8", errors="ignore")
        if "quillforge" in text.lower():
            violations.append(f"[echo-no-quillforge] {_rel(path)}: 不得包含 quillforge 字样")


def check_shell_lf_eol() -> None:
    if not SCRIPTS_DIR.is_dir():
        return
    for sh_file in sorted(SCRIPTS_DIR.glob("*.sh")):
        raw = sh_file.read_bytes()
        if b"\r\n" in raw:
            violations.append(f"[shell-lf-eol] {_rel(sh_file)}: 检测到 CRLF，请转换为 LF")


def check_env_example_hygiene() -> None:
    for env_file in ENV_EXAMPLE_FILES:
        if not env_file.is_file():
            continue
        for lineno, line in enumerate(env_file.read_text(encoding="utf-8").splitlines(), start=1):
            stripped = line.strip()
            if not stripped or stripped.startswith("#"):
                continue
            match = SECRET_ASSIGNMENT_RE.match(line)
            if not match:
                continue
            key, raw_value = match.group(1), match.group(2).strip()
            if (raw_value.startswith('"') and raw_value.endswith('"')) or (
                raw_value.startswith("'") and raw_value.endswith("'")
            ):
                raw_value = raw_value[1:-1].strip()
            if not raw_value:
                continue
            if raw_value.startswith("replace-with-"):
                continue
            if INTERPOLATION_RE.match(raw_value):
                continue
            violations.append(
                f"[env-example-hygiene] {_rel(env_file)}:{lineno}: {key} 包含疑似真实密钥值"
            )


def check_tracked_secrets_guard() -> None:
    if not (ROOT / ".git").exists():
        return
    proc = subprocess.run(
        ["git", "-c", "core.quotepath=false", "ls-files"],
        cwd=str(ROOT),
        capture_output=True,
        text=True,
        encoding="utf-8",
        errors="replace",
    )
    if proc.returncode != 0:
        violations.append(f"[tracked-secrets-guard] git ls-files 失败: {proc.stderr.strip()}")
        return
    for rel_path in proc.stdout.splitlines():
        normalized = rel_path.strip().replace("\\", "/")
        if not normalized:
            continue
        name = Path(normalized).name
        if (name == ".env" or name == ".env.local" or (name.startswith(".env.") and name.endswith(".local"))):
            violations.append(f"[tracked-secrets-guard] {normalized}: 私密环境文件不得纳入版本管理")
        if normalized.startswith(TRACKED_FORBIDDEN_PREFIXES):
            violations.append(f"[tracked-secrets-guard] {normalized}: 运行期产物不得纳入版本管理")


def main() -> int:
    print("=== QuillForge-Echo 全仓架构与边界门禁 ===\n")

    check_engine_internal()
    check_engine_no_harness_or_echo()
    check_echo_no_quillforge()
    check_shell_lf_eol()
    check_env_example_hygiene()
    check_tracked_secrets_guard()

    if violations:
        print(f"[FAIL] 发现 {len(violations)} 处违规:\n")
        for item in violations:
            print(f"  {item}")
        print()
        return 1

    print("[PASS] 全部通过 (6 项检查)")
    print("  [engine-internal]        引擎内部架构约束通过")
    print("  [engine-no-harness-echo] 引擎核心未引用 harness 或 ECHO 专有符号")
    print("  [echo-no-quillforge]     ECHO 目录不含 quillforge 字样")
    print("  [shell-lf-eol]           scripts/*.sh 均为 LF 换行")
    print("  [env-example-hygiene]    环境变量模板无疑似真实密钥")
    print("  [tracked-secrets-guard]  版本库未跟踪 .env 或运行期产物")
    return 0


if __name__ == "__main__":
    sys.exit(main())
