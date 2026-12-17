# Contributing

Thank you for wanting to. Small pull requests are the easiest to take: fork, branch and open one. For something large, open an issue first.

## Get going

`make test` needs Quickshell, Python 3, git and Qt 6's `qmllint` and `qmltestrunner` (`qt6-declarative` on Arch). It does not open the island and needs no hardware; GitHub runs it on every pull request.

```sh
qs -p .          # run it from the clone; it reloads as you save
make test        # before you send anything
make doctor      # what your machine has and lacks
qs log -p .      # what it complains about
```

Stop the installed one first (`qs kill -c island-shell`), or you will see two islands. [How it is built](docs/architecture.md) has the map and the traps.

## Style

- Code, comments and commit messages in English. Comments say *why*.
- Every text on screen goes through `shell.tr("…")`.
- Sizes and times come from `qml/tokens.js`; colours from `shell`.
- Pure logic goes in `qml/logic.js`, with its test in `tests/qml`.
- No new dependency unless it is optional and the island works without it.

## Add a language

1. In `qml/i18n.js`, add its code to `languages` and a table like the Spanish one. English is the key, so nothing else changes.
2. Add the code to `languages` in `qml/config.js` as well.
3. What you leave out stays in English.

## Add a brand of earbuds

[This page](docs/earbuds.md#adding-a-brand) has the format and the steps. Never send real device addresses, in code or in issues.

## Report a problem

Say what you did, what you expected and what happened, with the output of `make doctor` and `qs log -c island-shell`. Read them first and remove what you would rather not share: names of networks and devices can be in there.

A security fault is told [in private](.github/SECURITY.md), not in an issue.
