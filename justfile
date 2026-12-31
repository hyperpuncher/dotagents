set default-list
set indentation := "\t"
set no-cd
set shell := ["bash", "-euo", "pipefail", "-c"]

pi_dir := home_dir() / ".pi/agent"
blob_dir := config_dir() / "blob"
repo_dir := justfile_dir()

# Link AGENTS.md into pi and blob
agents:
	mkdir -p {{ quote(pi_dir) }} {{ quote(blob_dir) }}
	ln -sfn {{ quote(repo_dir / "AGENTS.md") }} {{ quote(pi_dir / "AGENTS.md") }}
	ln -sfn {{ quote(repo_dir / "AGENTS.md") }} {{ quote(blob_dir / "AGENTS.md") }}

# Link prompts into pi
prompts:
	mkdir -p {{ quote(pi_dir / "prompts") }}
	for f in {{ quote(repo_dir / "prompts") }}/*.md; do ln -sfn "$f" {{ quote(pi_dir / "prompts") }}/"$(basename "$f")"; done

# Link a skill into <dir>/.agents/skills/<skill> (defaults to ~)
link skill dir=home_dir():
	test -d {{ quote(repo_dir / "skills" / skill) }}
	mkdir -p {{ quote(dir / ".agents/skills") }}
	ln -sfn {{ quote(repo_dir / "skills" / skill) }} {{ quote(dir / ".agents/skills" / skill) }}

# Remove a skill symlink from <dir>/.agents/skills/<skill> (defaults to ~)
unlink skill dir=home_dir():
	test -L {{ quote(dir / ".agents/skills" / skill) }}
	trash {{ quote(dir / ".agents/skills" / skill) }}
