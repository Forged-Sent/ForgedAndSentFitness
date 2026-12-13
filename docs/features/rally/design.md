# Rally design (proposed)

Design page for [FNS-012](requirements.md). **Proposed, not approved, and not built.** Everything here is a proposal for the implementing pull requests to confirm or change in review. The open questions and their records are on the requirements page.

## Shape

- Posts and replies are documents under the group's path (`groups/{gid}/posts/{postId}`, replies beneath), as ADR-0006 requires. The post id is made on the phone and is the document id, created once (no overwrite). A post waiting to send is kept in the app's own database with its id, and with its own copies of any attached files if the contents record allows them, until the server acknowledges the create, or a read from the server (not from the local cache, and with no write still pending) shows the post as his. Only then is the waiting copy removed. Tests cover a create the server committed whose answer was lost, a pending write the server later refuses, and a retry after a restart with the original picked file gone.
- The app reads the feed with the Firebase SDK's listener; it is not copied into Drift. The feed is shown only after the server has answered for this account and this group; on a permission refusal, or when the account or group changes, what is on screen is cleared and the cache is not shown. A test primes the cache, removes him from the group, and reopens Rally with no network.
- A server function, not the app, writes anything derived from a post: the Rally Call box's confirmation if record `2026-12-05-rally-call-box` chooses one, report intake, and the removal of a reported post as record `2026-12-05-rally-moderation` decides.
- Media, if the contents record allows it, go to Storage under the group's path, with size and type rules and a lifecycle rule as the keeping record says.
- The view and view model never import Firebase types (ADR-0005); a repository and a data adapter hold the SDK calls.

## Trust boundaries

- Membership is read from membership documents by the rules (ADR-0008), never from the app's claim.
- A removed man is refused by the server's rules. What a block hides is **BLOCKED** on record `2026-12-05-rally-block`; whatever is chosen is enforced by the rules for a direct read of a document, not only by the queries the app makes.
- Notifications carry no text from the post.
- Owner work is done on "a page in the app, reached from Settings and shown only to an account the server marks as owner, where every action is checked on the server" (record `2026-12-06-owner-tools-in-the-app`, choice A). An owner who reviews a report does it there. Who reviews a report, what he may read and do, and where a reviewer who is not an owner does it are **BLOCKED** on record `2026-12-05-rally-moderation`.

## What the prototype does that the app should not copy

Observations of v254, not decided behavior:

- **All posts are one flat collection that every signed-in user of the host can read**, with team chat as another flat collection filtered on the phone: against ADR-0006's group paths and cross-group-off.
- **Report has no caller and Block has no setter** (U7): `B.report` writes a report nobody can send, and the blocked list is read in six places and written in none. Block is a setting on the phone only.
- **The owner is the only moderator**, reports carry no reason, and the reporter hears nothing back.
- **The app ticks the Rally Call box itself after posting**, and deleting the post does not untick it: client-side credit (J5 says the server derives it).
- **Up to four photos or videos of 20 MB each**, re-encoded in the browser, served from link-style addresses, with a 30-day deletion promised in the Terms and no code for it (I4); nothing for minors beyond "You must be 18 or older".
- **Mentions search every profile of the host**, which can reach outside the group.
- **Posts are offered automatically after a streak reset ("Own it") or a workout**, while ADR-0009 makes sharing an explicit act per item.

## Options

The choices for each open question, with their costs, are in the records listed on the requirements page. Claude's picks there are recommendations only.
