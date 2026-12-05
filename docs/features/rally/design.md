# Rally design (proposed)

Design page for [FNS-012](requirements.md). **Proposed, not approved, and not built.** Everything here is a proposal for the implementing pull requests to confirm or change in review. The open questions and their records are on the requirements page.

## Shape

- Posts and replies are documents under the group's path (`groups/{gid}/posts/{postId}`, replies beneath), as ADR-0006 requires. The post id is made on the phone and is the document id, created once (no overwrite), so a retry is safe.
- The app reads the feed with the Firebase SDK's listener and cache; it is not copied into Drift.
- A server function, not the app, writes anything derived from a post: the Rally Call box's confirmation if the box record keeps it, report intake, and the removal of a reported post.
- Media, if the contents record allows it, go to Storage under the group's path, with size and type rules and a lifecycle rule as the keeping record says.
- The view and view model never import Firebase types (ADR-0005); a repository and a data adapter hold the SDK calls.

## Trust boundaries

- Membership is read from membership documents by the rules (ADR-0008), never from the app's claim.
- A blocked man and a removed man are filtered by the server's rules or queries, not only in the app.
- Notifications carry no text from the post.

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
