# foxdemon-plugins

A curated marketplace of Claude Code plugins by [foxdemon](mailto:support@foxdemon.vn). Each plugin is a self-contained toolkit that extends Claude Code with domain-specific skills, agents, hooks, and MCP integrations.

## Available Plugins

| Plugin | Version | Description |
|--------|---------|-------------|
| [`nestjs-clean-arch`](./nestjs-clean-arch/README.md) | 1.0.0 | Workflows, agents, hooks, and rules for NestJS Clean Architecture projects |

## Installation

### Add the Marketplace

Register this repository as a plugin marketplace source. Claude Code reads `.claude-plugin/marketplace.json` to discover all available plugins.

```bash
claude plugin marketplace add tuannguyen151/foxdemon-plugins
```

### Install a Plugin

Once the marketplace is registered, install any plugin by name:

```bash
claude plugin install nestjs-clean-arch@foxdemon-plugins
```

The plugin is registered globally in `~/.claude/plugins/` and becomes available in all your projects immediately.

### Manage Plugins

```bash
# List all installed plugins
claude plugin list

# Update to the latest version
claude plugin update nestjs-clean-arch@foxdemon-plugins

# Remove a plugin
claude plugin remove nestjs-clean-arch@foxdemon-plugins
```

## Plugin Components

Every plugin in this marketplace may include any combination of:

| Component | Directory | Purpose |
|-----------|-----------|---------|
| **Skills** | `skills/` | Step-by-step guides Claude invokes for specific tasks |
| **Agents** | `agents/` | Autonomous subagents for complex, multi-step operations |
| **Hooks** | `hooks/hooks.json` | Lifecycle automation (SessionStart, PreToolUse, PostToolUse, Stop) |
| **Rules** | `rules/` | Project-level enforcement rules (copy to `.claude/rules/`) |
| **MCP Servers** | `.mcp.json` | External tool integrations via Model Context Protocol |

## Post-Install Checklist

After installing a plugin, complete these steps:

- [ ] **Copy rules** to your project's `.claude/rules/` directory (rules are project-scoped, not auto-discovered from plugin directories)

  ```bash
  mkdir -p .claude/rules
  cp nestjs-clean-arch/rules/*.md .claude/rules/
  ```

- [ ] **Set required environment variables** listed in the plugin's README (e.g., `CONTEXT7_API_KEY`)

- [ ] **Install MCP dependencies** if the plugin declares MCP servers (e.g., `pip install uvx` for Serena)

- [ ] **Verify plugin is loaded** by asking Claude Code to list available skills or agents

## Contributing a Plugin

To add a new plugin to this marketplace:

1. **Create the plugin directory** following the structure above
2. **Add `plugin.json`** with all required fields (`name`, `description`, `version`, `author`, `license`)
3. **Register in `marketplace.json`** — add an entry to the `plugins` array with `name`, `description`, `version`, `source` (relative path), and `author`
4. **Write `README.md`** for the plugin documenting all components, triggers, and prerequisites
5. **Test locally** by running `claude --plugin-dir ./your-plugin` in a target project

### Plugin Naming Conventions

| Item | Convention | Example |
|------|------------|---------|
| Plugin directory | `kebab-case` | `nestjs-clean-arch` |
| Skill directory | `kebab-case` | `skills/greenfield-workflow/` |
| Agent file | `kebab-case.md` | `agents/architecture-reviewer.md` |
| Rule file | `SCREAMING-KEBAB.md` | `rules/DOMAIN-PURITY.md` |
| Hook script | `kebab-case.sh` | `hooks/scripts/format-changed-files.sh` |
