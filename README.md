# agent-workflow

Flujo por fases para trabajar tickets con agentes: **refine → plan → implement → review → ship**.
Cada fase deja un archivo en la carpeta del ticket y la siguiente lo lee. Sin copy-paste entre chats.

Guía completa, con diagrama: [`docs/guia.md`](docs/guia.md) · [`docs/guia.pdf`](docs/guia.pdf).

Tiene dos partes:
- **`ticket`** (terminal): crea la carpeta del ticket, los worktrees y la branch.
- **Plugin `flow`** (Claude Code): `/flow:refine`, `/flow:plan`, `/flow:implement`, `/flow:review`, `/flow:ship`, `/flow:status`, `/flow:help`, más los subagentes `decisions-summarizer`, `ui-verifier`, `challenger` (Opus, alternativa a `flow-challenger` de OpenCode), `reviewer` (ejecuta las skills de review con motor Claude) y `shipper` (Haiku).
- **Skills de review** (`skills/`): `review-code`, `review-design` y `review-security`. Siguen el estándar Agent Skills, así que funcionan en Claude Code, OpenCode, Codex, Cursor, Copilot y otras herramientas.
- **Skill `pr-review`** (`skills/`): review interactivo de PRs ajenos (`/pr-review <links o ticket>`). Compara contra la base remota, propone comentarios anclados al diff y publica, aprueba o pide cambios solo con tu confirmación. Lo propio del equipo (org, alias de repos, tracker, deploy, idioma) va en `~/.config/agent-workflow/pr-review.md`, fuera del kit.

## Instalar

```bash
cd ~/projects/agent-workflow   # fuera de Desktop/Documents: macOS bloquea esas carpetas a algunas apps
bash install.sh
```

Registra esta carpeta como marketplace local e instala el plugin: si editás un SKILL.md, el cambio se aplica en la próxima sesión o con `/reload-plugins`.

Opcional, en `~/.zshrc`:

```bash
export TICKETS_ROOT="$HOME/tickets"     # dónde viven los tickets (default)
export REPOS_ROOT="$HOME/projects"      # dónde están tus clones (default)
```

Requisitos: `gh` (GitHub CLI) con `gh auth login` para PRs e issues de GitHub. Las tareas de otras plataformas (Jira, Linear…) se leen con su MCP, según la config. `opencode` con OpenCode Go para delegar tareas y para el reviewer.

`install.sh` también enlaza las skills de review en `~/.claude/skills/` y `~/.config/opencode/skills/`, y los agentes de OpenCode en `~/.config/opencode/agents/`:
- **flow-coder:** implementa tareas `[delegable]`. Puede editar archivos y correr tests y lint; no puede commitear, pushear, instalar dependencias ni leer `.env` o claves.
- **review-code / review-design / review-security:** ejecutores de solo lectura de las skills de review (`flow-reviewer` queda como alias de `review-code`).
- **flow-challenger:** cuestiona el plan antes de implementar (solo lectura, máx. 5 objeciones con evidencia).

El modelo de cada uno se define por proyecto en `.agent-workflow.md` y se pasa con `-m`, así lo cambiás sin tocar los agentes.

## Configurar cada proyecto

```bash
ticket init growcore     # crea growcore/.agent-workflow.md (local, en .git/info/exclude)
```

Ahí definís, por repo: plataforma de tareas y cómo leerlas, prefijo de branch, formato de commits y si `/flow:implement` stagea o commitea por tarea, título y cuerpo de los PRs, idioma, comandos de test, si se usa el reviewer de OpenCode y la UI con Playwright, y qué datos son sensibles.

Es una config **personal**: nunca se commitea. `ticket init` la agrega a `.git/info/exclude` (compartido por todos los worktrees del repo) y `ticket add` la enlaza por symlink en cada worktree, así hay una sola copia. Si creás la config después de agregar el repo a un ticket, corré `ticket add <repo>` de nuevo para enlazarla. Sin ese archivo, las skills usan defaults razonables.

## Uso

```bash
ticket new growcore#12            # desde un issue de GitHub
ticket new PROJ-123 slug --link <url-de-la-tarea>   # tarea de cualquier plataforma (o sin --link)
cd "$(ticket path 12)"
claude
```

| Paso | Dónde | Qué hace |
|---|---|---|
| `/flow:refine` | agente | Investiga y escribe `spec.md` con ACs y preguntas para producto |
| `ticket add repo [otro]` | terminal | Suma repos: un worktree por repo, misma branch |
| `/flow:plan` | agente | Escribe `plan.md`: decisiones, contratos, tareas |
| `/flow:implement [repo]` | agente | Ejecuta tareas y las deja en staging (o commitea por tarea, según la config), registra desvíos en `decisions.md` |
| `/flow:review` | agente | Code review + diseño y seguridad según el diff, en paralelo + resumen de decisiones + UI con Playwright → `review.md` |
| `/flow:ship` | agente | Propone ADRs (vos elegís), redacta los PRs y el commit, vos aprobás, el subagente `shipper` pushea y los abre |
| `/flow:status` | agente | Dónde quedó y qué sigue (para retomar en sesión nueva) |
| `/flow:help [tema]` | agente | Machete del flujo |
| `ticket ls` / `ticket done` | terminal | Ver tickets activos / cerrar y archivar después del merge |

Entre fases conviene abrir una sesión nueva: todo el contexto está en los archivos.

## Memoria del proyecto

- **Del ticket:** spec, plan, decisiones y review en la carpeta del ticket; al cerrar quedan en `tickets/_archive/` (buscable con `rg`, o abrí `TICKETS_ROOT` como vault de Obsidian).
- **Del proyecto:** las decisiones que sobreviven al ticket se promueven a ADRs en el repo (`docs/decisions/`) durante `/flow:ship`. Las leen `/flow:refine` y `/flow:plan` en los tickets siguientes, y cualquier otro agente que trabaje en el repo.

## Estructura

```
agent-workflow/
├── .claude-plugin/marketplace.json   # marketplace local
├── plugin/                           # plugin "flow"
│   ├── skills/{refine,plan,implement,review,ship,status,help}/SKILL.md
│   └── agents/{decisions-summarizer,ui-verifier,challenger,reviewer,shipper}.md
├── skills/{review-code,review-design,review-security}/SKILL.md   # portables
├── opencode/agents/{flow-coder,flow-challenger,review-code,review-design,review-security}.md
├── bin/ticket
├── docs/                             # guia.md y guia.pdf
├── templates/                        # spec, plan, decisions, status, agent-workflow
└── install.sh

~/tickets/growcore-12-login-google/
├── .ticket  status.md  spec.md  plan.md  challenge.md  decisions.md
├── review.md  pr-growcore.md  ui-review.md  ui-evidence/
└── .wt/growcore/                     # worktree en feat/12-login-google (oculto para Obsidian)
```

`_to_delete/` tiene la versión anterior (skills `ticket-*`); se puede borrar.
