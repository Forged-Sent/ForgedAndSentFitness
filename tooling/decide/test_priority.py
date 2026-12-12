"""How soon each answer is needed: the tiers are worked out from the Atlas, never typed."""
import copy
import unittest

import priority


CLOSED: set = set()


def screen(ident, blocked=(), depends=(), contracts=(), items=(), availability="planned"):
    # As the Atlas gives them: blockedBy lists every blocker, openBlockers the ones still open.
    return {"id": ident, "label": ident.title(), "dependsOn": list(depends), "blockedBy": list(blocked),
            "openBlockers": [b for b in blocked if b not in CLOSED], "availability": availability,
            "contracts": [{"id": c} for c in contracts],
            "items": [{"label": label, "contracts": list(cs), "openBlockers": list(bs), "built": False}
                      for label, cs, bs in items]}


def question(ident, blockers=(), affects=(), screens=(), items=(), rows=(), weight=1, kind="record"):
    return {"id": ident, "kind": kind, "practice": False, "options": [] if kind == "atlas" else [{"key": "A"}],
            "blockers": list(blockers), "affects": list(affects), "weight": weight,
            "holds": {"screens": [{"id": s} for s in screens],
                      "items": [{"screen": s, "screenLabel": s, "label": label} for s, label in items],
                      "release": [], "rows": list(rows)}}


def atlas(open_s4a=True, sign_in_built=False):
    """S4a builds sign-in and the account; S4b builds the Board. Workout's contract is approved."""
    CLOSED.clear()
    if not open_s4a:
        CLOSED.add("s4a")
    data = {
        "contracts": {"FNS-004": {"status": "approved"}, "FNS-005": {"status": "proposed"},
                      "FNS-006": {"status": "proposed"}, "FNS-014": {"status": "proposed"}},
        "blockers": [
            {"id": "s4a", "type": "contract", "contract": "FNS-005", "open": open_s4a,
             "work": "S4a Sign-in and his own data", "label": "S4a contract (FNS-005) is proposed"},
            {"id": "s4b", "type": "contract", "contract": "FNS-006", "open": True,
             "work": "S4b Groups, teams, scoring, first board", "label": "S4b contract"},
            {"id": "s4a-w2", "type": "decision", "open": True}, {"id": "c-team", "type": "decision", "open": True},
            {"id": "c-workout", "type": "decision", "open": True}, {"id": "c-profile", "type": "decision", "open": True},
            {"id": "c-pilot", "type": "decision", "open": True}],
        "screens": [
            screen("sign-in", ["s4a"], contracts=["FNS-005"],
                   availability="implemented" if sign_in_built else "planned"),
            screen("account", ["s4a", "s4a-w2"], depends=["sign-in"], contracts=["FNS-005"],
                   items=[("Rest timer sync", ["FNS-005"], ["s4a-w2"])]),
            screen("board", ["s4a", "s4b"], depends=["sign-in"], contracts=["FNS-006"],
                   items=[("Team names", ["FNS-006"], ["c-team"])]),
            screen("workout", contracts=["FNS-004"], availability="implemented",
                   items=[("Coach voice", ["FNS-004"], ["c-workout"]), ("Lone item", ["FNS-004"], ["c-workout"])]),
            screen("profile", ["s4b", "c-profile"], depends=["sign-in"], contracts=["FNS-014"]),
        ],
        "questions": [
            question("w2", ["s4a-w2"], ["FNS-005", "FNS-004"], items=[("account", "Rest timer sync")], weight=1),
            question("team-names", ["c-team"], ["FNS-006"], items=[("board", "Team names")], weight=1),
            question("coach", ["c-workout"], ["FNS-004"], items=[("workout", "Coach voice"), ("workout", "Lone item")], weight=2),
            question("profile-line", ["c-profile"], ["FNS-014", "FNS-002"], screens=["profile"], weight=100),
            question("pilot", ["c-pilot"], ["FNS-011"], rows=["Store listing photos"], weight=0),
            question("atlas-c-profile", ["c-profile"], screens=["profile"], kind="atlas", weight=101),
        ],
    }
    return data


def tiers(data, work=""):
    copied = copy.deepcopy(data)
    priority.assign(copied, work)
    return {q["id"]: q["tier"] for q in copied["questions"]}, copied


PILOT_WORK = ("| Step | State | Next action |\n|---|---|---|\n"
              "| Store listing photos | **Next** | A pilot blocker: take the photos |\n")


class BuildOrderTest(unittest.TestCase):
    def test_the_builds_are_the_contracts_on_the_way_to_the_board_in_order(self):
        order = priority.builds(atlas())
        self.assertEqual([b["id"] for b in order], ["s4a", "s4b"])
        self.assertEqual([b["label"] for b in order], ["S4a", "S4b"])
        self.assertEqual(order[0]["own"], ["sign-in"])        # the Board waits on S4b too
        self.assertFalse(any(b["finished"] for b in order))

    def test_a_build_is_finished_when_its_contract_is_closed_and_its_own_screens_are_built(self):
        # Approved but not built yet: S4a is still the next build.
        self.assertEqual([b["id"] for b in priority.builds(atlas(open_s4a=False)) if not b["finished"]], ["s4a", "s4b"])
        order = priority.builds(atlas(open_s4a=False, sign_in_built=True))
        self.assertEqual([b["id"] for b in order if not b["finished"]], ["s4b"])

    def test_the_rule_names_todays_builds_in_one_sentence(self):
        info = priority.assign(copy.deepcopy(atlas()), "")
        self.assertIn("the next build (now S4a, FNS-005)", info["rule"])
        self.assertIn("the build after (S4b, FNS-006)", info["rule"])
        self.assertEqual(info["rule"].count(". "), 0)
        self.assertTrue(info["rule"].endswith("."))


class TierTest(unittest.TestCase):
    def test_each_question_gets_the_tier_the_rule_gives(self):
        found, _ = tiers(atlas(), PILOT_WORK)
        self.assertEqual(found, {"w2": "now", "pilot": "now", "team-names": "next", "coach": "next",
                                 "profile-line": "later", "atlas-c-profile": "later"})

    def test_a_row_marked_as_a_pilot_blocker_puts_its_question_in_needed_now(self):
        self.assertEqual(tiers(atlas(), "")[0]["pilot"], "later")
        self.assertEqual(tiers(atlas(), PILOT_WORK)[0]["pilot"], "now")
        self.assertEqual(priority.pilot_rows(PILOT_WORK), {"Store listing photos"})

    def test_an_area_note_is_later_whatever_it_holds_up(self):
        found, data = tiers(atlas())
        note = next(q for q in data["questions"] if q["id"] == "atlas-c-profile")
        self.assertEqual(found["atlas-c-profile"], "later")
        self.assertEqual(note["unblocksAlone"], 0)

    def test_when_s4a_is_answered_and_built_the_next_build_moves_on_and_its_question_moves_up(self):
        before, _ = tiers(atlas())
        self.assertEqual(before["team-names"], "next")
        answered = atlas(open_s4a=False, sign_in_built=True)
        answered["questions"] = [q for q in answered["questions"] if q["id"] != "w2"]
        after, data = tiers(answered)
        self.assertEqual(after["team-names"], "now")
        self.assertEqual(priority.assign(copy.deepcopy(answered), "")["next"]["id"], "s4b")

    def test_a_question_that_only_mentions_the_next_builds_contract_in_passing_is_not_needed_now(self):
        data = atlas()
        data["questions"].append(question("export", ["c-profile"], ["FNS-014", "FNS-005"], screens=["profile"]))
        self.assertEqual(tiers(data)[0]["export"], "later")

    def test_within_a_tier_what_holds_up_the_most_comes_first(self):
        _, data = tiers(atlas(), PILOT_WORK)
        ordered = [q["id"] for q in priority.ordered(data["questions"])]
        self.assertEqual(ordered, ["w2", "pilot", "coach", "team-names", "atlas-c-profile", "profile-line"])


class StartHereTest(unittest.TestCase):
    def test_at_most_ten_needed_now_then_next_and_an_answer_that_alone_frees_an_item_first(self):
        _, data = tiers(atlas(), PILOT_WORK)
        by_id = {q["id"]: q for q in data["questions"]}
        self.assertEqual(by_id["coach"]["unblocksAlone"], 2)      # nothing else blocks the workout items
        self.assertEqual(by_id["team-names"]["unblocksAlone"], 0)  # the Board still waits on S4a and S4b
        start = [q["id"] for q in priority.start_here(data["questions"])]
        self.assertEqual(start, ["w2", "pilot", "coach", "team-names"])
        many = [dict(by_id["coach"], id=f"q{n}", unblocksAlone=n % 2) for n in range(15)]
        self.assertEqual(len(priority.start_here(many)), 10)
        self.assertTrue(all(q["unblocksAlone"] for q in priority.start_here(many)[:7]))

    def test_later_and_the_practice_question_are_never_in_start_here(self):
        _, data = tiers(atlas())
        data["questions"].append({"id": "practice", "tier": "", "practice": True, "weight": 0, "unblocksAlone": 0})
        start = {q["id"] for q in priority.start_here(data["questions"])}
        self.assertFalse(start & {"profile-line", "atlas-c-profile", "practice"})


if __name__ == "__main__":
    unittest.main()
