# Tag synonyms

A synonym is a tag pointing to another tag of the same category through
`idParentTag` (`NULL` = main tag). Searching or tagging with a synonym is
equivalent to using its main tag: when a synonym is deleted, its event links
are repointed to the parent.

Synonyms started as person "nicknames", limited to the persons category.
That notion is gone — and with it the whole person aggregate: a "person" is
now an ordinary tag (e.g. "JaneDoe") in whatever category the user likes,
with synonyms as alternative names. Synonyms are a generic tag feature that
applies to **any category except Dates** (date tags are backend-managed, see
[default-categories.md](default-categories.md)). Migrations
`000004_nicknames_to_synonyms` and `000005_drop_persons` converted the
legacy nickname tags into ordinary synonyms and dropped the `Persons` table
and the `Tags.idPerson` link (former person main tags become plain editable
tags).

## Rules

Enforced in `application/tag.go` (`validateTag` / `validateParent`):

- A synonym lives in the **same category** as its parent.
- Depth is **one level**: a synonym cannot be a parent, and a tag that has
  synonyms cannot become one.
- A tag cannot be its own synonym.
- Synonym names go through the same checks as any tag (title-cased,
  blacklist).
- The date category is off-limits (no tag creation at all, synonym or not).

## Lifecycle

Handled in `persistence/tag.go` (`DeleteTag`, `UpdateTag`):

- Deleting a **synonym** repoints its `EventsTags` rows to the parent
  (dropping duplicates when the event already carries the parent).
- Deleting a **main tag** deletes its whole synonym group (the `idParentTag`
  FK cascades). `deleteEvents` decides what happens to the events tagged
  with the group: all deleted too (whatever other tags they carry), or all
  preserved with the tag simply removed. `GET /tags/:id/usage` gives the
  client the counts for its confirmation dialog.
- Moving a **main tag** to another category (`PATCH /tags/:id`) relocates its
  synonyms with it: a synonym always lives in its main tag's category.
- Turning a main tag into a synonym hands its tag group memberships over to
  its new main tag (a synonym is never a group member, see
  [tag-groups.md](tag-groups.md)).
- Deleting a category cascades to its tags; with `moveTags: true` the tags
  (synonym links included) move to the Others category instead, and with
  `deleteEvents: true` every event tagged from the category is deleted (see
  [api.md](api.md)).

## Making a tag a synonym of another (app)

The app offers "Make it a synonym of…" on any main tag or synonym outside
Dates: the tag becomes a synonym of the main tag picked, in that tag's
category. The API stays as above — one `PATCH /tags/:id` with the parent's
`idCategory` and `idParentTag` — and since a tag that has synonyms cannot
become one, the app first repoints each of its synonyms to the new parent
(same PATCH), then the tag itself: the whole group ends up under the new
main tag. The app checks the target category for a name clash before the
first request, so a `409 TAG_NAME_CONFLICT` cannot leave the group half
moved. Event links are untouched (they keep pointing at the former main
tag, now a synonym, which the search resolves through its group), and the
tag group memberships follow the rule above.

## Client-side matching

The Flutter app's Search tab replicates this matching locally (instant and
offline-capable): `homl-ui/lib/helpers/event_search.dart` resolves each
filter name through its synonym group (`idParentTag ?? id` as the group
root) with the same title-case normalization as `application/text.go`. Any
change to the backend matching rules must be mirrored there. The app goes
further than the backend: an excluded name (`-Foot`) leaves its whole group
out, and a name no tag bears is searched in the descriptions instead of
matching nothing (homl-ui README, "Offline cache & local search").
