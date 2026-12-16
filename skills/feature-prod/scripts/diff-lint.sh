#!/usr/bin/env bash
# diff-lint.sh — sensor determinístico escopado ao diff.
# Roda só as ferramentas já presentes no projeto, só nos arquivos alterados,
# e só imprime detalhes quando algo falha. Execute da raiz do repositório.
set -uo pipefail

if ! git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  echo "[diff-lint] ERRO: não é um repositório git." >&2
  exit 2
fi
cd "$(git rev-parse --show-toplevel)" || exit 2

# Arquivos alterados (staged + unstaged vs HEAD) e novos não ignorados, que ainda existem.
mapfile -t FILES < <(
  {
    git diff --name-only --diff-filter=ACMR HEAD 2>/dev/null \
      || git diff --name-only --diff-filter=ACMR --cached 2>/dev/null   # repo sem commits
    git ls-files --others --exclude-standard
  } | sort -u | while IFS= read -r f; do [ -n "$f" ] && [ -f "$f" ] && printf '%s\n' "$f"; done
)

if [ "${#FILES[@]}" -eq 0 ]; then
  echo "[diff-lint] OK: nenhum arquivo alterado."
  exit 0
fi

STATUS=0
RAN=()
run_check() {
  local label="$1"; shift
  local out
  RAN+=("$label")
  if ! out=$("$@" 2>&1); then
    echo "[diff-lint] FALHA ($label):"
    printf '%s\n' "$out" | head -n 60
    STATUS=1
  fi
}

filter() { # filter <regex> -> imprime arquivos que casam
  local re="$1" f
  for f in "${FILES[@]}"; do [[ "$f" =~ $re ]] && printf '%s\n' "$f"; done
}

bin() { # procura binário local (node_modules) antes do global
  if [ -x "./node_modules/.bin/$1" ]; then echo "./node_modules/.bin/$1"
  elif command -v "$1" >/dev/null 2>&1; then echo "$1"; fi
}

# 1. Segredos (gitleaks >= 8.19: subcomando "git")
if command -v gitleaks >/dev/null 2>&1 && gitleaks git --help >/dev/null 2>&1; then
  run_check "gitleaks(unstaged)" gitleaks git --pre-commit --redact --no-banner .
  run_check "gitleaks(staged)"   gitleaks git --pre-commit --staged --redact --no-banner .
fi

# 2. JavaScript / TypeScript
mapfile -t JS < <(filter '\.(js|jsx|ts|tsx|mjs|cjs|mts|cts)$')
if [ "${#JS[@]}" -gt 0 ]; then
  if { [ -f biome.json ] || [ -f biome.jsonc ]; } && [ -n "$(bin biome)" ]; then
    run_check "biome" "$(bin biome)" check --no-errors-on-unmatched "${JS[@]}"
  elif [ -x ./node_modules/.bin/oxlint ]; then
    run_check "oxlint" ./node_modules/.bin/oxlint "${JS[@]}"
  elif [ -x ./node_modules/.bin/eslint ]; then
    run_check "eslint" ./node_modules/.bin/eslint --no-warn-ignored "${JS[@]}"
  fi
  if [ -f tsconfig.json ] && [ -x ./node_modules/.bin/tsc ]; then
    # tsc não aceita arquivos soltos sem perder o tsconfig: checa o projeto.
    run_check "tsc" ./node_modules/.bin/tsc --noEmit -p tsconfig.json
  fi
fi

# 3. Python
mapfile -t PY < <(filter '\.py$')
if [ "${#PY[@]}" -gt 0 ]; then
  command -v ruff >/dev/null 2>&1 && run_check "ruff" ruff check --quiet "${PY[@]}"
  if command -v mypy >/dev/null 2>&1 && { [ -f mypy.ini ] || grep -qs '^\[tool\.mypy\]' pyproject.toml; }; then
    run_check "mypy" mypy "${PY[@]}"
  fi
fi

# 4. Go
mapfile -t GO < <(filter '\.go$')
if [ "${#GO[@]}" -gt 0 ]; then
  if command -v golangci-lint >/dev/null 2>&1; then
    run_check "golangci-lint" golangci-lint run --new-from-rev=HEAD
  elif command -v go >/dev/null 2>&1; then
    run_check "go vet" go vet ./...
  fi
fi

# 5. Rust
if [ -n "$(filter '\.rs$')" ] && command -v cargo >/dev/null 2>&1 && [ -f Cargo.toml ]; then
  run_check "clippy" cargo clippy --quiet -- -D warnings
fi

# 6. Shell
mapfile -t SH < <(filter '\.(sh|bash)$')
if [ "${#SH[@]}" -gt 0 ] && command -v shellcheck >/dev/null 2>&1; then
  run_check "shellcheck" shellcheck "${SH[@]}"
fi

# 7. SAST leve (opt-in: baixa regras da rede). Ative com DIFF_LINT_SEMGREP=1.
if [ "${DIFF_LINT_SEMGREP:-0}" = "1" ] && command -v semgrep >/dev/null 2>&1; then
  run_check "semgrep" semgrep scan --config p/default --metrics=off --error --quiet "${FILES[@]}"
fi

if [ "$STATUS" -eq 0 ]; then
  if [ "${#RAN[@]}" -eq 0 ]; then
    echo "[diff-lint] AVISO: ${#FILES[@]} arquivo(s) alterado(s), mas nenhuma ferramenta de lint/tipos/segredos encontrada no projeto."
  else
    echo "[diff-lint] OK: ${#FILES[@]} arquivo(s); checagens: ${RAN[*]}."
  fi
fi
exit "$STATUS"
