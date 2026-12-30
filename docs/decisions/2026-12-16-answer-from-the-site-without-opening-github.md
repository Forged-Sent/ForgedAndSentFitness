---
kind: decision
decision_id: 2026-12-16-answer-from-the-site-without-opening-github
title: Should an answer on the Decide page be posted without opening GitHub's form in another tab?
status: open
decided_on:
decided_by: maintainer
recorded_from: conversation of 2026-12-16
affects: process
supersedes: none
---

## Question

Today, pressing **Post my answer** on the Decide page opens GitHub's answer form in a new tab, already filled in. He has to press the green button there and come back to the page. The page has no server of its own: it is a set of files that GitHub serves, so it cannot post anything for him, and only GitHub's own pages can write an answer with his GitHub name on it. Since 2026-12-16 the page remembers, on his own device, which cards he posted from, says on the card that it is still there, offers the next question nobody has answered, and takes him back to the card he answered last when the phone has reloaded the page. Should posting go further than that?

- **A.** Keep GitHub's form in a new tab, with the page keeping his place as it now does. Claude's pick.
- **B.** A small server of the project's own (a Firebase Function) takes the answer from the page and writes it to GitHub for him, after he signs in to GitHub once from the page.
- **C.** The page asks GitHub for a sign-in token in the browser and posts the answer itself, with no tab.

**Why A:** the place-keeping removes most of the trouble at no cost, and B is a new server with sign-in and a stored token for a handful of men's answers.

**A in full.** What a man sees: a new tab with the filled-in form; one press of the green button; back on the page he is on the same card, marked as answered from his device, with a link to the next question. To build: nothing more; it is built. Makes harder later: nothing. No privacy, safety, scoring or licence consequence: what is kept on his device is only which questions he posted from.

**Pros of A:** built already · no server, no stored sign-in · his GitHub name stays on his own answer, as now

**Cons of A:** one more tab and one more tap for each answer · the first answer still asks him to sign in to GitHub in that tab

**B in full.** What a man sees: he presses Post and the card says "posted", with no new tab; the first time, a GitHub sign-in window. To build: an OAuth app registered on GitHub, a Function that exchanges the sign-in for a token and posts the issue as him, its secret, tests, and a privacy note; the site moves from files only to a page that talks to a server. Makes harder later: the Function and its secret have to be kept up and safe, and a fault there blocks every answer. Privacy: the server handles each man's GitHub sign-in token. No scoring or licence consequence.

**Pros of B:** no new tab · posting takes one tap after the first sign-in

**Cons of B:** a new server and secret to run and protect · it holds every man's GitHub token while it posts · most build work of the three · a server fault stops all answers

**C in full.** What a man sees: as B. To build: GitHub's sign-in for apps needs a server step to turn the sign-in into a token, so the page cannot do it alone; in practice C needs the same server as B, or a personal token that each man creates and pastes into the page. Makes harder later: as B, or each man looking after a token by hand. Privacy: a pasted token sits in his browser and can do anything his GitHub account can.

**Pros of C:** no new tab once set up

**Cons of C:** cannot be done without B's server, or a token each man creates and pastes · a pasted token in a browser is a security risk

## Answer

Not answered yet.

## Consequences

Waits on it: whether the Decide page's posting (`tooling/site/decide.inline.js`) and its documentation (`docs/development/DECIDE-FROM-THE-SITE.md`) change after the place-keeping of 2026-12-16. Until it is answered the page stays as A. It does not decide how answers are counted or recorded.

## Source

Asked in the project conversation of 2026-12-16, when posting an answer opened GitHub and the page's place had to be found again. Written in the pull request that made questions still in a pull request answerable and added the place-keeping.
