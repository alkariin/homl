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

- **Drawer**: "On this device only" in place of the email; the **Without a
  server** row, ticked (see "Switching" for what a tap does); **About** shows
  the app version and "No server: the data lives on this device" in place of
  the server version and address.
- **Security page**: the lock (see "Lock"), export and import. Password,
  signed-in devices, end-to-end encryption, logout and account deletion
  belong to a server account and are hidden. **Erase the data on this
  device** deletes the file and its key after a confirmation that says there
  is no other copy, turns the mode off and goes back to the sign-in screen.
- **Export reminder** ([data-export.md](data-export.md)): it comes back every
  50 new events, since the device holds the only copy.
- **Terms & privacy**: a paragraph of "On your device" covers this mode.

## Switching

The drawer's **Without a server** row is there with an account too, not
ticked. A tap switches, both ways, after a dialog
(`homl-ui/lib/pages/home/view/local_switch.dart`,
`homl-ui/lib/data/local/local_transfer.dart`). Both directions move the data
with the import of [data-export.md](data-export.md): what the target already
holds is skipped, so nothing is doubled, and a move cut short is finished by
running it again.

### From an account to this device

The same warning as on the sign-in screen, which also says that the data is
copied to this phone, the session then ends, and the account on the server
stays as it is. Then:

1. The server must answer and no change may wait in the outbox (a toast
   says which, and nothing changes): the copy is the account as the server
   holds it. Its categories and events are read fresh and kept in memory as
   an export file, decrypted for an E2EE account.
2. The device data opens (data already there from an earlier run is kept,
   and the account's data is added to it). Data that cannot be opened stops
   the move here, still signed in.
3. `POST /logout`, then the session closes on the device as on a logout
   (`Api.closeSession`: tokens, offline cache, offline PIN; the PIN keypair
   and the E2EE seed stay), without going to the sign-in screen.
4. The mode turns on, the account's language and home tab are copied, and
   the file is imported into the device data. The app then reopens on it.

Nothing is deleted on the server. Signing in again later finds the account
as it was at the switch.

### From this device to an account

A dialog says what happens: sign in or create an account on a server; the
device data is then added to it, without duplicates, and erased from the
device once there. Until then it stays, and **Use without a server** on the
sign-in screen brings it back (and cancels the move).

1. The mode turns off and the app goes to the sign-in screen, which says
   that the device data will be added to the account. The device records
   that a move waits (`LocalStorageKey.localTransfer`: `next`).
2. The first account signed in claims it: the flag becomes that account's
   id, read from the refresh token, and no other account on the device ever
   receives the data.
3. Once the home screen of that account opens (past the E2EE gate), a
   progress dialog that cannot be dismissed adds the device data to it. An
   E2EE account takes it only with its key unlocked, so the import
   encrypts it like any write.
4. Done: the device data and the flag are erased, and a toast says so. If
   the server refused part of it (`ImportReport.skipped`), the device keeps
   its copy and the toast says where to find it. Out of reach or cut short:
   the device keeps everything, and the move runs again on the next start
   of that account's home.

Deleting the account the data waits for drops the flag
(`LocalStorageManager.clearAll`): the data stays on the device, opened again
by **Use without a server**.

## Lock

A PIN code or the fingerprint, one at a time, set on the Security page and
checked on the device only (`homl-ui/lib/data/local/local_lock.dart`). It is
not the account's PIN or fingerprint: those are the server's second factor
([auth-flows.md](auth-flows.md)), and the lock keeps its own fingerprint
entry, so an account met again later still opens with its own.

- **When**: on every start of the app in this mode, and when **Use without a
  server** opens data left waiting for an account: leaving the mode is no
  way around the lock. Moving an account to the device asks nothing more:
  its owner just signed in.
- **PIN**: chosen twice (a typo would lock the data for good) and stored as
  a salted PBKDF2-SHA256 record (`PinVerifier.hash`, 600 000 iterations),
  never as typed.
- **Wrong PINs cost time, never the data**: there is no server to lock out
  to and no password to come back with. Three in a row are free; the third
  starts a 30-second wait, and each one after it doubles the wait, up to an
  hour. During a wait no PIN is checked, the right one included, and the
  PIN dialog counts it down. The right PIN resets the count. The wait runs
  on the device clock; a clock set back never stretches it past an hour.
- **Fingerprint**: turning it on writes a random secret to its own
  fingerprint-protected entry (`local_lock` in biometric_storage); opening
  needs the OS prompt to release it. A failed prompt offers to try again.
- **Forgotten**: the PIN dialog shows **Forgot your PIN code?** in place of
  "Return to login", and the fingerprint dialog **Fingerprint not working?**
  in place of "Use my password". Both lead to the one way back in: erasing
  the device data, after a confirmation that says what is lost.
- **Where**: `localPin`, `localPinFailures`, `localPinRetryAt` and
  `localFingerprint` in the device-only secure storage. They go with the
  device data: account deletion and logout keep them, erasing the data (or
  its move into an account) removes them.

Like the PIN of an account offline, the lock keeps a casual hand out, not a
forensic one: whoever can read the phone's secure storage could try PINs on
another machine.
