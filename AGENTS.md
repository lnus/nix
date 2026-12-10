# AGENTS.md

Personal NixOS flake (`miku`) using the **Dendritic Pattern** (`flake-parts` +
`import-tree`). No home-manager — user programs are wrapped derivations via
`inputs.wrapper-modules`.

## Commands

```sh
nix build .#<name>                              # build a perSystem package
nh os build .                                   # build miku and diff against running system
nix build .#nixosConfigurations.miku.config.system.build.toplevel --no-link
nix build .#nixosConfigurations.miku.config.system.build.vm
nix run .#screenshot -- <ref> [<ref>...]        # boot refs in VMs and screenshot into ./screenshots
nix flake check --no-build                      # eval-check all outputs
nix fmt                                         # format with nixfmt (configured in flake.nix)
nh search [options] <query>                     # search nixpkgs / NixOS options (tracks unstable)
```

- **Never switch the system** (`nh os switch`, `nixos-rebuild switch`/`boot`/`test`). Building and diffing is fine.
- **Never commit unless asked, and never push.**

## Architecture

`inputs.import-tree ./modules` auto-imports every `.nix` file under `modules/`
as a top-level flake-parts module — never wire new files into manual `imports`
lists. Prefix a file or directory with `_` to disable it.

Layout:
- `modules/features/` — one user program per file/dir; export `perSystem.packages.<name>` only when wrapping or building a custom package (unwrapped programs just use `pkgs` directly in `flake.nixosModules.<name>`)
- `modules/attrs/` — domain bundles composing other `flake.nixosModules` plus any small unwrapped utility packages that don't warrant their own feature file
- `modules/system/` — host-agnostic `flake.nixosModules.*` only (no `perSystem`)
- `modules/dev/` — repo tooling (`perSystem` only)
- `modules/hosts/<host>/` — `default.nix`, `configuration.nix`, `hardware.nix`
- `modules/parts.nix` — `systems` and shared `perSystem` `pkgs` (`allowUnfree = true`)
- `modules/theme.nix` — shared tokens exposed as `self.theme`

### Rules

A few older modules still predate these rules — follow the rules, don't copy exceptions.

1. **One feature per file or directory.** Use a directory when wrapping references sibling files by path.
2. **No `enable` options.** Importing a module enables it.
3. **No `specialArgs`.** Share values through flake attrs (`self.<attr>`).
4. **Host composition lives only in `modules/hosts/<host>/configuration.nix`.**
5. **Prefer the NixOS module's own `pkgs`.** Only use `moduleWithSystem` when `self'`/`inputs'` is needed.
6. **No raw `symlinkJoin` + `wrapProgram`.** If `wrapper-modules` lacks a wrapper, build one with `wlib.modules.default`.
7. **Put runtime deps in `runtimePkgs`** on the wrapper so `nix run .#<name>` works standalone.

### Cross-feature config (`wrapper` options)

Sealed wrapped packages that accept extensions expose a `deferredModule` `wrapper`
option (e.g. `programs.niri.wrapper`, `programs.noctalia.wrapper`). Contributors
inject config without the target naming them; split large contributions into
`<feature>/with/<target>.nix` defining the same `flake.nixosModules.<feature>`
(see `modules/features/noctalia/with/niri.nix`).

- Guard contributions with `lib.optionalAttrs (options.programs.<target> ? wrapper)`
  **inside `config =`** — not `mkIf` (fails eval if absent), not top-level
  (recurses), and check `? wrapper` (not the parent attrset nixpkgs always declares).
- Niri keybinds go under `programs.niri.wrapper.binds`, not `settings.binds`, so
  collisions fail eval; override deliberately with `lib.mkForce`.

### Theme

Read `modules/theme.nix` for available tokens (`self.theme.ui` and
`self.theme.terminal` are intentionally separate). Prefer config that supports
runtime light/dark switching over a single baked color, and use a program's
built-in theme/`themeFile` when one already matches.

## Gotchas

- **Flakes only see git-tracked files.** Run `git add` on new files under `modules/` before building/checking.
- **Wrapped packages ignore the host's `nixpkgs.config`.** `allowUnfree = true` is configured once in `modules/parts.nix`, but per-package flags like `cudaSupport` must still be set on the package itself.
- **Package name != binary name.** Check `mainProgram` if a wrapped binary isn't found.

## Commits

Conventional commits (`feat`, `fix`, `refactor`, `chore`, `docs`), optional scope
(usually the feature name), concise and lowercase; skip the body when the subject
says it all. For `flake.lock` bumps, use `flake-bump` (or match the format in
`modules/features/nushell/scripts/flake-bump.nu`: `chore: bump <inputs>` with
the `rev → rev  date → date` summary body).
