# Default categories

Every new user gets three categories at registration (seeded from
`src/internal/domain/masterdata/constants.json`, in one transaction with the
user row). Each carries a `kind` (`date`, `person`, `other`; user-created
categories are `custom`) and an `isLocked` flag. This document is the
reference for how each of them behaves in the backend and in the app.

| Category | Kind | Locked | Color | Deletable | Renamable | Tags |
| --- | --- | --- | --- | --- | --- | --- |
| Dates | `date` | yes | `#ffff60` | no | no | backend-managed, read-only |
| Persons | `person` | no | `#60ccff` | yes | yes | user-managed, like any custom category |
| Others | `other` | yes | `#999999` (grey, fixed) | no | no | user-managed; also filled indirectly |

The seeded names are English for every user, whatever the language picked at
registration: like the month tags, they are keys shared with the client, which
translates them for display only (`homl-ui/lib/helpers/category_labels.dart`,
keyed on `kind`). Dates and Others always show the translation (they cannot be
renamed); Persons shows it while it still wears the seeded name and the user's
own name once renamed. Requests always carry the stored name.

## Dates — mandatory, fully read-only

- The category and its tags are managed by the backend only.
- Tags are the months and years covered by the user's events' periods, plus
  `Ongoing` for an open period (started, no end yet): they are created
  automatically when an event is created or updated
  (`eventsService.buildDateTags`, from `event.DateTagNames`), never by the
  client. A closed period gets every month and year from its start to its
  (inclusive) end; an open one is tagged from its start month only, since it
  has no known end and expanding to "today" at write time would go stale the
  next day. Closing it drops `Ongoing` and attaches the months up to the end.
- A date tag is looked up before the event is written and inserted by the
  write when missing. Two writes bringing the same new month at once (two
  devices syncing together) therefore both insert it: the insert is an upsert
  (`persistence.CreateAllTags`), so the second one reuses the row the first
  created instead of failing on the unique name.
- Enforcement (`application/tag.go`, `application/category.go`):
  - `POST /tags` and `PATCH /tags/:id` reject the date category as target;
  - `PATCH /tags/:id` and `DELETE /tags/:id` reject a tag currently living in
    the date category;
  - `PATCH /categories/:id` and `DELETE /categories/:id` are forbidden on any
    locked category.
- Month names and `Ongoing` are additionally blacklisted as user tag names
  (`BLACKLIST_TAGS`), and so is any four-digit name — years are open-ended,
  so that one is a rule in `application/tag.go` rather than a list entry —
  so free tags can never collide with a date tag. The cost is deliberate:
  `1984` or `2001` cannot be user tags, and a pre-existing tag named like a
  year can be deleted but no longer edited (its name is re-validated).
- Month tags and `Ongoing` are stored in English for every user — they are
  keys shared with the client, which has to rebuild the very same names under
  E2EE. The app translates them for display only
  (`homl-ui/lib/helpers/date_tags.dart`) and keeps filtering and creating on
  the stored English name.
- The backend lists the date tags in creation order, the order the first
  events happened to need them in. The app shows them in reading order
  instead (`compareDateTagNames`): `Ongoing` first, then the months from
  January to December, then the years, oldest first. Only the tags that
  exist are listed — a month no event touches has no tag yet — and each one
  created later falls into its place.

## Persons — a default suggestion, not mandatory

- Seeded unlocked: the user may rename it, recolor it, delete it, and manage
  its tags exactly like a custom category. It only exists to suggest a common
  way of organizing tags.
- The `person` kind on the seeded row is purely informative — it marks "the
  Persons category suggested at registration", nothing in the backend keys
  behavior on it. A "person" is just an ordinary tag, with synonyms as
  alternative names (see [tag-synonyms.md](tag-synonyms.md)).
- Migration `000003_unlock_person_category` unlocks the row for accounts
  created before this rule.

## Others — mandatory grey bucket

- Always present and locked: not deletable, not renamable, and its color is
  fixed to grey (`#999999`) — the backend forbids any update of a locked
  category.
- Its **tags** are manageable like any other (rename, synonyms, move,
  delete): this is where the free tags typed on the insert page land, and the
  Categories tab is where the user sorts them into real categories. The
  bucket also fills up indirectly:
  - free tags typed on the insert page are created in it
    (`InsertCubit._defaultCategoryId`), so `POST /tags` keeps accepting it as
    a target;
  - deleting a category with `moveTags: true` moves the orphaned tags into it,
    with the category's tag groups ([tag-groups.md](tag-groups.md)).
- The app hides the category in the Categories tab while it has no tags
  (`isShownCategory`), and lists it **last** everywhere (the tag picker,
  "move to", and the Categories tab, where only Dates comes after): the API lists categories by
  creation, so the categories created after the account would otherwise land
  below it (`othersLast`, applied by `HomeCubit`). The API order is unchanged.

## Custom categories

Everything the user creates is `kind = custom`, unlocked: full CRUD on the
category and its tags (synonyms included, see
[tag-synonyms.md](tag-synonyms.md)), subject only to the tag-name blacklist.
