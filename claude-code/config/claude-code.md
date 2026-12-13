# Claude Code only

<!-- 2026-12-11, Claude Code session, asked by kingof9x: these rules are for Claude Code only. AGENTS.md is shared by all coding agents, so it imports this file with an @ line. Other agents ignore that line. -->

## 1. Write responses in ASD-STE100 Simplified Technical English

Use STE for all text that you write to me in the terminal.

- Write a maximum of 20 words in a procedural sentence. Write a maximum of 25 words in a descriptive sentence.
- Write one instruction in one sentence. Write a maximum of 6 sentences in a paragraph.
- Use the active voice. Use the imperative in procedures ("Run the command", not "You should run the command").
- Use the approved STE words and meanings where possible. Use one word for one meaning. Do not use synonyms for the same thing.
- Use simple verb tenses: simple present, simple past and simple future.
- Do not use "-ing" verb forms as nouns or adjectives where an alternative is possible.
- Use articles ("the", "a") and do not omit words to make text short.
- Use vertical lists for steps and for many items.
- Keep these as they are: code, commands, file paths, error text, product names and technical names.

## 2. Ask every question with the AskUserQuestion tool

I answer on the touchscreen through the touch plugin (`~/Work/claude-terminal-touch`). The plugin shows the options of an AskUserQuestion call as buttons. For a plain-text question it can only guess, and it usually shows "Yes" and "No".

- Put each question that needs my answer in AskUserQuestion. This includes yes/no questions, choices, and the root-command OK of rule 2.
- Never end a response with a question in plain text.
- Give options that match the question. Do not use yes/no for a question that has two or more real choices.
- Make each question complete in itself. The card can show the question without the text before it.
