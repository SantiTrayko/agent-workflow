# Reglas para trabajar en este kit

Este repo es un kit de flujo con agentes (plugin, skills, agentes de OpenCode, CLI `ticket`) pensado para usarse en cualquier proyecto. Estas reglas aplican a cualquier agente que lo edite.

## El kit es agnóstico

- **No entra nada específico de un proyecto, empresa o cliente:** nombres de empresas, clientes, productos, repos, servicios internos, herramientas internas, integraciones concretas ni reglas de negocio de un dominio.
- **Datos de clientes, nunca:** ni ids, ni nombres, ni volúmenes o proporciones de producción, ni fragmentos de código de un proyecto.
- **Lo específico vive en cada proyecto.** El `.agent-workflow.md` de cada repo, su `AGENTS.md` o su `docs/review-guidelines.md`. El kit trae la regla general y dice dónde configurarla, nunca la instancia concreta.
- **Ejemplos neutros.** Si una skill necesita un ejemplo, usá casos y stacks genéricos o varios a la vez (por ejemplo "el operador atómico del stack: `$inc`, `jsonb_set`, …"), no la herramienta de un proyecto presentada como regla.

## Del feedback a las skills

- Los aprendizajes salen de casos reales y el material crudo puede ser específico. Antes de pasarlo a una skill, abstraé el patrón: qué tipo de error, por qué se escapó, qué chequeo genérico lo detecta.
- Una regla nueva tiene que tener sentido en un proyecto que no sea el de origen. Si no lo tiene, va a la config o a las guidelines de ese proyecto.
- Ante la duda sobre si algo es específico, preguntá antes de escribirlo.

## Control automático

- El hook de pre-commit corre `scripts/check-agnostic.sh`. La lista de términos prohibidos es personal y vive fuera del repo (`~/.config/agent-workflow/deny-terms`), para no publicarla. No la copies dentro del kit.
- El hook es una red de seguridad, no reemplaza estas reglas: solo encuentra los términos que alguien ya listó.

## Pendientes del kit
<!-- Actualizá esta lista cuando se resuelva o se sume un pendiente. -->
- **Sacar `docs/feedback/` del repo.** Es material crudo, con nombres y casos de proyectos. Hoy queda sin trackear; hay que moverlo fuera del kit (por ejemplo a `~/.config/agent-workflow/feedback/`) o ignorarlo, y que lo que llegue a las skills ya esté abstraído.
- **Review en dos niveles de modelo.** Que el trabajo de volumen (recorrer el diff y emitir hallazgos) lo hagan modelos baratos y rápidos, y la revisión final la haga un modelo más capaz, con razonamiento extendido: confirmar cada hallazgo contra el código, descartar falsos positivos, ajustar severidades y detectar lo que los baratos no vieron. Lo que más importa es esa validación final, más que cómo se lanzan los revisores. Primer paso ya hecho: `/flow:review` verifica BLOCKER y MAJOR al consolidar. Falta definir qué modelo hace esa verificación (hoy es el que corre la sesión), si va como subagente propio y qué config lo controla.
- **Hacer efectivo el control automático.** Crear la lista `deny-terms` (con límites de palabra, `\btermino\b`, para evitar falsos positivos) y que `check-agnostic.sh` avise cuando no la encuentra en lugar de salir en silencio.
