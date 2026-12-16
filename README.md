# feature-prod

Skill **manual** (`/feature-prod`) para Claude Code e Google Antigravity que conduz uma feature de produção em 5 fases:

1. **Leitura real do código** — detecta stack, testes, linters e arquivos-alvo antes de perguntar.
2. **Perguntas socráticas** — no máximo 5, cada uma com hipótese e padrão sugerido. *Para e espera.*
3. **Plano** — fatias verticais, segurança (OWASP Top 10:2025 / ASVS 5.0) e pontos de contenção (pool, locks, idempotência, outbox, backpressure). *Para e espera aprovação.*
4. **TDD** — RED → GREEN → REFACTOR → `diff-lint.sh` a cada fatia.
5. **Revisão adversarial** — achados com confiança ≥ 80 e entrega com evidência literal de testes e lint.

Custo em repouso: `disable-model-invocation: true` tira a skill do contexto até você digitar `/feature-prod`. O checklist de segurança/contenção (`references/`) só é lido na Fase 3, e o lint roda fora do contexto via script.

```
skills/feature-prod/
├── SKILL.md                              # fluxo (~90 linhas)
├── references/security-and-contention.md # lido só na Fase 3
└── scripts/diff-lint.sh                  # sensor determinístico escopado ao diff
```

## Instalação

### Claude Code — como plugin (todos os projetos)

```
/plugin marketplace add talesshift/feature-prod
/plugin install feature-prod@talesshift-skills
```

### Claude Code — cópia manual

```bash
git clone https://github.com/talesshift/feature-prod /tmp/feature-prod
cp -r /tmp/feature-prod/skills/feature-prod ~/.claude/skills/          # global
# ou: cp -r /tmp/feature-prod/skills/feature-prod .claude/skills/      # só neste projeto
```

### Google Antigravity

```bash
mkdir -p .agents/skills
cp -r /tmp/feature-prod/skills/feature-prod .agents/skills/
```

Para usar a mesma cópia nos dois no projeto: `ln -sfn ../../.agents/skills/feature-prod .claude/skills/feature-prod`. Em instalações globais prefira cópia real a symlink.

## Uso

```
/feature-prod [Resumo em 1 frase da feature]

Contexto mínimo:
- Objetivo de negócio: [qual problema resolve e quem usa]
- Superfícies prováveis: [API, fila/worker, tabela X, frontend]
- Perfil de carga e contenção: [picos de N req/s, clique duplo/retry, API externa lenta]
- Fora de escopo: [o que NÃO implementar agora]
- Restrições: [zero downtime, sem novas dependências, compatível com clientes v1]
```

## `diff-lint.sh`

Roda só as ferramentas **já instaladas no projeto**, só nos arquivos alterados (staged, unstaged e novos), e só imprime detalhes quando algo falha:

| Linguagem | Ferramentas (na ordem de preferência) |
| :--- | :--- |
| Segredos | `gitleaks` ≥ 8.19 |
| JS/TS | `biome` → `oxlint` → `eslint`, + `tsc --noEmit` |
| Python | `ruff`, `mypy` (se configurado) |
| Go | `golangci-lint` → `go vet` |
| Rust | `cargo clippy` |
| Shell | `shellcheck` |
| SAST | `semgrep` — opt-in com `DIFF_LINT_SEMGREP=1` (baixa regras da rede) |

Saída `0` = ok, `1` = falha, `2` = não é repositório git. Se nenhuma ferramenta existir, avisa em vez de fingir sucesso.

No Windows, rode com Git Bash.

### Hook opcional (Claude Code)

Para rodar após cada edição, em `.claude/settings.json` do projeto (ajuste o caminho para onde a skill está):

```json
{
  "hooks": {
    "PostToolUse": [
      {
        "matcher": "Edit|Write",
        "hooks": [
          { "type": "command", "command": "bash .claude/skills/feature-prod/scripts/diff-lint.sh", "timeout": 60 }
        ]
      }
    ]
  }
}
```

Atenção: em projetos TypeScript grandes o `tsc` roda no projeto inteiro e pode deixar cada edição lenta; nesse caso dispense o hook e confie nas Fases 4 e 5.

## Créditos

Inspirada em ideias de [`anthropics/claude-plugins-official`](https://github.com/anthropics/claude-plugins-official) (`feature-dev`, Apache-2.0), [`addyosmani/agent-skills`](https://github.com/addyosmani/agent-skills) (MIT) e [`obra/superpowers`](https://github.com/obra/superpowers) (MIT). Nenhum texto foi copiado desses projetos.

## Licença

MIT
