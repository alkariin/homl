# No-server mode

HOML can run without a server: no account, no NAS, the data on the phone
only. It is meant for someone who has no server to sign in to, or does not
want one yet. Everything the journal does works the same: categories, tags,
synonyms, groups, events and periods, search, export and import.

Related: [offline-sync.md](offline-sync.md) (the outbox and the reachability
this mode keeps out of the way), [data-export.md](data-export.md) (the only
backup there is), [api.md](api.md) (the rules the device answers with),
[auth-flows.md](auth-flows.md) (the session this mode does without).

## Starting it

The sign-in screen has a **Use without a server** link. It opens a warning
first, which cannot be skipped:

- the data stays on this phone only, and nobody else keeps a copy of it;
- the user is responsible for it: a lost, broken or reset phone, or an
  uninstalled app, and it is gone;
- exporting it regularly (Security page) and keeping the file away from the
  phone is the backup.

**Start** stays greyed out until the user ticks "I understand that my data
lives on this device only". The app then opens on the data of the device: the
data of an earlier no-server run if there is one, otherwise a fresh journal
with the three default categories ([default-categories.md](default-categories.md))
and the language of the sign-in screen.

The choice is a setting of the device (`LocalStorageKey.localMode`), read
before the first frame: the next start opens straight on the journal, with no
sign-in.

## How it works

The app keeps talking HTTP: every repository, the outbox and the sync run as
they do with a server. Only the transport changes. `Api.useLocalServer`
swaps Dio's network adapter for a `LocalServerAdapter`
(`homl-ui/lib/data/local/local_server.dart`), which hands each request to the
`LocalServer` on the device instead of the network.

- The `LocalServer` answers the data routes of [api.md](api.md): `/settings`,
  `/categories`, `/tags`, `/tagGroups`, `/events`, the usage counts, and
  `/healthz` (without a version). Anything else — sign-in, sessions,
  `secureAuth`, E2EE, account deletion — answers 404 with the code
  `NO_SERVER`.
- It applies the backend's rules for a plain account
  (`homl-ui/lib/data/local/local_database.dart`): title-cased names unique
  per category, reserved date names, one-level synonyms that move with their
  main tag, groups that follow their members, date tags derived from the
  period and created in Dates when missing, period validation, locked
  categories, `moveTags` and `deleteEvents` on a category delete, `clientId`
  replays. Refusals carry the same status and error code as the server's, so
  the app shows the same messages.
- Requests are answered one at a time. A write is applied to a copy in
  memory, then saved; a refused write, or one that could not be saved, is
  rolled back as a whole.
- `GET /categories` and `GET /events` carry an ETag that changes with every
  write (and with every fresh journal), so the app's conditional reads get
  their 304 as from a server.

The app counts as online for as long as the mode is on
(`ServerReachability.markOnline`, no probing): nothing ever says "server
unreachable", and no change waits in the outbox, since every write is
answered at once.

## Where the data lives

One file, `local.bin`, in the same blob store as the offline cache: the whole
journal as JSON, sealed with AES-GCM under its own key
(`LocalStorageKey.localDataKey`, kept in the device-only secure storage, never
synced with an OS backup). A version byte comes first, the file name is bound
as associated data.

It is kept apart from the offline cache on purpose: the cache is bound to
the account of the refresh token and wiped on logout, on an account change
or on a mismatch, while this file belongs to no account. Logging out of an
account, deleting one or changing server never touch it
(`LocalStorageManager.clearAll` skips its key).

Data whose key is gone (an app restored from a backup, say) can never be
read again. The sign-in link then says so and offers to **Start over**: only
on that confirmation is the file deleted and a fresh journal started. Any
other failure (the storage not answering) leaves the file as it is and
shows a toast: trying again may work.

## In the app

- **Drawer**: "On this device only" in place of the email; a **Without a
  server** row, ticked; **About** shows the app version and "No server: the
  data lives on this device" in place of the server version and address.
- **Security page**: export and import only. Password, PIN, fingerprint,
  signed-in devices, end-to-end encryption, logout and account deletion
  belong to a server account and are hidden. **Erase the data on this
  device** deletes the file and its key after a confirmation that says there
  is no other copy, turns the mode off and goes back to the sign-in screen.
- **Export reminder** ([data-export.md](data-export.md)): it comes back every
  50 new events, since the device holds the only copy.
- **Terms & privacy**: a paragraph of "On your device" covers this mode.

## Not yet

- Switching a signed-in account to this mode from the drawer (copy its data
  to the device, close the session), and leaving it for an account, the data
  then merged into it with the import rules and the local copy erased.
- A PIN and a fingerprint checked on the device only, with a growing delay
  after wrong PINs in place of a lockout: there is no server password to
  recover with.

Meanwhile, leaving the mode keeps the data: export it, erase the device data,
sign in, and import the file.
