# Referência sob demanda: Segurança (OWASP Top 10:2025 / ASVS 5.0) e Contenção

Leia apenas as seções aplicáveis aos componentes tocados pela feature.

## 1. Segurança

- **A01 Controle de acesso e SSRF**
  - Negar por padrão; validar authn/authz na camada de serviço (não só no middleware HTTP ou no frontend).
  - Verificar posse do recurso/tenant em todo ID recebido (anti-IDOR/BOLA, CWE-639); bloquear *mass assignment* com DTO/schema explícito.
  - Chamadas server-side a URLs externas: allowlist de esquema/domínio/porta; bloquear IPs privados, loopback e link-local após resolver o DNS (anti DNS rebinding); não seguir redirects para fora da allowlist.
- **A02 Configuração**
  - Zero segredos hardcoded; debug desligado em produção; CORS sem `*` com credenciais; cookies de sessão `HttpOnly; Secure; SameSite`.
- **A03 Cadeia de suprimentos**
  - Antes de adicionar pacote: nome exato no registro oficial (anti-typosquatting/slopsquatting), manutenção ativa, versão fixada no lockfile.
- **A05 Injeção**
  - Queries 100% parametrizadas; nada de concatenar entrada em SQL, shell (prefira `execFile`/lista de argumentos a `exec`/`shell=True`), templates, `eval()` ou `innerHTML`.
  - Uploads: tipo real (magic bytes), limite rígido de tamanho, caminho resolvido contra path traversal e symlinks.
- **A07 Autenticação**
  - Rate limit e bloqueio progressivo em login/reset; tokens com expiração; comparação de segredos em tempo constante.
- **A09 Logging e alertas**
  - Logar falhas de authn/authz e transições críticas com `correlation_id`; nunca logar senhas, tokens, chaves ou PII sensível.
- **A10 Condições excepcionais (fail-closed)**
  - Falha de validação, permissão, timeout ou parser nega a operação; erro genérico ao cliente, sem stack trace; detalhes só no log.
- **Features com LLM**
  - Saída de LLM é dado não confiável: validar por schema estrito antes de persistir, renderizar ou executar ferramenta.
  - Nunca combinar dados privados + conteúdo não confiável + comunicação externa sem aprovação humana; menor privilégio nas ferramentas.

## 2. Matriz de pontos de contenção

| Superfície | Falha clássica | Mitigação no plano |
| :--- | :--- | :--- |
| **Banco e pool** | Transação/lock aberto durante HTTP/S3; N+1; índice ausente; transação ociosa (PostgreSQL: bloqueia `VACUUM`); workers > pool. | I/O externo fora da transação; `statement_timeout`/timeouts; índice para filtros/ordenações novos; concorrência de workers abaixo do pool. |
| **Estado compartilhado** | Check-then-act (TOCTOU, CWE-367); double-booking; *lost update*. | Check-and-use atômico no BD: `UNIQUE`, `UPDATE ... WHERE version = ?`, ou `SELECT ... FOR UPDATE` em escopo curto. Lock distribuído só com modo de falha definido. |
| **Mutações críticas (`POST`, pagamentos)** | Retry do cliente após timeout duplica criação/cobrança. | Chave de idempotência única em `(tenant_id, endpoint, key)` + hash do payload (`409` se divergir) + estados duráveis (`IN_PROGRESS`/`SUCCEEDED`/`FAILED_RETRYABLE`). |
| **BD + mensageria** | Commit ok, processo cai antes de publicar (ou o inverso). | Transactional Outbox na mesma transação + consumidor idempotente por `event_id`. |
| **Filas, APIs externas, cache** | Tempestade de retries; fila sem backpressure; *cache stampede*; paginação ilimitada. | Timeout explícito; backoff exponencial + jitter com teto; circuit breaker; limite de paginação/payload; rate limit; jitter de TTL ou *request coalescing*. |
| **Memória e threads** | Arquivo inteiro em RAM; I/O bloqueante no event loop/pool de CPU. | Streaming com limite de bytes; executor separado para I/O bloqueante. |
