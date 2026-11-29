# Working together with Git

Git keeps a full history of the project, and GitHub holds the shared copy.
Each of us has our own copy on our own computer. We trade changes through
GitHub: you **push** your changes up, the other person **pulls** them down.

The easiest app for this is **GitHub Desktop** (free, https://desktop.github.com).
Everything below works the same there; the button names are in brackets.

## The daily loop

1. **Pull before you start** [Fetch origin, then Pull origin].
   Why: you start from the newest version, so your work sits on top of your
   friend's instead of next to it. Most conflicts come from skipping this.
2. **Work in Godot** as usual.
3. **Commit in small pieces** [write a summary, then Commit to main].
   A commit is a save point with a note. "Add furnace smoke particles" is a
   good note; "stuff" is not. Small commits are easy to undo one by one.
4. **Push when something works** [Push origin].
   Why: the longer your changes stay only on your machine, the more the two
   copies drift apart and the harder they are to combine.

## Scene files merge badly: claim before you edit

Godot `.tscn` (scenes) and `.tres` (resources) are text, but they are full of
ids and numbers that Godot rewrites when you save. If you both edit
`main.tscn` on the same day, Git often can't combine the two versions, and
fixing it by hand is painful.

So, the house rule:

- **Tell each other which scene you're working in** ("I'm in mine.tscn today").
- Only one person edits a given `.tscn` at a time. Scripts (`.gd`) are much
  safer to edit in parallel, since Git merges code line by line.
- Splitting things into small scenes (like `ore_node.tscn`, `furnace.tscn`)
  helps a lot: two people can work on two scenes without touching each other.

## If Git says there's a conflict

It means you both changed the same part of the same file. Don't panic and
don't force anything. For a scene file the simplest fix is usually to keep one
person's version ("use mine" / "use theirs" in GitHub Desktop), then redo the
other person's change in the editor. Ask before discarding someone's work.

## What is NOT in the repo (on purpose)

- `.godot/` is Godot's cache. It rebuilds itself when you open the project.
  The first open after cloning takes a bit longer while it re-imports.
- Exported builds (`.exe`, `.dmg`, `.pck`...). They're made from the project.
- `.import` files ARE in the repo: they hold each asset's import settings.

Use **Godot 4.7** on both machines. Opening the project in a different version
can rewrite many files at once and cause conflicts everywhere.
