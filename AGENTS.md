# AGENTS.md

> Este archivo es leído automáticamente por Claude Code en cada iteración de Ralph.
> Actualízalo con patrones y learnings descubiertos durante el desarrollo.

---

## Project Overview

**Nombre:** Alfombras
**Descripción:** [Qué hace este proyecto en 1-2 frases]
**Stack:** Supabase (PostgreSQL)

---

## Supabase Configuration

**Project:** alfombras
**Dashboard:** https://supabase.com/dashboard/project/qoeyhuhvolomcrskwcmx
**Credentials:** See `supabase.config.json` (gitignored)

### MCP Supabase Server

This project uses the **MCP Supabase server** already connected to the system. Use it for:
- Database queries and mutations
- Table management
- Schema operations
- Real-time subscriptions setup

When working with Supabase, prefer using the MCP tools over raw SQL or REST API calls.

---

## Commands

<!-- CONFIGURAR: Comandos de tu proyecto -->

```bash
# Desarrollo
npm run dev                # Servidor de desarrollo

# Quality checks (Ralph ejecuta estos)
npm run typecheck          # Verificación de tipos
npm test                   # Tests
npm run lint               # Linting

# Base de datos
npm run db:migrate         # Ejecutar migraciones
npm run db:generate        # Regenerar cliente Prisma
```

---

## Directory Structure

<!-- CONFIGURAR: Estructura de tu proyecto -->

```
├── src/
│   ├── app/               # App router (Next.js)
│   ├── components/        # Componentes React
│   ├── lib/               # Utilidades
│   └── types/             # Tipos TypeScript
├── prisma/                # Schema y migraciones
├── tests/                 # Tests
├── prd.json               # PRD activo de Ralph
├── progress.txt           # Log de iteraciones Ralph
└── scripts/ralph/         # Ralph agent loop
```

---

## Code Patterns

<!-- CONFIGURAR: Patrones específicos de tu proyecto -->

- **State management:** [Zustand / Redux / Context]
- **Data fetching:** [React Query / SWR / fetch]
- **Styling:** [Tailwind / CSS Modules / styled-components]
- **Components:** [shadcn/ui / MUI / custom]
- **Validation:** [Zod / Yup / ninguna]

---

## Conventions

<!-- CONFIGURAR: Convenciones de tu proyecto -->

- Archivos: `kebab-case.ts`
- Componentes: `PascalCase.tsx`
- Imports: usar `@/` como alias de `src/`
- Commits: `feat(scope): message` (conventional commits)

---

## Gotchas

<!-- Ralph añade aquí los problemas que descubre -->

> ⚠️ Lista de trampas conocidas del proyecto

- [ ] <!-- Ej: La tabla users tiene soft delete (campo deletedAt) -->
- [ ] <!-- Ej: Los endpoints en /api/public/ no requieren auth -->
- [ ] <!-- Ej: Ejecutar prisma generate después de cambiar schema -->

---

## Ralph Execution

### Cómo funciona Ralph en este proyecto

1. Cada iteración es una **instancia limpia** de Claude Code
2. La memoria entre iteraciones persiste solo via:
   - Git history (commits anteriores)
   - `progress.txt` (log de trabajo)
   - `prd.json` (estado de user stories)
   - **Este archivo** (`AGENTS.md`)

### Comandos Ralph

```bash
# Ejecutar Ralph (desde raíz del proyecto)
./scripts/ralph/ralph.sh [max_iterations]

# Ver estado de stories
cat prd.json | jq '.userStories[] | {id, title, passes}'

# Ver progreso
cat progress.txt
```

### Archivos Ralph

| Archivo | Propósito |
|---------|-----------|
| `scripts/ralph/ralph.sh` | Loop principal |
| `scripts/ralph/prompt.md` | Instrucciones por iteración |
| `prd.json` | User stories con estado `passes` |
| `progress.txt` | Log append-only de learnings |

---

## Learnings from Ralph Iterations

<!-- 
Ralph DEBE añadir aquí cualquier patrón, gotcha o convención 
descubierta durante las iteraciones. Esto ayuda a futuras 
iteraciones (y humanos) a no repetir errores.

Formato:
### [Fecha] - Iteración N
- Descubrimiento 1
- Descubrimiento 2
-->