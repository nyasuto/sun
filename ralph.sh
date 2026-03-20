#!/bin/bash
# ralph.sh — Sun Ralph Loop Runner
# Go + Claude Code による自律的イテレーション
# Tsuki（MoonBit 版 µCC）との A/B 比較実験
#
# Usage:
#   ./ralph.sh              # 通常実行（無限ループ）
#   ./ralph.sh --once       # 1回だけ実行（デバッグ用）
#   ./ralph.sh --dry-run    # PROMPT.md の内容を表示して終了

set -euo pipefail

# --- 設定 ---
PROJECT_DIR="$(cd "$(dirname "$0")" && pwd)"
PROMPT_FILE="${PROJECT_DIR}/PROMPT.md"
TASKS_FILE="${PROJECT_DIR}/tasks.md"
LOG_DIR="${PROJECT_DIR}/.ralph-logs"
COOLDOWN_SEC=3
MAX_ITERATIONS=50

# --- カラー出力 ---
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

# --- 引数処理 ---
ONCE=false
DRY_RUN=false
for arg in "$@"; do
    case "$arg" in
        --once)    ONCE=true ;;
        --dry-run) DRY_RUN=true ;;
        --help|-h)
            echo "Usage: $0 [--once] [--dry-run]"
            exit 0
            ;;
    esac
done

# --- 前提チェック ---
check_prerequisites() {
    local missing=()
    command -v claude   >/dev/null 2>&1 || missing+=("claude (Claude Code)")
    command -v go       >/dev/null 2>&1 || missing+=("go (Go toolchain)")
    command -v wasmtime >/dev/null 2>&1 || missing+=("wasmtime (Wasm runtime)")

    if [ ${#missing[@]} -gt 0 ]; then
        echo -e "${RED}Error: 以下のコマンドが見つかりません:${NC}"
        for cmd in "${missing[@]}"; do
            echo "  - $cmd"
        done
        exit 1
    fi

    if [ ! -f "$PROMPT_FILE" ]; then
        echo -e "${RED}Error: ${PROMPT_FILE} が見つかりません${NC}"
        exit 1
    fi

    if [ ! -f "$TASKS_FILE" ]; then
        echo -e "${RED}Error: ${TASKS_FILE} が見つかりません${NC}"
        exit 1
    fi
}

# --- ログ設定 ---
setup_logging() {
    mkdir -p "$LOG_DIR"
    LOG_FILE="${LOG_DIR}/ralph_$(date +%Y%m%d_%H%M%S).log"
    echo -e "${BLUE}ログ出力先: ${LOG_FILE}${NC}"
}

# --- tasks.md の残タスク数カウント ---
count_remaining_tasks() {
    grep -c '^\- \[ \]' "$TASKS_FILE" 2>/dev/null || echo "0"
}

count_done_tasks() {
    grep -c '^\- \[x\]' "$TASKS_FILE" 2>/dev/null || echo "0"
}

# --- tasks.md の状態サマリ ---
show_task_summary() {
    local remaining done
    remaining=$(count_remaining_tasks)
    done=$(count_done_tasks)

    echo -e "${BLUE}--- tasks.md 状態 ---${NC}"
    echo -e "${BLUE}  完了: ${done}  未完了: ${remaining}${NC}"

    local current_phase
    current_phase=$(grep -E "🔄|IN_PROGRESS" "$TASKS_FILE" | head -1 || echo "(なし)")
    echo -e "${BLUE}  進行中: ${current_phase}${NC}"
    echo -e "${BLUE}--------------------${NC}"
}

# --- 全タスク完了チェック ---
all_tasks_done() {
    local remaining
    remaining=$(count_remaining_tasks)
    [ "$remaining" -eq 0 ]
}

# --- Go プロジェクトの健全性チェック ---
pre_check() {
    if [ -f "${PROJECT_DIR}/go.mod" ]; then
        echo -e "${YELLOW}[pre-check] go vet 実行中...${NC}"
        if go vet ./... 2>&1; then
            echo -e "${GREEN}[pre-check] go vet OK${NC}"
        else
            echo -e "${YELLOW}[pre-check] go vet にエラーあり（Claude Code が修正予定）${NC}"
        fi

        echo -e "${YELLOW}[pre-check] go build 時間計測...${NC}"
        local start_time end_time elapsed
        start_time=$(date +%s%N)
        go build ./... 2>/dev/null || true
        end_time=$(date +%s%N)
        elapsed=$(( (end_time - start_time) / 1000000 ))
        echo -e "${BLUE}[pre-check] go build: ${elapsed}ms（Tsuki moon build: 395ms）${NC}"
    else
        echo -e "${YELLOW}[pre-check] go.mod なし（Phase 1 で初期化予定）${NC}"
    fi
}

# --- メインのイテレーション ---
run_iteration() {
    local iteration=$1
    local timestamp
    timestamp=$(date '+%Y-%m-%d %H:%M:%S')

    echo ""
    echo -e "${GREEN}========================================${NC}"
    echo -e "${GREEN} ☀️  Sun Ralph Loop — Iteration #${iteration}${NC}"
    echo -e "${GREEN} ${timestamp}${NC}"
    echo -e "${GREEN}========================================${NC}"

    show_task_summary

    echo -e "${BLUE}[ralph] Claude Code 実行中...${NC}"

    local start_time
    start_time=$(date +%s)

    claude --print \
           --dangerously-skip-permissions \
           "$(cat "$PROMPT_FILE")" \
           2>&1 | tee -a "$LOG_FILE"

    local exit_code=${PIPESTATUS[0]}
    local end_time
    end_time=$(date +%s)
    local elapsed=$((end_time - start_time))

    echo "" | tee -a "$LOG_FILE"
    echo -e "${BLUE}[ralph] Iteration #${iteration} 完了（${elapsed}秒, exit=${exit_code}）${NC}" | tee -a "$LOG_FILE"

    # Go のテスト時間を記録（A/B 比較用）
    if [ -f "${PROJECT_DIR}/go.mod" ]; then
        echo -e "${YELLOW}[metrics] go test 時間計測...${NC}"
        local test_start test_end test_elapsed
        test_start=$(date +%s%N)
        go test ./... -count=1 > /dev/null 2>&1 || true
        test_end=$(date +%s%N)
        test_elapsed=$(( (test_end - test_start) / 1000000 ))
        echo -e "${BLUE}[metrics] go test: ${test_elapsed}ms（Tsuki moon test: 149ms）${NC}" | tee -a "$LOG_FILE"
    fi

    # 全タスク完了チェック
    if all_tasks_done; then
        echo -e "${GREEN}☀️  tasks.md の全タスクが完了！ Ralph Loop を終了します。${NC}"
        echo -e "${GREEN}    $(count_done_tasks) タスク完了${NC}"
        return 1
    fi

    return 0
}

# --- メイン ---
main() {
    check_prerequisites

    if [ "$DRY_RUN" = true ]; then
        echo -e "${BLUE}--- PROMPT.md の内容 ---${NC}"
        cat "$PROMPT_FILE"
        echo -e "${BLUE}--- ここまで ---${NC}"
        exit 0
    fi

    cd "$PROJECT_DIR"
    setup_logging

    echo -e "${GREEN}☀️  Sun Ralph Loop 開始${NC}"
    echo -e "${BLUE}プロジェクト: ${PROJECT_DIR}${NC}"
    echo -e "${BLUE}Go: $(go version 2>/dev/null || echo 'unknown')${NC}"
    echo -e "${BLUE}残タスク: $(count_remaining_tasks) 件${NC}"
    echo ""

    if all_tasks_done; then
        echo -e "${GREEN}✅ tasks.md に未完了タスクがありません。終了します。${NC}"
        exit 0
    fi

    pre_check

    local iteration=0
    while true; do
        iteration=$((iteration + 1))

        if [ "$MAX_ITERATIONS" -gt 0 ] && [ "$iteration" -gt "$MAX_ITERATIONS" ]; then
            echo -e "${RED}⚠️  最大イテレーション回数（${MAX_ITERATIONS}）に到達。停止します。${NC}"
            echo -e "${RED}    残タスク: $(count_remaining_tasks) 件${NC}"
            break
        fi

        if ! run_iteration "$iteration"; then
            break
        fi

        if [ "$ONCE" = true ]; then
            echo -e "${BLUE}[ralph] --once モードのため終了（残タスク: $(count_remaining_tasks) 件）${NC}"
            break
        fi

        echo -e "${YELLOW}[ralph] ${COOLDOWN_SEC}秒待機...${NC}"
        sleep "$COOLDOWN_SEC"
    done

    echo ""
    echo -e "${GREEN}☀️  Sun Ralph Loop 終了（計 ${iteration} イテレーション）${NC}"
    echo -e "${BLUE}ログ: ${LOG_FILE}${NC}"
}

main "$@"