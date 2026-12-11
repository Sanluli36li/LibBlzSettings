# LibBlzSettings

## Docs:
[Getting Started](https://github.com/Sanluli36li/LibBlzSettings/wiki/Getting-Started)  
[开始使用](https://github.com/Sanluli36li/LibBlzSettings/wiki/%E5%BC%80%E5%A7%8B%E4%BD%BF%E7%94%A8)  

## Supported clients
Retail 12.1.7, Forever 1.60.x, the current Classic Era / TBC / Wrath / Cata / Mists clients, and Titan Reforged 3.80.x. Font, background, border and statusbar previews, plus sound playback, work on all of them; the inline font preview is Retail/Forever only.

## Examples
Here are two usage examples of this library for reference:

- [SanluliUtils/Settings.lua](https://github.com/Sanluli36li/SanluliUtils/blob/main/Settings.lua)
- [ItemInfoOverlay/Settings.lua](https://github.com/Sanluli36li/ItemInfoOverlay/blob/main/Settings.lua)

## Debugging
Invalid entries are skipped silently by default, so a typo in `controlType`, `key`, `options` or `settingType` looks like "the row just doesn't show up". To find out why:

- set `LibBlzSettings.debug = true` — every skipped entry is then printed to chat with its reason;
- or read `LibBlzSettings.invalidSettings` in game (`/dump LibBlzSettings.invalidSettings`), which always records `addOnName`, `key`, `controlType` and the failure reason.

## Dropdown option formats
`options` accepts strings and tables in exactly these shapes; anything else is reported as an invalid entry instead of being silently dropped:

| Shape | Value stored |
| --- | --- |
| `"Text"` | option index |
| `{"Text"}` / `{"Text", "Tooltip"}` | option index |
| `{value, "Text", "Tooltip"}` | `value` (a non-number value switches the setting to a string setting) |
| `{name = "Text", value = value, tooltip = "Tooltip"}` | `value` (index when omitted) |

Checkbox dropdowns (`isCheckboxDropdown`) keep using the option index as their flag value; a numeric `value` in the three-element form is used as-is, a non-number one falls back to the index.

## About the Inherent Defects of the Blizzard Settings Interface
In fact, the Settings API provided by Blizzard still has many defects, especially regarding composite controls that are not directly defined in `Settings.lua` but are used in options.
Since the settings interface is completely static, some situations not utilized by Blizzard options may have issues, including:
- [x] Sub-options of composite controls with checkboxes do not change according to the parent option (resolved by individually creating setting items containing the settings key)
- [x] Dropdown menus with checkboxes do not update immediately when the parent control changes; you need to re-enter the settings page for the update to take effect (resolved by setting `initializer.getSelectionTextFunc`)
- [ ] Checkboxes with buttons trigger the OnValueChanged event twice when selected (including two click sounds; you can notice that the sound of checkboxes with buttons is significantly louder than other checkboxes)