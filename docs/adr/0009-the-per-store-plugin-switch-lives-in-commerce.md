# A plugin is switched per store by Commerce, because the installer's switch is global

The Extend page switches a plugin on or off for one store (#58), and mishka_installer knows one
status per plugin for the whole node. We keep the store's switch as a core setting
(`commerce.plugin.<key>.on`) and make `MishkaCommerce.PluginRun` and `MishkaCommerce.Plugins` the only
way a `commerce:*` event runs: they read the started plugins from the installer's own compiled event and
leave out the ones the store switched off. The installer's `Hook.call/3` runs all of an event's plugins
or none, so `PluginRun` walks them itself, which also lets the first refusal of a question stand. A
plain hook of another package has no switch and runs for every store. A plugin gets its key, label and
default from a Commerce contract (`use MishkaCommerce.Plugin.<Kind>` or `use MishkaCommerce.Slot`).

## Considered options

- Ask mishka_installer for a per-site status. Refused for now: it changes the model every Mishka
  package uses; it can replace this later with no change to a plugin.
- Each plugin checks the setting itself, as a blog plugin checks `active?/2`. Refused: one that
  forgets shows on a store that switched it off.

## Consequences

Nothing in Commerce may call `MishkaInstaller.Event.Hook.call/3` for a `commerce:*` event
(`test/mishka_commerce/safe_failures_test.exs`). The installer's `Discovery` finds only events fired
through its own hook, so `MishkaCommerce.Hooks.Notices` gives it ours, which is how Mishka Automation
offers them as triggers.
