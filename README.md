# Mishka Commerce

A shop inside [Mishka CMS](https://github.com/mishka-group/mishka_cms): one install, many stores, each with its own payments. It is an extension of the CMS, at its first stage.

- The design: `develop/mishka_commerce_design/`.
- The rules for people and agents: [AGENTS.md](AGENTS.md), the handbook: [docs/INDEX.md](docs/INDEX.md).

## Work on it

```bash
git config core.hooksPath .githooks       # once per clone
mix deps.get
MIX_ENV=test mix ash.codegen setup        # the suite's own migrations, gitignored
mix ci
```

The suite needs PostgreSQL 18 on `localhost` (`POSTGRES_HOST`, `POSTGRES_PORT`, `POSTGRES_USER`, `POSTGRES_PASSWORD`).
