"""Tests for the WORK.md board view and HOME focus note generator."""
from pathlib import Path
from tempfile import TemporaryDirectory
import json
import subprocess
import unittest

import work_board
from work_board import (BOARD, FOCUS, GENERATED, HOME, LANES, WORK, WorkBoardError, by_lane,
                        parse_work, problems, refresh, render_board, render_focus,
                        render_unreadable, views, write)

HEADER = "| State | Work | Owner | Blocker / next action |\n|---|---|---|---|\n"
SAMPLE = "| {state} | [Sample task](handoffs/sample.md) | Tester | {action} |\n"
BASE_ROWS = (
    "| Active | [Review gate](PR-STATUS.md) | Maintainer | Verify the hosted route |\n"
    "| Ready | Native hosts | Flutter builder | Open the focused PR |\n"
    "| Blocked | Durable completion | Flutter builder | First slice is not merged. "
    "Unblocks when the storage contract merges |\n"
    "| Later | Firebase DEV | Maintainer | Design deny-by-default rules |\n"
)
HOME_PAGE = "# Home\n\n## Do this next\n\n![[WORK-FOCUS]]\n\n## Where to go\n"

# The layout on the unpublished dashboard refresh: sections instead of one table.
SECTIONED = """# Work board

## Now

| Step | What a man can see when it is done | State | Branch or PR | Next action |
|---|---|---|---|---|
| Decisions | Nothing yet | **Done** | branch `x` | None |
| CI accepts images | Nothing yet | **Done** | [#54](https://example.test/54) | — |
| Native hosts | The app builds | **Next** | no PR yet | Run prompt [P03](../reviews/P03.md) |
| S0 Design | The app opens | **In progress** | — | Run prompt P04 |

## Later

| Step | What a man can see when it is done | Prompt |
|---|---|---|
| S2 Private journal | Saves to a journal | [P06](../reviews/P06.md) |

## Paused

| Work | Why | Resume when |
|---|---|---|
| Hosted AI review gate | It guards an app with almost no code | S4 adds sign-in |

## How to update this page

- Starting a row: set State to **In progress**.
"""


def work(rows: str) -> str:
    return "# Active work\n\nIntro with a [link](PR-STATUS.md).\n\n" + HEADER + rows + "\nFooter.\n"


def lane_titles(cards) -> dict:
    return {lane: [c.plain_title for c in items] for lane, items in by_lane(cards).items()}


class ParseTest(unittest.TestCase):
    def test_each_state_maps_to_exactly_one_lane(self):
        wanted = {"Ready": "Next", "Next": "Next", "Active": "In progress",
                  "In progress": "In progress", "Blocked": "Waiting", "Paused": "Waiting",
                  "Waiting": "Waiting", "Decision needed": "Waiting", "Review": "Waiting",
                  "Completed": "Done", "Done": "Done", "Later": "Later", "Deferred": "Later"}
        self.assertEqual({s.lower() for s in wanted}, set(work_board.STATE_LANES))
        for state, lane in wanted.items():
            cards = parse_work(work(SAMPLE.format(state=state, action="Do the thing")))
            self.assertEqual([c.lane for c in cards], [lane], state)
            self.assertIn(lane, LANES)

    def test_bold_and_case_do_not_change_the_lane(self):
        cards = parse_work(work(SAMPLE.format(state="**ready**", action="Go")))
        self.assertEqual(cards[0].lane, "Next")

    def test_unknown_state_is_an_error_not_a_dropped_card(self):
        with self.assertRaises(WorkBoardError) as caught:
            parse_work(work(SAMPLE.format(state="Someday", action="Go")))
        self.assertIn("Someday", str(caught.exception))
        self.assertIn("Sample task", str(caught.exception))

    def test_duplicate_title_is_an_error(self):
        row = SAMPLE.format(state="Ready", action="Go")
        with self.assertRaises(WorkBoardError) as caught:
            parse_work(work(row + row))
        self.assertIn("each work item needs one row", str(caught.exception))

    def test_ready_or_active_row_needs_a_next_action(self):
        for state in ("Ready", "Active"):
            with self.assertRaises(WorkBoardError):
                parse_work(work(SAMPLE.format(state=state, action="—")))

    def test_waiting_row_needs_a_reason(self):
        with self.assertRaises(WorkBoardError) as caught:
            parse_work(work(SAMPLE.format(state="Blocked", action="")))
        self.assertIn("waiting but gives no reason", str(caught.exception))

    def test_waiting_reason_and_unblock_condition_are_separated(self):
        card = by_lane(parse_work(work(BASE_ROWS)))["Waiting"][0]
        self.assertEqual(card.reason, "First slice is not merged")
        self.assertEqual(card.unblock, "the storage contract merges")
        text = render_board([card])
        self.assertIn("**Waiting on:** First slice is not merged", text)
        self.assertIn("**Unblocks when:** the storage contract merges", text)

    def test_tables_without_a_work_column_are_not_cards(self):
        legend = "\n| WORK state | Lane |\n|---|---|\n| Ready | Next |\n"
        self.assertEqual(len(parse_work(work(BASE_ROWS) + legend)), 4)

    def test_state_table_without_a_title_column_is_an_error(self):
        with self.assertRaises(WorkBoardError):
            parse_work("| State | Owner |\n|---|---|\n| Ready | Me |\n")

    def test_escaped_pipe_and_line_break_are_safe_on_a_card(self):
        cards = parse_work(work("| Ready | A \\| B | Me | First<br>second |\n"))
        self.assertEqual(cards[0].plain_title, "A | B")
        self.assertEqual(cards[0].next_action, "First; second")

    def test_advanced_tables_formatting_keeps_links_and_states(self):
        plain = work(BASE_ROWS)
        rows = [work_board._split_row(l) for l in (HEADER + BASE_ROWS).splitlines()]
        widths = [max(len(r[i]) for r in rows) for i in range(4)]
        padded = "\n".join(
            "| " + " | ".join(("-" * w if set(c) == {"-"} else c.ljust(w))
                              for c, w in zip(r, widths)) + " |" for r in rows)
        formatted = "# Active work\n\n" + padded + "\n"
        self.assertNotEqual(plain, formatted)
        self.assertEqual([(c.title, c.lane, c.state, c.owner, c.next_action, c.reason, c.unblock)
                          for c in parse_work(plain)],
                         [(c.title, c.lane, c.state, c.owner, c.next_action, c.reason, c.unblock)
                          for c in parse_work(formatted)])
        self.assertIn("[Review gate](PR-STATUS.md)", [c.title for c in parse_work(formatted)])
        self.assertEqual(render_board(parse_work(plain)), render_board(parse_work(formatted)))

    def test_sectioned_layout_maps_sections_and_states(self):
        self.assertEqual(lane_titles(parse_work(SECTIONED)), {
            "Next": ["Native hosts"],
            "In progress": ["S0 Design"],
            "Waiting": ["Hosted AI review gate"],
            "Done": ["Decisions", "CI accepts images"],
            "Later": ["S2 Private journal"],
        })
        lanes = by_lane(parse_work(SECTIONED))
        waiting = lanes["Waiting"][0]
        self.assertEqual((waiting.reason, waiting.unblock),
                         ("It guards an app with almost no code", "S4 adds sign-in"))
        self.assertEqual(lanes["Next"][0].ref, "no PR yet")
        self.assertEqual(lanes["In progress"][0].ref, "")
        self.assertEqual(lanes["Later"][0].prompt, "[P06](../reviews/P06.md)")

    def test_sectioned_cards_show_branch_prompt_and_done_note(self):
        board = render_board(parse_work(SECTIONED))
        self.assertIn("- [ ] **Native hosts**\n\t**Next:** Run prompt [P03](../reviews/P03.md)\n"
                      "\t**Branch or PR:** no PR yet\n\t[Edit this row in WORK](WORK.md)\n", board)
        self.assertIn("- [ ] **S2 Private journal**\n\t**Prompt:** [P06](../reviews/P06.md)\n", board)
        self.assertIn("- [x] **Decisions**\n\t**Branch or PR:** branch `x`\n", board)
        done = render_board(parse_work(work(SAMPLE.format(state="Completed", action="See the ADR"))))
        self.assertIn("**Note:** See the ADR", done)
        self.assertNotIn("State in WORK", board)
        review = render_board(parse_work(work(SAMPLE.format(state="Review", action="Codex review"))))
        self.assertIn("**State in WORK:** Review", review)
        self.assertIn("- [x] **CI accepts images**\n"
                      "\t**Branch or PR:** [#54](https://example.test/54)\n", board)

    def test_sectioned_focus_names_the_branch_and_rebases_links(self):
        focus = render_focus(parse_work(SECTIONED), for_home=True)
        self.assertIn("> **Run prompt P04**", focus)
        self.assertIn("> Task: S0 Design · Lane: In progress", focus)
        self.assertIn("- **Next** · Native hosts (Branch or PR: no PR yet): "
                      "Run prompt [P03](reviews/P03.md)", focus)

    def test_table_under_an_unmapped_heading_without_state_is_an_error(self):
        text = "## Ideas\n\n| Work | Owner |\n|---|---|\n| Thing | Me |\n"
        with self.assertRaises(WorkBoardError) as caught:
            parse_work(text)
        self.assertIn("Ideas", str(caught.exception))


class BoardFormatTest(unittest.TestCase):
    def test_all_five_lanes_always_appear_in_order(self):
        for text in (work(""), work(BASE_ROWS)):
            board = render_board(parse_work(text))
            headings = [l[3:] for l in board.splitlines() if l.startswith("## ")]
            self.assertEqual(headings, list(LANES))

    def test_empty_board_matches_the_plugin_serialisation(self):
        self.assertEqual(render_board([]), (
            "---\n\nkanban-plugin: board\nview-of: WORK.md\n"
            "update-by: edit WORK.md; live_status.py remakes this file, which is never committed\n"
            "\n---\n\n"
            "## Next\n\n\n\n"
            "## In progress\n\n\n\n"
            "## Waiting\n\n\n\n"
            "## Done\n\n**Complete**\n\n\n"
            "## Later\n\n\n\n"
            "\n\n%% kanban:settings\n```\n"
            '{"kanban-plugin":"board","list-collapse":[false,false,false,false,false],'
            '"show-checkboxes":false,"show-add-list":false,"show-archive-all":false}'
            "\n```\n%%"))

    def test_card_carries_title_next_action_owner_and_source_link(self):
        board = render_board(parse_work(work(SAMPLE.format(state="Ready", action="Open the PR"))))
        self.assertIn("- [ ] **[Sample task](handoffs/sample.md)**\n\t**Next:** Open the PR\n"
                      "\t**Owner:** Tester\n\t[Edit this row in WORK](WORK.md)\n", board)

    def test_done_cards_are_checked_and_others_are_not(self):
        board = render_board(parse_work(work(
            SAMPLE.format(state="Completed", action="") + "| Ready | Other | Me | Go |\n")))
        self.assertIn("**Complete**\n- [x] **[Sample task](handoffs/sample.md)**", board)
        self.assertIn("- [ ] **Other**", board)
        self.assertEqual(board.count("- [x]"), 1)

    def test_settings_footer_is_valid_json_with_one_collapse_flag_per_lane(self):
        board = render_board([])
        payload = board.split("%% kanban:settings\n```\n")[1].split("\n```\n%%")[0]
        settings = json.loads(payload)
        self.assertEqual(settings["kanban-plugin"], "board")
        self.assertEqual(len(settings["list-collapse"]), len(LANES))

    def test_no_trailing_whitespace_for_git_diff_check(self):
        for line in render_board(parse_work(work(BASE_ROWS))).splitlines():
            self.assertEqual(line, line.rstrip(), repr(line))

    def test_rendering_is_deterministic(self):
        text = work(BASE_ROWS)
        self.assertEqual(render_board(parse_work(text)), render_board(parse_work(text)))
        self.assertEqual(render_focus(parse_work(text)), render_focus(parse_work(text)))


class TransitionTest(unittest.TestCase):
    """Next -> In progress -> Waiting -> In progress -> Done, regenerating each time."""

    def test_each_transition_moves_exactly_one_card(self):
        steps = [("Ready", "Start the task", "Next"),
                 ("Active", "Finish the draft", "In progress"),
                 ("Blocked", "Review is pending. Unblocks when the maintainer answers", "Waiting"),
                 ("Active", "Apply the answer", "In progress"),
                 ("Completed", "", "Done")]
        previous = None
        for state, action, lane in steps:
            cards = parse_work(work(BASE_ROWS + SAMPLE.format(state=state, action=action)))
            titles = lane_titles(cards)
            self.assertIn("Sample task", titles[lane], state)
            everywhere = [t for items in titles.values() for t in items]
            self.assertEqual(everywhere.count("Sample task"), 1, "duplicated or lost")
            self.assertEqual(len(everywhere), 5, "a card was lost or added")
            board = render_board(cards)
            self.assertEqual(board.count("Sample task"), 1)
            if lane == "Waiting":
                self.assertIn("**Waiting on:** Review is pending", board)
                self.assertIn("**Unblocks when:** the maintainer answers", board)
            if previous is not None:
                moved = [t for l in LANES for t in set(previous[l]) ^ set(titles[l])]
                self.assertEqual(set(moved), {"Sample task"}, "another card moved")
                others = {l: [t for t in titles[l] if t != "Sample task"] for l in LANES}
                before = {l: [t for t in previous[l] if t != "Sample task"] for l in LANES}
                self.assertEqual(others, before)
            previous = titles

    def test_deferred_work_lands_in_later(self):
        cards = parse_work(work(SAMPLE.format(state="Deferred", action="Revisit after launch")))
        self.assertEqual(lane_titles(cards)["Later"], ["Sample task"])


class FocusTest(unittest.TestCase):
    def test_recommends_first_in_progress_then_next(self):
        focus = render_focus(parse_work(work(BASE_ROWS)))
        self.assertIn("> **Verify the hosted route**", focus)
        self.assertIn("Task: [Review gate](PR-STATUS.md) · Owner: Maintainer · "
                      "Lane: In progress", focus)
        self.assertIn("- **Next** · Native hosts (Owner: Flutter builder): Open the focused PR",
                      focus)
        self.assertIn("Board now: Next 1 · In progress 1 · Waiting 1 · Done 0 · Later 1.", focus)

    def test_falls_back_to_first_next_item(self):
        focus = render_focus(parse_work(work("| Ready | Native hosts | Me | Open the PR |\n")))
        self.assertIn("> **Open the PR**", focus)
        self.assertNotIn("Also ready", focus)

    def test_shows_at_most_three_ready_or_active_items(self):
        rows = "".join(f"| Ready | Task {n} | Me | Step {n} |\n" for n in range(1, 6))
        focus = render_focus(parse_work(work(rows)))
        self.assertEqual(sum(f"Task {n}" in focus for n in range(1, 6)), 3)
        self.assertIn("2 more ready or active items", focus)

    def test_no_next_action_points_to_the_board_for_triage(self):
        cards = parse_work(work("| Later | Firebase DEV | Me | Design rules |\n"))
        self.assertIn("Nothing is marked Next or In progress", render_focus(cards))
        self.assertIn("](WORK-BOARD-VIEW.md) to triage", render_focus(cards))
        self.assertIn("](knowledge/WORK-BOARD-VIEW.md) to triage", render_focus(cards, for_home=True))

    def test_the_note_keeps_links_of_its_own_folder_and_the_site_text_works_from_docs(self):
        # Obsidian resolves an embedded note's links from the note in docs/knowledge;
        # the site puts the same text into HOME's own page in docs/.
        cards = parse_work(SECTIONED)
        note, home = render_focus(cards), render_focus(cards, for_home=True)
        self.assertIn("Run prompt [P03](../reviews/P03.md)", note)
        self.assertIn("Run prompt [P03](reviews/P03.md)", home)
        self.assertIn("> Task: S0 Design · Lane: In progress", home)

    def test_the_note_says_it_is_generated_and_the_site_text_does_not(self):
        cards = parse_work(work(BASE_ROWS))
        self.assertTrue(render_focus(cards).startswith(work_board.FOCUS_NOTE))
        self.assertNotIn("<!--", render_focus(cards, for_home=True))
        self.assertNotIn("Do this next\n", render_focus(cards))   # HOME holds that heading itself

    def test_links_are_rebased_from_knowledge_to_docs(self):
        rebase = work_board._rebase
        self.assertEqual(rebase("[a](PR-STATUS.md#x) [b](../architecture/SYSTEM.md) "
                                "[c](https://example.test/x) [d](#local)"),
                         "[a](knowledge/PR-STATUS.md#x) [b](architecture/SYSTEM.md) "
                         "[c](https://example.test/x) [d](#local)")

    def test_an_unreadable_board_is_shown_as_such_with_each_problem(self):
        try:
            parse_work(work("| Someday | A | Me | Go |\n| Ready | B | Me | |\n"))
        except WorkBoardError as error:
            note = render_unreadable(error)
        self.assertIn("cannot be read", note)
        self.assertIn("Someday", note)
        self.assertIn("no concrete next action", note)
        self.assertIn(work_board.REFRESH_COMMAND, note)


class ViewsTest(unittest.TestCase):
    """Decision D1 of 2026-12-06: the views are made where they are read, never committed."""

    def setUp(self):
        self.tmp = TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.root = Path(self.tmp.name)
        (self.root / "docs" / "knowledge").mkdir(parents=True)
        (self.root / HOME).write_text(HOME_PAGE, encoding="utf-8")
        self.set_work(BASE_ROWS + SAMPLE.format(state="Ready", action="Start the task"))

    def set_work(self, rows: str) -> None:
        (self.root / WORK).write_bytes(work(rows).encode("utf-8"))

    def test_checkout_without_work_has_nothing_to_check(self):
        (self.root / WORK).unlink()
        self.assertEqual(problems(self.root), [])
        self.assertEqual(refresh(self.root), ([], []))
        self.assertFalse(any((self.root / p).exists() for p in GENERATED))

    def test_the_check_reads_work_only(self):
        self.assertEqual(problems(self.root), [])                 # no view on disk: fine
        write(self.root)
        (self.root / BOARD).write_text("moved cards\n", encoding="utf-8")
        (self.root / FOCUS).write_text("an old plan\n", encoding="utf-8")
        self.assertEqual(problems(self.root), [])                 # old views on disk: not checked

    def test_invalid_work_is_reported_by_the_check(self):
        self.set_work(SAMPLE.format(state="Someday", action="Go"))
        self.assertTrue(any("Someday" in p for p in problems(self.root)))

    def test_messages_are_ascii_for_windows_consoles(self):
        self.set_work("| Someday | Café → launch | Me | Go |\n")
        issues = problems(self.root)
        self.assertTrue(issues)
        for issue in issues:
            issue.encode("ascii")
        self.assertTrue(any("Caf\\xe9" in issue for issue in issues))

    def test_write_makes_both_views_and_leaves_home_alone(self):
        home = (self.root / HOME).read_bytes()
        self.assertEqual(set(write(self.root)), {BOARD, FOCUS})
        self.assertEqual((self.root / HOME).read_bytes(), home)
        wanted = views((self.root / WORK).read_text(encoding="utf-8"))
        for path in GENERATED:
            self.assertEqual((self.root / path).read_text(encoding="utf-8"), wanted[path])
        self.assertIn("kanban-plugin: board", (self.root / BOARD).read_text(encoding="utf-8"))
        self.assertIn("> **Verify the hosted route**", (self.root / FOCUS).read_text(encoding="utf-8"))

    def test_second_write_changes_nothing(self):
        write(self.root)
        before = {p: (self.root / p).read_bytes() for p in GENERATED}
        self.assertEqual(write(self.root), [])
        self.assertEqual(before, {p: (self.root / p).read_bytes() for p in GENERATED})

    def test_a_work_change_reaches_both_views_at_the_next_write(self):
        write(self.root)
        self.set_work(BASE_ROWS + SAMPLE.format(state="Active", action="Finish the draft"))
        self.assertEqual(set(write(self.root)), {BOARD, FOCUS})
        self.assertIn("Finish the draft", (self.root / BOARD).read_text(encoding="utf-8"))
        self.assertIn("In progress 2", (self.root / FOCUS).read_text(encoding="utf-8"))

    def test_moving_a_card_is_undone_by_the_next_write_and_work_is_untouched(self):
        write(self.root)
        source = (self.root / WORK).read_bytes()
        board = (self.root / BOARD).read_text(encoding="utf-8")
        card = board[board.index("- [ ] **[Sample task]"):].split("\n- [", 1)[0].split("\n\n")[0]
        moved = board.replace(card + "\n", "").replace("## In progress\n\n",
                                                       "## In progress\n\n" + card + "\n")
        self.assertNotEqual(moved, board)
        (self.root / BOARD).write_text(moved, encoding="utf-8")
        self.assertEqual(write(self.root), [BOARD])
        self.assertEqual((self.root / BOARD).read_text(encoding="utf-8"), board)
        self.assertEqual((self.root / WORK).read_bytes(), source)

    def test_write_refuses_an_unreadable_board_and_writes_nothing(self):
        self.set_work(SAMPLE.format(state="Someday", action="Go"))
        with self.assertRaises(WorkBoardError):
            write(self.root)
        self.assertFalse(any((self.root / p).exists() for p in GENERATED))

    def assert_both_views_say_unreadable(self, reason: str) -> None:
        focus = (self.root / FOCUS).read_text(encoding="utf-8")
        board = (self.root / BOARD).read_text(encoding="utf-8")
        self.assertIn("cannot be read", focus)
        self.assertIn("No lanes are shown", board)
        for text in (focus, board):
            self.assertIn(reason, text)
            self.assertNotIn("Verify the hosted route", text)   # nothing of the older plan
        self.assertNotIn("kanban-plugin", board)

    def test_refresh_replaces_both_views_when_the_board_cannot_be_read(self):
        write(self.root)                                        # good views from an earlier refresh
        self.set_work(SAMPLE.format(state="Someday", action="Go"))
        written, unreadable = refresh(self.root)
        self.assertEqual(set(written), {BOARD, FOCUS})
        self.assertTrue(any("Someday" in line for line in unreadable))
        self.assert_both_views_say_unreadable("Someday")
        self.assertEqual(refresh(self.root)[0], [])              # a second refresh writes nothing new

    def test_refresh_replaces_both_views_when_work_is_gone(self):
        write(self.root)
        (self.root / WORK).unlink()
        written, unreadable = refresh(self.root)
        self.assertEqual(set(written), {BOARD, FOCUS})
        self.assertEqual(unreadable, ["docs/knowledge/WORK.md: docs/knowledge/WORK.md is missing"])
        self.assert_both_views_say_unreadable("WORK.md is missing")

    def test_refresh_writes_both_views_when_the_board_can_be_read(self):
        written, unreadable = refresh(self.root)
        self.assertEqual((set(written), unreadable), ({BOARD, FOCUS}, []))


class HomeEmbedTest(unittest.TestCase):
    def test_the_embed_counts_only_once_on_its_own_line_under_do_this_next(self):
        good = "# Home\n\n## Do this next\n\n![[WORK-FOCUS]]\n\n> [!NOTE]\n> Made here.\n\n## Where to go\n"
        self.assertTrue(work_board.home_embeds_focus(good))
        self.assertTrue(work_board.home_embeds_focus(good.replace("\n", "\r\n")))
        for name, home in {
                "missing": "# Home\n\n## Do this next\n\nNothing.\n",
                "in a comment": "# Home\n\n## Do this next\n\n<!--\n![[WORK-FOCUS]]\n-->\n",
                "in a fence": "# Home\n\n## Do this next\n\n```text\n![[WORK-FOCUS]]\n```\n",
                "under another heading": "# Home\n\n## Do this next\n\nx\n\n## Where to go\n\n![[WORK-FOCUS]]\n",
                "twice": "# Home\n\n## Do this next\n\n![[WORK-FOCUS]]\n![[WORK-FOCUS]]\n",
                "inside a sentence": "# Home\n\n## Do this next\n\nSee ![[WORK-FOCUS]] here.\n",
                "indented four spaces": "# Home\n\n## Do this next\n\n    ![[WORK-FOCUS]]\n",
                "indented with a tab": "# Home\n\n## Do this next\n\n\t![[WORK-FOCUS]]\n",
                "comment over two lines": "# Home\n\n## Do this next\n\n<!-- old\n![[WORK-FOCUS]]\n-->\n"}.items():
            with self.subTest(name):
                self.assertFalse(work_board.home_embeds_focus(home))

    def test_the_span_is_the_live_embed_and_a_literal_copy_elsewhere_is_not_counted(self):
        home = ("# Home\n\n## Do this next <!-- generated -->\n\n  ![[WORK-FOCUS]]\n\n## Where to go\n\n"
                "```text\n![[WORK-FOCUS]]\n```\n<!-- ![[WORK-FOCUS]] -->\n")
        start, end = work_board.focus_embed_span(home)
        self.assertEqual(home[start:end], "![[WORK-FOCUS]]")
        self.assertEqual(start, home.index("![[WORK-FOCUS]]"))
        windows = home.replace("\n", "\r\n")
        start, end = work_board.focus_embed_span(windows)
        self.assertEqual(windows[start:end], "![[WORK-FOCUS]]")

    def test_the_home_page_in_this_repository_embeds_it(self):
        home = Path(__file__).resolve().parents[2] / HOME
        self.assertTrue(work_board.home_embeds_focus(home.read_text(encoding="utf-8")))


class LegacyViewsTest(unittest.TestCase):
    """The views as this tool wrote them while they were committed, for live_status.py's first pull."""

    def test_legacy_board_differs_from_the_new_one_only_in_its_update_line(self):
        cards = parse_work(work(BASE_ROWS))
        old, new = work_board.legacy_board(cards), render_board(cards)
        self.assertIn(work_board.LEGACY_UPDATE_BY, old)
        self.assertEqual(old.replace(work_board.LEGACY_UPDATE_BY, work_board.BOARD_UPDATE_BY), new)

    def test_legacy_focus_block_is_the_old_marked_block_with_links_from_docs(self):
        block = work_board.legacy_focus_block(parse_work(work(BASE_ROWS)))
        self.assertTrue(block.startswith(work_board.LEGACY_FOCUS_OPEN + "\n## Do this next\n\n> **"))
        self.assertTrue(block.endswith("Later 1.\n" + work_board.LEGACY_FOCUS_END))
        self.assertIn("Task: [Review gate](knowledge/PR-STATUS.md)", block)
        self.assertEqual(work_board.LEGACY_FOCUS.search("x\n" + block + "\ny").group(0), block)


class NotInGitTest(unittest.TestCase):
    """With the views out of Git, two pull requests that add rows do not conflict."""

    def git(self, *args: str) -> str:
        return subprocess.run(["git", "-c", "user.name=T", "-c", "user.email=t@example.invalid", *args],
                              cwd=self.root, check=True, capture_output=True, text=True).stdout

    def setUp(self):
        tmp = TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.root = Path(tmp.name)
        self.git("init", "-q")
        self.git("symbolic-ref", "HEAD", "refs/heads/main")
        (self.root / "docs" / "knowledge").mkdir(parents=True)
        (self.root / HOME).write_text(HOME_PAGE, encoding="utf-8")
        (self.root / WORK).write_text(work(BASE_ROWS), encoding="utf-8")
        ignore = Path(__file__).resolve().parents[2] / ".gitignore"
        kept = [line for line in ignore.read_text(encoding="utf-8").splitlines()
                if line in {p.as_posix() for p in GENERATED}]
        self.assertEqual(sorted(kept), sorted(p.as_posix() for p in GENERATED))
        (self.root / ".gitignore").write_text("\n".join(kept) + "\n", encoding="utf-8")
        self.git("add", ".")
        self.git("commit", "-qm", "main")

    def branch(self, name: str, row: str, first: bool) -> None:
        """A pull request that adds one row, at the top or the bottom of the table, and looks at the board."""
        self.git("checkout", "-q", "-b", name, "main")
        text = (self.root / WORK).read_text(encoding="utf-8")
        at = text.index(HEADER) + len(HEADER) if first else text.index("\nFooter.")
        if not first:
            at = text.rindex("|\n", 0, at) + 2
        (self.root / WORK).write_text(text[:at] + row + text[at:], encoding="utf-8")
        write(self.root)                                           # an agent looks at the board...
        self.git("add", "-A")                                      # ...and adds everything
        self.git("commit", "-qm", name)

    def test_two_new_rows_merge_cleanly_in_either_order_and_the_check_passes(self):
        self.branch("top", "| Ready | Row at the top | Me | Start it |\n", first=True)
        self.branch("bottom", "| Later | Row at the bottom | Me | Later |\n", first=False)
        for order in (("top", "bottom"), ("bottom", "top")):
            with self.subTest(order=order):
                self.git("checkout", "-q", "-B", "trial", "main")
                for name in order:
                    self.git("merge", "-q", "--no-ff", "--no-edit", name)   # check=True: a conflict fails
                text = (self.root / WORK).read_text(encoding="utf-8")
                self.assertIn("Row at the top", text)
                self.assertIn("Row at the bottom", text)
                self.assertEqual(problems(self.root), [])
                self.assertEqual(self.git("ls-files", *(p.as_posix() for p in GENERATED)), "")

    def test_looking_at_the_board_leaves_nothing_to_commit(self):
        write(self.root)
        self.assertEqual(self.git("status", "--porcelain"), "")


if __name__ == "__main__":
    unittest.main()
