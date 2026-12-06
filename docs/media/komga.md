# komga (media)

Comics/manga server (JVM-based).

- **Image:** `gotson/komga:1.29.2` (pinned).
- **Status:** currently **enabled** (`enable: true`) and the active comics/manga
  reader — Kavita (.NET) SIGILL-crashes on the ARM guest, so the stack reverted
  to Komga (JVM, unaffected). See [kavita](kavita.md).
- **Storage:** library on NFS `media`; config/SQLite on the local `config` volume.
- **Libraries:** each library's root must contain one subfolder per Series —
  books sitting directly in the root all collapse into a single series named
  after the root folder. `komga.libraries` in
  [`komga` in media.yaml](../../apps/base/values/media.yaml) declares the roots;
  the **komga-setup** Job creates any that don't exist yet.

  | Library | Root | Written by |
  |---|---|---|
  | `bds` | `/data/bds` | by hand, from the laptop |
  | `ebooks` | `/data/books` | Readarr/Bookshelf |

  `mangas` is **not** a Komga library (removed 2026-12-06): Suwayomi owns that
  folder and is the only manga reader. A hand-made `test` library
  (`/data/mangas-metadata`) exists in the live Komga, outside `komga.libraries`;
  it is in no access group, so only Komga admins see it.

  `bds` sits at the top level of the share, not inside a service's working
  directory — see
  [comics-layout-migration](comics-layout-migration.md) for why that matters and
  how they got there.

- **Changing a library root is destructive.** Komga stores absolute per-book
  paths and deletes books it can't find on scan, and the setup Job is
  create-if-missing *by name* so it will never re-point an existing library.
  Editing a root in Git is therefore a no-op on a live instance, and doing it in
  the UI loses the library unless the new path is a parent of the old one —
  migrate with [comics-layout-migration](comics-layout-migration.md) instead.
- **Access:** per-library, by LLDAP group (`komga_bds`, `komga_ebooks`), reconciled from live LLDAP at deploy and daily — see
  [komga-setup](komga-setup-job.md#users-and-library-access).
- **Dashboard:** default sections are set globally by `komga.dashboard.sections`
  (no "Recently Added"); users can still override their own — see
  [komga-setup](komga-setup-job.md#dashboard-default-global).
- **Setup:** [komga-setup](komga-setup-job.md).
