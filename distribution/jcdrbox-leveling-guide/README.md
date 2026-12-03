# LG-01 model candidate

Pure, original Lua state model. No game calls, addon messages, timers or third-party data. This is a development fixture, not an installable addon or a JB26.3.49 release.

Roster input must come from the trusted team registry, with canonical member identifiers, including known offline members. A duplicate roster event retains progress; a changed roster/leader invalidates reports without resetting the active step. Reports are scoped to epoch and step, with monotonic per-member sequence. Only the leader may advance. A class step with no eligible members is explicitly NOT_APPLICABLE, but unknown class blocks it.

Pending: cross-client session/epoch handshake, authenticated sender mapping, expected team roster across disconnects, versioned route identity, saved progress, actual quest API and existing JCDRbox communication adapter. This model does not itself implement network synchronization. No automatic release or manifest change.

Auto Advance: the adapter calls onRoster/onReport after a validated game/communication event. The local leader automatically advances when all required members report done. Inapplicable class steps can be skipped; newly active real objectives need new reports. Returned transitions are ordered and must be applied by a future synchronized transport. No button or timer required. The adapter must supply trusted local identity and authenticated sender; the model does not verify game identities itself.

SyncProtocol.lua models the boundary between the leader's engine and follower snapshots. All reports and snapshots are scoped to a team, route revision, externally established leader/session term and epoch. Caller must authenticate canonical sender IDs, provide a complete trusted roster and negotiate a fresh term; this is NOT the actual WoW communication adapter. A new leader must have a confirmed index; the model refuses to invent one. Divergent persisted indices, reconnect sequence reset/handshake and missed snapshots need explicit recovery before production. Model tests simulate five clients and no live game calls.
