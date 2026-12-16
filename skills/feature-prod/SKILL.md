---
name: feature-prod
description: Planeja, protege e implementa features de produção com leitura real do código, perguntas socráticas, análise de segurança (OWASP Top 10:2025 / ASVS 5.0), mapeamento de pontos de contenção, TDD e linting escopado ao diff. Acionar explicitamente via /feature-prod.
disable-model-invocation: true
argument-hint: "[resumo da feature]"
license: MIT
compatibility: Requer projeto git e bash (Git Bash no Windows). Claude Code ou Google Antigravity.
metadata:
  version: "1.0.0"
  standards: "OWASP-2025,ASVS-5.0,AgentSkills"
---

# Feature Production Workflow (`/feature-prod`)

Siga este fluxo em ordem estrita para: $ARGUMENTS

Não escreva código de produção antes da aprovação explícita do plano (fim da Fase 3).

**Sensor de diff:** `DIFF_LINT` = `scripts/diff-lint.sh` dentro do diretório desta skill (no Claude Code: `${CLAUDE_SKILL_DIR}/scripts/diff-lint.sh`). Execute sempre da raiz do repositório: `bash "<DIFF_LINT>"`.

## Regras de Economia de Contexto
- Não leia o repositório inteiro. Use glob/grep direcionado e leia só entradas, rotas, serviços, modelos, migrações e testes afetados.
- Se houver subagente de exploração somente leitura (ex.: `Explore`), delegue a varredura a ele e retenha apenas caminhos, assinaturas e dependências.
- Não discuta regras de estilo na conversa: lint, tipos e segredos são responsabilidade do `DIFF_LINT`.

## Fase 1 — Detecção e Leitura Real (antes de perguntar)
Nunca pergunte o que pode ser lido no repositório.
1. `git status --short`. Se houver mudanças não relacionadas não comitadas, alerte o usuário (elas contaminam o escopo do `DIFF_LINT`).
2. Detecte stack, gerenciador de pacotes, runner de testes, linters/typecheckers, ORM/banco e CI (`package.json`, `pyproject.toml`, `go.mod`, `Cargo.toml`, `CONSTRAINTS.md`, `.github/workflows/`).
3. Mapeie os arquivos ligados à feature (entrada, regra de negócio, persistência, filas/eventos, testes existentes).
4. Apresente um **Resumo de Contexto** de no máximo 8 linhas: stack, comando de teste, arquivos-alvo, convenções.

## Fase 2 — Perguntas Socráticas de Alto Impacto (NÃO PULAR)
No máximo **5 perguntas** numeradas, cada uma com sua melhor hipótese e um padrão sugerido, cobrindo só lacunas reais:
- Escopo e o que fica explicitamente **fora** da V1.
- Contrato de dados/API, autorização (quem acessa qual recurso/tenant) e compatibilidade retroativa.
- Concorrência, volume, retentativas e tolerância a falha (duplicidade, dependência lenta).
- Critérios objetivos de pronto (testes e métricas verificáveis).

**PARADA OBRIGATÓRIA:** encerre o turno após o Resumo e as perguntas. Se o usuário responder "use os padrões", siga com eles.

## Fase 3 — Plano de Arquitetura, Segurança e Contenção
Só agora leia `references/security-and-contention.md` (apenas as seções pertinentes) e produza um plano enxuto:
1. **Abordagem e trade-offs**: se a decisão não for trivial, compare no máximo 2 opções e recomende 1.
2. **Fatias verticais ordenadas**: cada uma tocando ~5 arquivos no máximo, com caminhos exatos e critério de aceite.
3. **Segurança aplicável**: só os controles pertinentes (authz/IDOR, SSRF, validação server-side, fail-closed, dependências). Nova dependência: confirme que existe no registro oficial e tem manutenção ativa.
4. **Pontos de contenção**: para cada recurso compartilhado tocado (BD, pool, fila, cache, lock, API externa, memória), risco + mitigação concreta.
5. **Testes**: unitários, integração, borda, segurança (authz negativa / fail-closed) e concorrência/idempotência quando houver estado compartilhado.
6. **Limites**: *Sempre* (testes, validação de entrada, `DIFF_LINT`); *Perguntar antes* (schema/migração, nova dependência, CI, auth); *Nunca* (segredos no código, `@ts-ignore`/`eslint-disable`/`# noqa` para calar sensor, apagar ou pular teste que falha).

**PARADA OBRIGATÓRIA:** peça aprovação explícita do plano. Não escreva código neste turno.

## Fase 4 — Implementação Incremental com TDD
Após aprovação, fatia por fatia:
1. **RED**: escreva os testes (ao menos um negativo/segurança ou concorrência quando aplicável) e rode-os; confirme que falham pelo motivo certo.
2. **GREEN**: código mínimo para passar, seguindo os padrões do projeto, transações curtas e fail-closed.
3. **REFACTOR**: remova duplicação sem mudar comportamento nem criar abstração especulativa.
4. **SENSOR**: rode `DIFF_LINT` e corrija lint, tipos e segredos antes da próxima fatia.

Se algo fora do plano aparecer (migração, dependência, mudança de contrato), pare e pergunte.

## Fase 5 — Revisão Adversarial e Entrega com Evidências
1. Leia o `git diff` completo e audite contra o plano e a referência de segurança/contenção.
2. Atribua confiança (0–100) a cada achado; corrija e reporte só os ≥80 (sem ruído estilístico).
3. Rode a suíte de testes relevante e o `DIFF_LINT` uma última vez.
4. **Resumo Final**: arquivos alterados, saída literal (resumida) dos testes e do lint, contenções mitigadas, riscos residuais e rollback (se houver migração/flag).

## Tabela Anti-Racionalização

| Desculpa | Regra |
| :--- | :--- |
| "O requisito é óbvio, pulo as perguntas." | Ambiguidade silenciosa gera retrabalho. Faça a Fase 2 com padrões sugeridos. |
| "Escrevo o código e os testes no fim." | Proibido. Sem RED antes, o comportamento não está provado. |
| "É interno, não precisa de segurança/contenção." | Endpoints internos sofrem IDOR, SSRF, exaustão de pool e corridas. Faça a Fase 3. |
| "Um `@ts-ignore`/`# noqa` e passa." | Proibido calar sensor. Corrija a causa ou peça exceção documentada. |
| "Mudança pequena, não preciso do `DIFF_LINT`." | Leva segundos e só imprime quando falha. Rode sempre. |
