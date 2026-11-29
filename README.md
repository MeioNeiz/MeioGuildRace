# Meio Guild Race

Levelling with your guild and falling behind? One window shows everyone's level, how far ahead they are and how fast they're going, even members without the addon.

For WoW Forever. Does one job: your guild's levelling race in one window.

![The race board for a guild of 8: you're 4th, 0.3 levels behind Mossrun and 2.6 ahead of Pallowe; each row has level, XP bar, gap to the leader, XP per hour, time to the next ding, last ding and zone; three members without the addon show their level only](docs/race.png)

## What it does

`/race` opens a board of your guild, ordered by level. The top line says where you stand and by how much.

- Every member's level and zone from the guild roster, with or without the addon
- Guildmates who also have Meio Guild Race share their XP bar, rested XP, XP per hour, time to the next level and played time
- Since you last played: who levelled while you were away
- One chat line when someone in the guild levels up, with how long the level took and where they now stand (only you see it, nothing is posted to guild chat)
- Hover a name: XP, rested, played time, deaths and each level's time beside yours
- Filter to online members or those near your level; members within 1 level of you are tinted green
- A history graph: everyone's levels over the last 7 days, a step per ding

![The history graph: each member's level over the last 7 days, a step for each ding, in class colours](docs/history.png)

Casual guild? Turn place numbers off and the board shows only how far apart you are. A player's alts in the guild fold into one row. With [Meio Stats](https://addons.wago.io/addons/meiostats) loaded, XP per hour leaves out time spent away.

Settings: Esc > Options > AddOns > MeioGuildRace, or `/race settings`. New extras start off.

- `/race` - open or close the race board
- `/race history` - the level history graph
- `/race ding on|off` - a chat line when someone in the guild levels up
- `/race share on|off` - send your XP, XP per hour and played time to guildmates with the addon
- `/race places on|off` - place numbers on the board
- `/race alts on|off` - one row per player, their alts folded in
- `/race reset` - put the window back in the middle of the screen
- `/race help` - every command (`/guildrace` works too)

## Install

Use your addon manager (CurseForge, Wago), or unzip a GitHub release into
`World of Warcraft\_forever_\Interface\AddOns` and restart WoW fully.

## Feedback

Bugs, ideas or just a thumbs up: leave a comment on the CurseForge or Wago page you got it from. [GitHub issues](https://github.com/MeioNeiz/MeioGuildRace/issues) are welcome too.

## More Meio addons

[Meio Trainer Compare](https://www.curseforge.com/wow/addons/trainercompare) | [Meio Next Stop](https://www.curseforge.com/wow/addons/leavebutton) | [Meio Auto Rank](https://www.curseforge.com/wow/addons/meio-autorank) | [Meio Meter Hover](https://www.curseforge.com/wow/addons/meterhover) | [Meio Map](https://addons.wago.io/addons/meiomap) | [Meio Alts](https://addons.wago.io/addons/meioalts) | [Meio DPS](https://addons.wago.io/addons/meiodps) | [Meio Nameplates](https://addons.wago.io/addons/meioplates) | [Meio Hub](https://addons.wago.io/addons/meiohub) | [Meio Pets](https://addons.wago.io/addons/meiopets) | [Meio Stats](https://addons.wago.io/addons/meiostats) | [Meio Bags](https://addons.wago.io/addons/meiobags) | [Meio Fixes](https://addons.wago.io/addons/meiofixes) | [Meio Flight Times](https://addons.wago.io/addons/meioflighttimes) | [Meio Tooltips](https://addons.wago.io/addons/meiotooltipfold) | [Meio Autorun](https://addons.wago.io/addons/meioautorunturn) | [Meio Mail](https://addons.wago.io/addons/meiomail) | [Meio TSM Browse](https://addons.wago.io/addons/tsmbrowse) | [Meio Shards](https://addons.wago.io/addons/meioshards) | [Meionomics](https://www.curseforge.com/wow/addons/meionomics) | [Meio Spike Check](https://addons.wago.io/addons/meiospikecheck) | [Meio BiS Extras](https://addons.wago.io/addons/meiobisextras) | [Meio Buff Thanks](https://addons.wago.io/addons/meiobuffthanks) | [Meio Flare Fixes](https://addons.wago.io/addons/meioflarefixes) | [Meio Flare Questie](https://addons.wago.io/addons/meioflarequestie) | [Meio QoL](https://addons.wago.io/addons/meioqol) | [Meio Deaths](https://addons.wago.io/addons/meiodeaths) | [Meio Ding](https://addons.wago.io/addons/meioding) | [Meio Dungeons](https://addons.wago.io/addons/meiodungeons) | [Meio Errors](https://addons.wago.io/addons/meioerrors) | [Meio Escort](https://addons.wago.io/addons/meioescort) | [Meio Notes](https://addons.wago.io/addons/meionotes) | [Meio Quests](https://addons.wago.io/addons/meioquests) | [Meio Rares](https://addons.wago.io/addons/meiorares) | [Meio Rolls](https://addons.wago.io/addons/meiorolls)

## Licence

[MIT](LICENSE)
