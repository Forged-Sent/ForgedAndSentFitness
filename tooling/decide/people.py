"""Who is asked about a decision question: the people file, a record's own list, and checks.

The maintainer controls one file, ``.github/decision-people.yml``. A record may name its
own people in its optional ``ask`` field, which then replaces the file's routing for that
record; the file's ``always`` names are asked all the same. Every name that is asked is
mentioned in public by the workflow that tells the team a question waits, so a name is
mentioned only when GitHub says it is a collaborator on this repository, or when it is a
team of this repository's own organisation. Anything else is drift: it is listed on the
site under "Needs your attention" and never mentioned.

The file is read with a small reader of its own, not a YAML library: it takes the one
plain form the file is written in and refuses anything else, naming the line.

Python 3.11+, stdlib only. Nothing here writes a file or posts anything.
"""
from __future__ import annotations

import re
from pathlib import Path

PEOPLE = ".github/decision-people.yml"
LISTS = ("default", "always")
MAPS = ("by_contract_or_area", "team_members")
USER = re.compile(r"[A-Za-z0-9](?:[A-Za-z0-9]|-(?=[A-Za-z0-9])){0,38}\Z")
TEAM = re.compile(r"([A-Za-z0-9](?:[A-Za-z0-9]|-(?=[A-Za-z0-9])){0,38})/([A-Za-z0-9][A-Za-z0-9_-]{0,99})\Z")
KEY = re.compile(r"[A-Za-z0-9][A-Za-z0-9._-]{0,99}\Z")
# What a check of one name can find. Only "ok" is ever mentioned.
OK, NOT_COLLABORATOR, OTHER_ORGANISATION, MALFORMED, UNCHECKED, UNLISTED_TEAM = (
    "ok", "not a collaborator on this repository", "a team of another organisation",
    "not a GitHub name or a team", "could not be checked with GitHub",
    "a team the people file does not name")


def is_team(name: str) -> bool:
    return "/" in name


def well_formed(name: str) -> bool:
    return bool(USER.fullmatch(name) or TEAM.fullmatch(name))


def unique(names: list[str]) -> list[str]:
    """Each name once, in the order first given. GitHub names are compared without case."""
    seen, kept = set(), []
    for name in names:
        if name.casefold() not in seen:
            seen.add(name.casefold())
            kept.append(name)
    return kept


def parse(text: str) -> dict:
    """The file's four keys. A line the reader does not know is a ValueError that names it."""
    config: dict = {"default": [], "always": [], "by_contract_or_area": {}, "team_members": {}}
    seen: set[str] = set()
    top, inner = None, None
    for number, raw in enumerate(text.replace("\r\n", "\n").lstrip("﻿").split("\n"), start=1):
        line = raw.rstrip()
        if not line.strip() or line.lstrip().startswith("#"):
            continue

        def fail(why: str):
            raise ValueError(f"{PEOPLE}: line {number}: {why}")

        if "\t" in line:
            fail("a tab; indent with spaces")
        head = re.fullmatch(r"([a-z_]+):(?: (\{\}|\[\]))?", line)
        if head:
            key, empty = head.groups()
            if key not in LISTS + MAPS:
                fail(f"unknown key {key}")
            if key in seen:
                fail(f"{key} is given twice")
            seen.add(key)
            if empty and empty != ("[]" if key in LISTS else "{}"):
                fail(f"{key} is a {'list' if key in LISTS else 'map'}")
            top, inner = (None if empty else key), None
            continue
        item = re.fullmatch(r"  - (\S+)", line)
        if item and top in LISTS:
            config[top].append(item[1])
            continue
        entry = re.fullmatch(r"  (\S+):(?: (\[\]))?", line)
        if entry and top in MAPS:
            if entry[1] in config[top]:
                fail(f"{entry[1]} is given twice")
            config[top][entry[1]] = []
            inner = None if entry[2] else entry[1]
            continue
        deeper = re.fullmatch(r"    - (\S+)", line)
        if deeper and top in MAPS and inner:
            config[top][inner].append(deeper[1])
            continue
        fail("not a line this file takes: a key, '  - name', '  KEY:' or '    - name'")
    for key in LISTS:
        if key not in seen:
            raise ValueError(f"{PEOPLE}: {key}: missing")
    return config


def problems(config: dict, organisation: str) -> list[dict]:
    """Every name the file holds that can never be mentioned, as {'name', 'where', 'why'}."""
    found = []
    for key in LISTS:
        for name in config[key]:
            found += [{"name": name, "where": f"{PEOPLE}: {key}", "why": why}
                      for why in [offline(name, organisation)] if why]
    for area, names in config["by_contract_or_area"].items():
        if not KEY.fullmatch(area):
            found.append({"name": area, "where": f"{PEOPLE}: by_contract_or_area", "why": "not a contract id or an area"})
        for name in names:
            found += [{"name": name, "where": f"{PEOPLE}: by_contract_or_area: {area}", "why": why}
                      for why in [offline(name, organisation)] if why]
    for team, names in config["team_members"].items():
        why = offline(team, organisation) or ("" if is_team(team) else "not a team")
        if why:
            found.append({"name": team, "where": f"{PEOPLE}: team_members", "why": why})
        for name in names:
            member_why = offline(name, organisation) or ("a team cannot be a member" if is_team(name) else "")
            if member_why:
                found.append({"name": name, "where": f"{PEOPLE}: team_members: {team}", "why": member_why})
    return found


def offline(name: str, organisation: str) -> str:
    """What is wrong with a name, as far as can be told without asking GitHub. Empty when nothing."""
    if not well_formed(name):
        return MALFORMED
    if is_team(name) and name.split("/", 1)[0].casefold() != organisation.casefold():
        return OTHER_ORGANISATION
    return ""


def load(root: Path) -> dict:
    """The people file of a checkout. A missing file asks nobody; a malformed one is a ValueError."""
    path = root / PEOPLE
    if not path.is_file():
        return {"default": [], "always": [], "by_contract_or_area": {}, "team_members": {}}
    return parse(path.read_text(encoding="utf-8"))


def listed(value: str) -> list[str]:
    """A record's ``ask`` field: names separated by commas."""
    return [part.strip() for part in (value or "").split(",") if part.strip()]


def asked(config: dict, question: dict) -> list[str]:
    """The names asked about one question, in order, each once.

    ``question`` carries the record's ``ask`` names (empty for a question with no record or a
    record without the field), its ``affects`` and its Atlas item ids.
    """
    own = question.get("ask") or []
    if own:
        names = list(own)
    else:
        names = list(config["default"])
        keys = {key.casefold() for key in [*question.get("affects", []), *question.get("areas", [])]}
        for area, people in config["by_contract_or_area"].items():
            if area.casefold() in keys:
                names += people
    return unique(names + list(config["always"]))


def everyone(config: dict, extra: list[list[str]] = ()) -> list[str]:
    """Every name the file and the given record lists hold, each once."""
    names = list(config["default"]) + list(config["always"])
    for people in config["by_contract_or_area"].values():
        names += people
    for team, members in config["team_members"].items():
        names += [team, *members]
    for people in extra:
        names += people
    return unique(names)


def teams_named(config: dict) -> set[str]:
    """The teams the maintainer's file names anywhere, in lower case."""
    found = {name for name in everyone(config) if is_team(name)}
    return {name.casefold() for name in found}


def check(names: list[str], organisation: str, collaborator, teams: set[str] | None = None) -> dict[str, str]:
    """Each name's state: OK or why it is never mentioned.

    ``collaborator(login)`` asks GitHub whether a person is a collaborator on this repository:
    True, False, or an exception when GitHub could not be asked. The workflow's token cannot
    read an organisation's teams, so a team is mentioned only when it is a team of this
    organisation and the maintainer's people file names it (``teams``, in lower case). A team
    that only a record's ``ask`` names is never mentioned.
    """
    states = {}
    for name in unique(names):
        why = offline(name, organisation)
        if why:
            states[name] = why
        elif is_team(name):
            states[name] = OK if teams is not None and name.casefold() in teams else UNLISTED_TEAM
        else:
            try:
                states[name] = OK if collaborator(name) else NOT_COLLABORATOR
            except Exception:  # noqa: BLE001 - any failure to ask means the name is not mentioned
                states[name] = UNCHECKED
    return states


def state(states: dict[str, str], name: str) -> str | None:
    """A name's state, whatever its case: GitHub names are the same name in any case."""
    folded = name.casefold()
    return next((value for key, value in states.items() if key.casefold() == folded), None)


def to_mention(config: dict, names: list[str], states: dict[str, str]) -> list[str]:
    """Who is mentioned for these names: a team's listed members in place of the team, each once.

    A name whose state is not OK is left out, and so is a listed member whose state is not OK:
    every name passed here, and every member of a team among them, has to have been checked.
    When a team has members listed, only those who are people are mentioned, never the team
    and never a team named among its members, even when none of them may be mentioned.
    """
    out = []
    for name in names:
        if state(states, name) != OK:
            continue
        if name_is_listed_team(config, name):
            out += [person for person in members_of(config, name)
                    if not is_team(person) and state(states, person) == OK]
        else:
            out.append(name)
    return unique(out)


def name_is_listed_team(config: dict, name: str) -> bool:
    return is_team(name) and bool(members_of(config, name))


def members_of(config: dict, team: str) -> list[str]:
    return next((m for name, m in config["team_members"].items() if name.casefold() == team.casefold()), [])
