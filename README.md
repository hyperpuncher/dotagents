# dotagents

## install

```sh
# link AGENTS.md into pi
just agents

# link a skill globally (~/.agents/skills/<skill>)
just link brave-search

# link a skill into a project (<dir>/.agents/skills/<skill>)
just link datastar ../my-project

# unlink
just unlink datastar ../my-project
```

## skills

| skill                                        | description                        |
| -------------------------------------------- | ---------------------------------- |
| [brave-search](skills/brave-search/SKILL.md) | Web search via Brave search engine |
| [chough](skills/chough/SKILL.md)             | Fast ASR CLI tool for transcribing |
| [datastar](skills/datastar/SKILL.md)         | Hypermedia framework               |
| [modern-css](skills/modern-css/SKILL.md)     | Modern native CSS patterns         |
| [scrapling](skills/scrapling/SKILL.md)       | Web scraping                       |
