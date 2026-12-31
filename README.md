# dotagents

my personal agent instructions, prompts, and skills.

## install

```sh
# link AGENTS.md into pi (~/.pi/agent/) and blob (~/.config/blob/)
just agents

# link prompts into pi (~/.pi/agent/prompts/)
just prompts

# link a skill globally (~/.agents/skills/<skill>)
just link image-gen

# link a skill into a project (<dir>/.agents/skills/<skill>)
just link native ../my-project

# unlink
just unlink native ../my-project
```

## skills

| skill                                  | description                                                   |
| -------------------------------------- | ------------------------------------------------------------- |
| [image-gen](skills/image-gen/SKILL.md) | generate images locally with the `image` CLI and Krea 2 Turbo |
| [native](skills/native/SKILL.md)       | build, test, and package native Odin + Clay + SDL3 apps       |
