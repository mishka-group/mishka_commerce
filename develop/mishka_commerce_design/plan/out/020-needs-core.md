Needs: what Mishka CMS core must add first
---
Part of #1, a step of #4.

The core stays a container: it gets at most a mishka_installer event or a part it already has made shareable, and it never names Commerce.

## What is asked

- [ ] **The customize mode of the dashboard as a shared part.** Drag, widths, hide and the card library live in the dashboard page today. The Commerce Overview is made of the same widgets and must arrange them the same way (#23).
- [ ] **Named roles.** A set of permissions with a name (shop manager, packer, support) that a master gives a CMS user for one site. Today there is only `UserPermission` per user; One store (#62) counts its people by role.
- [ ] **Mail attachments.** An invoice, a credit note and a scheduled report go out as a file. Until then the email carries a signed link.
- [ ] **A notice with a download.** Confirm that `metadata: %{"download" => true}` covers an export file of any size.
- [ ] **The cookie notice says "agreed".** A way for an extension to ask whether a visitor agreed, so a tag of another company fires only then (#38).

## Reused as they are
Activity, `Notify.deliver/2`, `Mail`, permissions and the page guard, the store switch for a master, `topbar:search`, `topbar:needs`, `settings:register`, language editions, the page builder and the kit upgrade.

## Done when
- [ ] Each need has its issue in the core repo, linked here, or a note here why it is not needed.
