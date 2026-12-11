# T6 · How the guide chooses a devotional

The [weights](../method.md) are a proposal for the maintainer to change. Which method can lead a man to an appropriate, human-reviewed reading, explain why he sees it and let him decline it? This informs the open questions on selection, placement, editorial responsibility and access to private reflections. FNS-002 already assigns a reading to each calendar day. FNS-003 and Q8 keep the pilot journal on the device. [S147] [S148] [S149]

| Option | What he does | What the selector uses |
|---|---|---|
| Pick a topic | Tap a topic, then a reading or a short series | A bundled list of editor-approved reading IDs for that topic |
| Match words locally | Say or type his concern and open a suggested reading | An on-device list of reviewed aliases, exclusions and topics, with a topic chooser for ambiguous requests |
| Match meaning locally | Describe a situation using his own words | A bundled encoder compares his words with precomputed vectors of short editorial descriptions. An approved topic supplies the explanation |
| Match meaning remotely | Agree to send this request and open a suggestion | A proxy sends the request to an embedding service. The client compares the returned vector with a bundled index produced with the same model. Journal, history and reading bodies are unnecessary |

These are proposed designs. All four return existing IDs and human-written navigation text. Any speech recognition happens upstream and has its own device or cloud boundary. [S042] [S146] [S147] [S151] [S152] [S153] [T3 speech](T3-dictation.md)

## Evidence and design consequences

| Criterion | Topic picker and local word matching | Local and remote meaning matching |
|---|---|---|
| Privacy and store review | Both could use local tables. The picker needs only a topic. A typed phrase can be discarded after matching. A cloud speech keyboard or transcription service changes the input boundary. [S147] [S148] [S149] | The local design keeps both the query and its vector on the phone. Hosted encoding sends the original phrase, potentially disclosing a bereavement or a belief. OpenAI lists up to 30 days of default abuse monitoring for embeddings and no application state. Consent, retention and disclosure would need review. [S042] [S151] [S153] |
| Accuracy and ease | A selected topic can have an exact reviewed mapping. It may lack the topic he wants. Aliases support natural wording but may match a negation or miss a paraphrase. An unrelated-domain retrieval benchmark found lexical search a strong baseline. [S146] [S150] | Cosine similarity can compare paraphrases. BEIR found substantial differences by dataset. Neither the paper nor the model card tests pastoral suitability, device speed or the appropriateness of a recommendation for a distressed reader. [S150] [S151] [S152] |
| Offline and monthly cost | Bundle tags and links with the content. Both options have zero external selection calls for either cohort. Editorial time is a separate cost. [S146] [S147] | A bundled model has no paid calls under this design. The hosted encoder requires connectivity for new phrases. Its token meter for the two proposed cohorts is calculated below. [S152] [S153] |
| Terms and dependence | Project-owned topic assignments and aliases can move with the content. Additional editorial work would be needed before release. [S146] [S147] | The candidate English encoder is sentence-transformers/all-MiniLM-L6-v2. Its model card specifies Apache-2.0. A release would need a pinned model revision and compatible runtime. Packaging must include applicable notices. A hosted model adds a service dependency. Changing encoders requires regenerating vectors for the same space. [S151] [S152] [S153] |
| Build and maintenance | Review each topic assignment. Word matching also needs ambiguous phrases and synonyms tested against real editorial labels. [S146] [S150] | Version the encoder and index together. For a small catalogue compare against every approved candidate on the device. A vector database is optional. Local runtime support on the pilot phones is NOT VERIFIED. [S146] [S151] [S152] |

## Ratings

Editorial assignments are the reference for accuracy. A perfect score for an explicit topic means the result honours the selected topic, conditional on a reviewed assignment. It is not a clinical, pastoral or user-satisfaction measure. Ease assumes the man prefers to describe a situation in his own words. Scores and build estimates are judgments. [Machine-readable ratings](T6-scores.csv)

| Criterion (weight) | Pick a topic | Match words locally | Match meaning locally | Match meaning remotely |
|---|---|---|---|---|
| Privacy (20) | 5 · Topic stays on phone | 5 · Words stay on phone | 5 · Encode the request locally | 2 · Processor receives a sensitive request |
| Accuracy (16) | 5 · Exact reviewed topic-to-reading assignment | 4 · Reviewed synonyms can miss unfamiliar phrases | 3 · Semantic fit for this library is unmeasured | 3 · Same lack of a devotional benchmark |
| Ease (15) | 3 · Find the topic then open a reading | 4 · Type or dictate one request then open | 5 · Can use ordinary wording without browsing | 5 · Can use ordinary wording without browsing |
| Offline (12) | 5 · Bundled list always available | 5 · Bundled rules can match offline | 5 · Assumes compatible runtime and bundled model | 1 · New requests need network |
| Cost (10) | 5 · No paid calls | 5 · No paid calls | 5 · No paid calls | 4 · Low token cost plus backend |
| Terms (8) | 5 · Own editorial metadata | 5 · Own synonym and tag lists | 4 · Distribute model under its licence | 3 · Service terms and retention apply |
| Store policy (7) | 5 · No reader input goes to a service | 5 · No disclosure to a model provider | 5 · Local query and ranking | 2 · Consent and data disclosure need review |
| Maintenance (7) | 4 · Each topic needs an editor | 3 · Maintain synonyms and negative examples | 2 · Test runtime plus model and index on both platforms | 3 · Maintain proxy, account and versioned index |
| Independence (5) | 5 · Portable content table | 5 · Mappings transfer between clients | 4 · Rebuild vectors if the model changes | 2 · Replacing provider requires a new index |
| **Weighted mean / 5** | **4.63** | **4.55** | **4.34** | **2.84** |

## Sensitivity

Vary one weight from zero to 100%, sharing the remaining weight proportionally among the other criteria. Only these interior crossings change the overall leader.

- **Accuracy** at 8.70% (change -7.30 percentage points from the proposal) moves first place from Match words locally to Pick a topic as the weight rises. The two tie at the unrounded crossing.
- **Ease** at 21.30% (change +6.30 percentage points from the proposal) moves first place from Pick a topic to Match words locally as the weight rises. The two tie at the unrounded crossing.
- **Ease** at 29.75% (change +14.75 percentage points from the proposal) moves first place from Match words locally to Match meaning locally as the weight rises. The two tie at the unrounded crossing.

At equal scores in a criterion, giving it all the weight can create ties. A cloud encoder never leads outright under these assumptions. Its ease advantage over a picker is also available locally. If the representative handset cannot run an encoder, remove the local semantic option for that handset and compare hosted matching with a local word or topic fallback. Evidence that local synonyms routinely miss suitable readings, or that men prefer tapping topics to typing, would warrant rescoring accuracy or ease. [S150] [S151] [S152]

## Metered cost

Assume one 40-token lookup per man per day for 30 days. Multiply men by days, lookups, tokens and the standard embedding rate per million. The hosted query meter is $0.00036 at 15 men and $0.0036 at 150. One hypothetical rebuild using a 40-token approved description for each of the 366 entries adds $0.0002928 per rebuild across the whole cohort. Model revisions can require a rebuild. No reading body, prayer, private reflection or Scripture is needed for this design. These are incremental token costs before billing rules, backend, dictation and editorial labour. Local options incur zero selection calls. An API nonprofit discount is unavailable through the cited seat programme. [S078] [S146] [S152] [S153] [Cost inputs and outputs](T6-usage.csv)

## Risks and decisions

| Option | Severity | What could go wrong and how the proposed guide would handle it |
|---|---|---|
| Pick a topic | Medium | Sparse coverage could imply that a man facing an unlisted situation has no place here. Offer the regular reading or browse without asking him to explain. [S146] [S147] |
| Match words locally | High | A word in a negated or ambiguous statement could point to a hurtful reading. Offer a choice of topics or abstain. Avoid using a hit to infer distress or a diagnosis. [S150] |
| Match meaning locally | High | A nearest neighbour always exists in a nonempty index, even for an unrelated request. Require a reviewed match threshold and an explicit no-match path. Keep the picker available when the model is absent. [S151] [S152] |
| Match meaning remotely | High | A request discloses his own words before he sees a result. Require a separate permission decision and offer local topic selection. A proxy, provider retention and the connection add failure modes. [S042] [S153] |

The maintainer can select browsing, local text matching, local semantic retrieval or a hosted encoder independently of the decision on today's reading. The [placement record](../../../decisions/2026-12-07-guide-devotional-placement.md) covers companion and substitute readings. The [tagging record](../../../decisions/2026-12-07-guide-devotional-tagging.md) covers editorial authority. The [private-writing record](../../../decisions/2026-12-07-guide-private-writing.md) governs access even for local inference. Sending one to a processor would require revisiting Q8 and FNS-003. No option needs journal access for topic search. [S146] [S147] [S148] [S149]
