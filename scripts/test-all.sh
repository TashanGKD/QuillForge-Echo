#!/bin/sh
# 一键跑全部测试与门禁套件（保留子命令真实退出码，避免管道吞掉失败）。
#
#   sh scripts/test-all.sh
#
# 依赖：仓库根 .venv（引擎依赖 + pytest）、node 24。
# ECHO 的 app 级测试需要 projects/echo/apps/echo/node_modules（含 tsx），
# 缺失时该段报 SKIP 而不是假装通过。

COMMON_SH_PATH="$0"
. "$(dirname "$0")/_common.sh"

PYTHON=$(pick_python)
if command -v node >/dev/null 2>&1; then
  NODE=node
elif [ -x "$HOME/.local/node24/bin/node" ]; then
  NODE="$HOME/.local/node24/bin/node"
else
  NODE=""
fi

TMP_LOG=$(mktemp 2>/dev/null || echo "${TMPDIR:-/tmp}/quillforge-test-all-$$.log")
trap 'rm -f "$TMP_LOG"' EXIT

FAIL=0
section() { printf '\n════════ %s ════════\n' "$1"; }

# run_step <mode> <cmd...>
# mode: tail3 | tail6 | node_summary | all
run_step() {
  mode="$1"
  shift
  if "$@" >"$TMP_LOG" 2>&1; then
    rc=0
  else
    rc=$?
  fi
  if [ "$rc" -ne 0 ]; then
    cat "$TMP_LOG"
    echo "  [FAIL] exit code=$rc"
    FAIL=1
    return 1
  fi
  case "$mode" in
    tail3) tail -n 3 "$TMP_LOG" ;;
    tail6) tail -n 6 "$TMP_LOG" ;;
    node_summary) grep -E "^(ℹ|#) (tests|pass|fail)|^✖ " "$TMP_LOG" || tail -n 5 "$TMP_LOG" ;;
    all) cat "$TMP_LOG" ;;
  esac
  return 0
}

section "0/6 仓库架构与边界门禁（scripts/check_architecture.py）"
run_step all "$PYTHON" "$ROOT/scripts/check_architecture.py" || true

section "1/6 引擎 pytest（engine/quillforge/tests）"
(cd "$ROOT/engine" && "$PYTHON" -m pytest quillforge/tests -q -m "not live") >"$TMP_LOG" 2>&1 && rc=0 || rc=$?
if [ "$rc" -ne 0 ]; then
  cat "$TMP_LOG"
  echo "  [FAIL] exit code=$rc"
  FAIL=1
else
  tail -n 3 "$TMP_LOG"
fi

section "2/6 接入层 pytest（harness/projects/echo/tests）"
if [ -n "$PYTHON" ]; then
  (cd "$ROOT" && "$PYTHON" -m pytest harness/projects/echo/tests -q) >"$TMP_LOG" 2>&1 && rc=0 || rc=$?
  if [ "$rc" -ne 0 ]; then
    cat "$TMP_LOG"
    echo "  [FAIL] exit code=$rc"
    FAIL=1
  else
    tail -n 3 "$TMP_LOG"
  fi
else
  echo "  SKIP 未找到 python"
fi

section "3/6 接入层 JS 测试（harness/projects/echo/tests_js）"
if [ -n "$NODE" ]; then
  (cd "$ROOT" && "$NODE" --test harness/projects/echo/tests_js/*.cjs) >"$TMP_LOG" 2>&1 && rc=0 || rc=$?
  if [ "$rc" -ne 0 ]; then
    cat "$TMP_LOG"
    echo "  [FAIL] exit code=$rc"
    FAIL=1
  else
    grep -E "^(ℹ|#) (tests|pass|fail)" "$TMP_LOG" || tail -n 5 "$TMP_LOG"
  fi
else
  echo "  SKIP 未找到 node"
fi

section "4/6 ECHO 仓库级测试与策略检查（projects/echo）"
if [ -n "$NODE" ]; then
  (cd "$ROOT/projects/echo" && "$NODE" --test tests/*.test.mjs) >"$TMP_LOG" 2>&1 && rc=0 || rc=$?
  if [ "$rc" -ne 0 ]; then
    cat "$TMP_LOG"
    echo "  [FAIL] exit code=$rc"
    FAIL=1
  else
    grep -E "^(ℹ|#) (tests|pass|fail)" "$TMP_LOG" || tail -n 5 "$TMP_LOG"
  fi
  (cd "$ROOT/projects/echo" && "$NODE" scripts/check-repository.mjs) || FAIL=1
  (cd "$ROOT/projects/echo" && "$NODE" scripts/check-content-manifest.mjs) || FAIL=1
else
  echo "  SKIP 未找到 node"
fi

section "5/6 ECHO app 级与 narrative-core 测试"
if [ -z "$NODE" ]; then
  echo "  SKIP 未找到 node"
elif [ ! -d "$ROOT/projects/echo/apps/echo/node_modules" ]; then
  echo "  SKIP 未安装依赖：cd projects/echo && pnpm install"
else
  (
    cd "$ROOT/projects/echo/apps/echo" || exit 1
    pass=0; fail=0
    for t in scripts/test-*.ts; do
      if "$NODE" --import tsx "$t" >/dev/null 2>&1; then
        pass=$((pass + 1))
      else
        fail=$((fail + 1)); echo "  FAIL $t"
      fi
    done
    echo "  通过 $pass / 失败 $fail"
    [ "$fail" -eq 0 ] || exit 1
  ) || FAIL=1
  (cd "$ROOT/projects/echo" && "$NODE" scripts/test-narrative.mjs) >"$TMP_LOG" 2>&1 && rc=0 || rc=$?
  if [ "$rc" -ne 0 ]; then
    cat "$TMP_LOG"
    echo "  [FAIL] narrative-core exit code=$rc"
    FAIL=1
  else
    grep -E "^(ℹ|#) (tests|pass|fail)" "$TMP_LOG" || tail -n 5 "$TMP_LOG"
  fi
fi

section "6/6 跨模块集成冒烟"
if [ -n "$NODE" ]; then
  (cd "$ROOT" && "$NODE" scripts/integration-smoke.mjs) >"$TMP_LOG" 2>&1 && rc=0 || rc=$?
  if [ "$rc" -ne 0 ]; then
    cat "$TMP_LOG"
    echo "  [FAIL] exit code=$rc"
    FAIL=1
  else
    tail -n 6 "$TMP_LOG"
  fi
  rm -rf "$ROOT/var-smoke"
else
  echo "  SKIP 未找到 node"
fi

printf '\n'
if [ "$FAIL" -eq 0 ]; then
  echo "TEST_ALL=PASS"
else
  echo "TEST_ALL=FAIL"
fi
exit "$FAIL"
