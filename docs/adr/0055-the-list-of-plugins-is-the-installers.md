# The list of plugins is the installer's own, and a plugin is what one switch turns

Extend reads the registry of mishka_installer and keeps no table of its own, so it cannot say something else than what runs. Modules that
name one `plugin:` are one entry with one switch, since a person thinks of "Loyalty points" and not of its five modules. Commerce's own
pieces, whose keys have no dot, are left out. A plain hook of another package has no switch, since nobody asks Commerce before it runs: it is
listed by its package, says so, and is counted.

A plugin that another part of the shop stands on says `always_on`, and another plugin may refuse the turning off
(`commerce:extend:before_switch_off`). When the one that is turned off fails to
answer, it goes off all the same: a broken plugin could not be got rid of otherwise.
