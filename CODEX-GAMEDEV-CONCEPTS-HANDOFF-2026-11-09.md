# StoryForge: Codex game-development tooling and character-concept handoff

Date: 2026-11-09 (America/Chicago). Prepared for Claude from this Codex session and checked against local files.

## Read this first

The requested tooling is installed, and all **35 races have a realistic character concept sheet**. These are proposed visual references for future modeling. This session did not convert them into meshes, rig them, or integrate them into the running game.

**The new assets and project kit live in `/home/daripper/Projects/storyforge-art`, branch `art/characters`.** They are currently untracked and uncommitted. The canonical `/home/daripper/Projects/storyforge` checkout is on `main` and does not contain these new assets. This report is copied into both checkouts so either Claude entry point can find the handoff. Do not infer that files have been merged, pushed, or published.

## What the user requested

1. Find useful Codex game-development plugins, skills, and agents for StoryForge's Godot engine.
2. Install two helpful plugins plus Setcode GameDev Skills, Codex GameDev Kit, and Game Studio Skill Pack.
3. Read the Claude session originally associated with Oracle Free Tier setup to recover StoryForge context.
4. Locate realistic character reference pictures, then create them for all races.
5. Fix a hook failure. This remains unresolved; see the dedicated section below.
6. Write this handoff for Claude.

## Context recovered from Claude history

The matching local Claude session is `6af3c5e8-f54c-42c7-bb38-55d615da2a13`, under `~/.claude/projects/-home-daripper/`. It began with Oracle Free Tier, then the user explicitly shelved Oracle and pivoted to game-development skills and StoryForge. No Oracle provisioning was performed by this Codex session.

The latest relevant user request in that history was: “yes, then lets add details to the new models and make the world more detailed and realistic.”

Live Git inspection found the camera fix already committed at `522f4f0` on `art/characters`: `fix(godot): Tabletop zoom never worked (orthographic camera); closer default`. It connects zoom to `Camera3D.size` for the orthographic camera and changes the default size from 20 to approximately 8. That fix predates this session; it is not a change made by Codex here. Its commit describes measurements and tests, but those game checks were not rerun during this tooling/concept session.

## Installed tooling

### Codex plugins

Both entries are enabled in `/home/daripper/.codex/config.toml` and were confirmed installed by the Codex plugin CLI during installation:

| Plugin | Version | Purpose |
| --- | --- | --- |
| `godot-mini-game-builder@agentic-gamedev-skills` | 0.1.1 | Godot scaffolding, headless workflows, procedural audio, mini-game design |
| `gameplay-debugging-toolkit@agentic-gamedev-skills` | 0.1.2 | Game-state divergence, repair verification, implementation coverage, gameplay invariants |

Source: https://github.com/abagames/agentic-gamedev-skills . Marketplace source is registered in Codex.

The initially considered IvanMurzak Godot MCP plugin was **not installed**. Its inspected setup requires a .NET Godot editor, a C# project, and an ai-game.dev account; StoryForge's inspected project is GDScript. No new cloud account or editor MCP connection was configured.

### Personal Codex skills

Installed into `/home/daripper/.codex/skills/`:

- Setcode's three complete skill folders: `game-designer`, `godot-gamedev`, `blender-game-assets`. Source: https://github.com/setcodes/gamedev-skills . Installing the Blender skill did not install or configure Blender Lab MCP.
- All **41** `gamedev-*` skills from Game Studio Skill Pack. Source: https://github.com/bindaksu/gamedev-skills , branch `master`. Includes narrative, technical art, UI/UX, combat, Android, optimization, QA, and production roles.

The official skill installer initially failed for Game Studio when using its default `main` ref. Retrying with the actual `master` branch succeeded. There were no destination-name collisions before installation.

These are Codex personal installs. They were not additionally installed into `~/.claude/skills`; Claude can inspect the files directly, but do not assume Claude automatically loads them.

### Project-local Codex GameDev Kit

Source: https://github.com/IlyasGameDev/codex-gamedev-kit . Installed version recorded by the kit: 1.0.0.

Target: `/home/daripper/Projects/storyforge-art/godot/`.

The kit installer reported **680 file changes**, adding **74 skills**, **49 roles**, and **49 native Codex agent definitions**, plus scripts, reference docs, templates, and studio evaluation files. Existing game scripts and assets were not edited by the installer. New paths include:

- `godot/AGENTS.md`
- `godot/.agents/skills/`
- `godot/.codex/` (agent definitions, role guides, config, rules, hooks, helpers)
- `godot/docs/`, `godot/project.yaml`, `godot/studio-tests/`, `godot/tools/`
- `godot/.gitignore`, `godot/.gitattributes`

`tools/studio.py doctor` found Python, Git, Bash, Codex, and jq. It did not detect the engine in the kit source checkout. `tools/studio.py validate` passed its static structure and shell-syntax checks. This is not evidence that kit workflows, all agents, or hooks ran successfully against StoryForge.

The kit still needs project configuration/adoption. The inspected `godot/AGENTS.md` retained template technology placeholders. Its documented entry points are `$setup-engine` and `$help`; optional hooks require review/trust in Codex `/hooks`. This session did not approve optional kit hooks. Read the installed instructions and runtime docs before using the kit. Keep the existing project architecture and Godot 4.6 setting as the source of truth.

## Character concepts: complete set

Authoritative output directory:

`/home/daripper/Projects/storyforge-art/docs/concepts/characters/`

- [Browsable gallery](/home/daripper/Projects/storyforge-art/docs/concepts/characters/index.html)
- [Generation manifest](/home/daripper/Projects/storyforge-art/docs/concepts/characters/generation-status.json): names, families, filenames, dimensions, hashes, and original generation locations where recorded.
- [Initial prompt set](/home/daripper/Projects/storyforge-art/docs/concepts/characters/prompts.json)
- [Remaining 33 prompts](/home/daripper/Projects/storyforge-art/docs/concepts/characters/remaining-prompts.json)

Created using the built-in image-generation tool. All **35 distinct PNGs are 1536 × 1024**, approximately **85.3 MiB total**. Each sheet contains front, side, and back character views plus face/material/equipment studies. Ashenborn and Bloodweaver were created first; the remaining 33 followed. The original Ironveil attempt was blocked by the image service; a later neutral mechanical-design prompt succeeded. Ironveil is included in the completed set.

Visual direction: realistic fantasy materials, readable silhouettes, neutral studio lighting, and modeling-reference layouts. The descriptions were grounded in `src/storyforge/core/character_factory.py` race names, family, prior form, flavor, armor, and equipment. They also include artistic interpretations. Generated annotations and added costume details are proposals, not canonical lore. Use the source definitions to resolve conflicts. Turnaround drawings may contain view-to-view inconsistencies and need an artist's interpretation before building exact geometry.

Existing `godot/assets/characters/*.png` files are the older placeholder illustrations. They were not replaced. The concept gallery is under docs rather than runtime assets.

### Inventory

| Family | Race | Concept file |
| --- | --- | --- |
| Cosmic | Embervein | [embervein-v1.png](/home/daripper/Projects/storyforge-art/docs/concepts/characters/embervein-v1.png) |
| Cosmic | Iron-Locust | [iron-locust-v1.png](/home/daripper/Projects/storyforge-art/docs/concepts/characters/iron-locust-v1.png) |
| Cosmic | Nullshade | [nullshade-v1.png](/home/daripper/Projects/storyforge-art/docs/concepts/characters/nullshade-v1.png) |
| Cosmic | Riftwalker | [riftwalker-v1.png](/home/daripper/Projects/storyforge-art/docs/concepts/characters/riftwalker-v1.png) |
| Cosmic | Voidwraith | [voidwraith-v1.png](/home/daripper/Projects/storyforge-art/docs/concepts/characters/voidwraith-v1.png) |
| Primal | Cinderkin | [cinderkin-v1.png](/home/daripper/Projects/storyforge-art/docs/concepts/characters/cinderkin-v1.png) |
| Primal | Deep-Tyrant | [deep-tyrant-v1.png](/home/daripper/Projects/storyforge-art/docs/concepts/characters/deep-tyrant-v1.png) |
| Primal | Grimcrow | [grimcrow-v1.png](/home/daripper/Projects/storyforge-art/docs/concepts/characters/grimcrow-v1.png) |
| Primal | Solar-Lord | [solar-lord-v1.png](/home/daripper/Projects/storyforge-art/docs/concepts/characters/solar-lord-v1.png) |
| Primal | Thornmimic | [thornmimic-v1.png](/home/daripper/Projects/storyforge-art/docs/concepts/characters/thornmimic-v1.png) |
| Eldritch | Bloodweaver | [bloodweaver-v1.png](/home/daripper/Projects/storyforge-art/docs/concepts/characters/bloodweaver-v1.png) |
| Eldritch | Bonedrifter | [bonedrifter-v1.png](/home/daripper/Projects/storyforge-art/docs/concepts/characters/bonedrifter-v1.png) |
| Eldritch | Chaosling | [chaosling-v1.png](/home/daripper/Projects/storyforge-art/docs/concepts/characters/chaosling-v1.png) |
| Eldritch | Dreamhusk | [dreamhusk-v1.png](/home/daripper/Projects/storyforge-art/docs/concepts/characters/dreamhusk-v1.png) |
| Eldritch | Mindspider | [mindspider-v1.png](/home/daripper/Projects/storyforge-art/docs/concepts/characters/mindspider-v1.png) |
| Mechanical | Cinderplate | [cinderplate-v1.png](/home/daripper/Projects/storyforge-art/docs/concepts/characters/cinderplate-v1.png) |
| Mechanical | Forgespawn | [forgespawn-v1.png](/home/daripper/Projects/storyforge-art/docs/concepts/characters/forgespawn-v1.png) |
| Mechanical | Hexgear | [hexgear-v1.png](/home/daripper/Projects/storyforge-art/docs/concepts/characters/hexgear-v1.png) |
| Mechanical | Ironveil | [ironveil-v1.png](/home/daripper/Projects/storyforge-art/docs/concepts/characters/ironveil-v1.png) |
| Mechanical | Wirewraith | [wirewraith-v1.png](/home/daripper/Projects/storyforge-art/docs/concepts/characters/wirewraith-v1.png) |
| Humanoid | Ashcrown | [ashcrown-v1.png](/home/daripper/Projects/storyforge-art/docs/concepts/characters/ashcrown-v1.png) |
| Humanoid | Ashenborn | [ashenborn-v1.png](/home/daripper/Projects/storyforge-art/docs/concepts/characters/ashenborn-v1.png) |
| Humanoid | Coreborn | [coreborn-v1.png](/home/daripper/Projects/storyforge-art/docs/concepts/characters/coreborn-v1.png) |
| Humanoid | Duskweft | [duskweft-v1.png](/home/daripper/Projects/storyforge-art/docs/concepts/characters/duskweft-v1.png) |
| Humanoid | Emberpact | [emberpact-v1.png](/home/daripper/Projects/storyforge-art/docs/concepts/characters/emberpact-v1.png) |
| Humanoid | Fallenlight | [fallenlight-v1.png](/home/daripper/Projects/storyforge-art/docs/concepts/characters/fallenlight-v1.png) |
| Humanoid | Fractureline | [fractureline-v1.png](/home/daripper/Projects/storyforge-art/docs/concepts/characters/fractureline-v1.png) |
| Humanoid | Glitchkin | [glitchkin-v1.png](/home/daripper/Projects/storyforge-art/docs/concepts/characters/glitchkin-v1.png) |
| Humanoid | Hollowsong | [hollowsong-v1.png](/home/daripper/Projects/storyforge-art/docs/concepts/characters/hollowsong-v1.png) |
| Humanoid | Ironfast | [ironfast-v1.png](/home/daripper/Projects/storyforge-art/docs/concepts/characters/ironfast-v1.png) |
| Humanoid | Scaleworn | [scaleworn-v1.png](/home/daripper/Projects/storyforge-art/docs/concepts/characters/scaleworn-v1.png) |
| Humanoid | Splitblood | [splitblood-v1.png](/home/daripper/Projects/storyforge-art/docs/concepts/characters/splitblood-v1.png) |
| Humanoid | Thornweft | [thornweft-v1.png](/home/daripper/Projects/storyforge-art/docs/concepts/characters/thornweft-v1.png) |
| Humanoid | Veilborn | [veilborn-v1.png](/home/daripper/Projects/storyforge-art/docs/concepts/characters/veilborn-v1.png) |
| Humanoid | Warpbred | [warpbred-v1.png](/home/daripper/Projects/storyforge-art/docs/concepts/characters/warpbred-v1.png) |

## Verification actually performed

- Re-read the live race definitions and generation manifest; coverage is 35/35: Cosmic 5, Primal 5, Eldritch 5, Mechanical 5, Humanoid 15.
- Decoded/verified all 35 files with Pillow; checked PNG signatures and dimensions.
- Checked SHA-256 uniqueness: all 35 image files are distinct. Hashes are recorded in the manifest.
- Checked that every local gallery image and link target exists.
- Rechecked personal Game Studio skill count (41), kit skill count (74), native agent count (49), and the two plugin `enabled = true` settings.
- Inspected Git state of the main, art, character-detail, and world-detail checkouts.
- No game test suite, Godot playtest, Android build, device installation, mesh validation, or runtime performance test was run for this concept-art task.

## Existing parallel work: preserve it

These changes predate this Codex concept/tooling work and were inspected read-only. They are not evidence of completed or validated implementation:

| Checkout | Branch / base | Observed local progress |
| --- | --- | --- |
| `/home/daripper/Projects/storyforge` | `main`, `15a3117` | Clean before this handoff report was added |
| `/home/daripper/Projects/storyforge-art` | `art/characters`, `522f4f0` | This session's untracked concepts and kit files; this report |
| `/home/daripper/Projects/storyforge-chardetail` | `art/character-details`, base `522f4f0` | Modified add-on import metadata and untracked `godot/tests/visual/details_sheet.gd` |
| `/home/daripper/Projects/storyforge-world` | `art/world-detail`, base `522f4f0` | Uncommitted edits in `ModelLibrary.gd`, `RaceMini.gd`, `Tabletop.gd`, `characters/character_model.gd`, and `tests/visual/tabletop_shot.gd`; new materials, PBR textures, shaders, and `scripts/world/`; add-on import metadata changes |

Recheck these worktrees before editing. They may belong to an ongoing Claude pass. Do not reset, clean, overwrite, or automatically merge their changes. This session did not review their implementation quality, run their tests, or incorporate them into the concept work.

## Hook failure: unresolved

The user reported a hook failure, but did not provide its exact error text. This session inspected global Codex hooks, Ponytail hooks, daemon diagnostics, and logs. Global hooks invoke hcom; Ponytail's entry commands reference `CLAUDE_PLUGIN_ROOT`.

A standalone diagnostic with an empty input object found:

- `hcom codex-userpromptsubmit` exited 0.
- The Ponytail entry command, when run without `CLAUDE_PLUGIN_ROOT`, exited 1 with `TypeError: Cannot read properties of undefined (reading 'split')`.

That reproduction is a **possible failure mode**, not proof of the user's actual hook failure: the diagnostic did not establish which environment variables Codex supplies to the failing hook. Daemon stderr also showed ignored `hcom_codex_cli_version` / `hcom_hook_definition_hash` settings. These warnings were observed, not fixed or proven causal.

**No hook files, trust settings, or hook permissions were changed.** A request for the exact displayed error is pending. Confirm the failing hook and reproduce its real input/environment before patching it; do not disable unrelated hooks or declare this fixed.

## Suggested continuation

1. Open the gallery with the user and choose which proposed designs should guide actual models; resolve lore and turnaround inconsistencies.
2. Inspect the existing character-detail and world-detail work before deciding what remains to implement.
3. Configure/adopt the project kit using the real Godot project, without replacing existing StoryForge architecture or treating template defaults as project facts.
4. For approved model changes, build/rig/animate assets and verify them both close up and at tabletop/phone scale. The previous tiny-character issue makes actual screen-space readability relevant.
5. Finish diagnosing the reported hook failure when its actual error is available.
6. Review the approximately 85 MiB concept collection and the 680-file kit addition before staging. Nothing from this session has been committed, pushed, merged, or released.
