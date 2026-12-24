# Contributing to feed-readers

## What you need

Xcode 26 or later, for Swift 6.2.

## Build and test

The repository has four packages, in `RSSFeed`, `AtomFeed`, `JSONFeed` and `ScriptFeed`. The `Package.swift` at the top has them all.

Open it in Xcode, choose the `feed-readers-Package` scheme and press ⌘U to run all the tests.

From Terminal:

```sh
swift build --build-tests
swift test
```

For one reader alone, do the same in its folder. There, the scheme has the folder's name.

If the tests don't compile with the Command Line Tools, use Xcode's toolchain: put `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer` in front of the command.

The tests don't need the network. The feeds in them are made up, and so is the website that the tests of `ScriptFeed` serve on your Mac: don't copy real articles into a test.

## Code

`CLAUDE.md` says how the repository is put together, and has the rules of the code. If a change alters public behavior, update `README.md` in the same pull request.

## Branches and pull requests

- `main` accepts changes only through a pull request. Nobody pushes to it.
- Start each change on a new branch from the latest `main`. Give the branch a short name that says what it changes, such as `atom-dates`. Don't give it the name of a folder: git commands can't tell the two apart.
- Open a pull request. The template asks for a summary, the changes, a test plan and notes.
- A change that needs another change that is not merged yet can start from that change's branch. Set the base of its pull request to that branch. Merge such a stack in order, from the bottom, with **Create a merge commit**. A squash or a rebase merge makes new commits, and the next pull request of the stack does not have them.
- After the merge, delete the branch.

## Commits

- Write the subject as an instruction, such as "Add the AtomFeed package", in 72 characters or fewer.
- Each commit shows its email address to everyone who can read the repository. To keep your own address private, use the noreply address that GitHub gives you: turn on **Keep my email addresses private** in the email settings of your GitHub account, and set that address with `git config user.email`. With that setting, merges in the browser use it too.

## Editor settings

`.editorconfig` gives the style of the files: 4 spaces in Swift, 2 in JSON, and a newline at the end of each file. Xcode 16 and later follow it.

## Working notes

Git ignores `docs/superpowers`. Designs and plans that you write while you work can stay there, on your Mac.
