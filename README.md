# Meio Guild Race

Levelling with friends in a guild? Watch it as a race: every guildmate is a runner on a track, so you see who's in front, who just passed you and who you can catch tonight.

For WoW Forever. Does one job: your guild's levelling, shown as a race. It's about other people: for your own XP per hour and level times there's [Meio Stats](https://addons.wago.io/addons/meiostats), for your level-up card [Meio Ding](https://addons.wago.io/addons/meioding).

![The race track for a guild of 8: a lane per player with a class-icon runner at their level plus XP, milestone posts at 20, 30 and 40, the top 3 on a gold, silver and bronze podium, and Mossrun's runner glowing with "Ding! 31"](docs/track.png)

## What it does

`/race` opens the track. Each runner stands at their level plus the XP through it, so the gaps between friends are the real gaps.

- A lane per guildmate, with or without the addon: everyone's level comes from the guild roster
- The track spans your guild's field with posts every 10 levels, and a chequered flag once 60 is in sight
- The top 3 stand on a podium; a runner glows when they ding
- One chat line when someone levels up, with where they now stand (only you see it, nothing goes to guild chat)
- Since you last played: who moved while you were away
- A Board tab lists everyone with XP bars and zones; hover any runner or name for XP per hour, time to the next ding, last ding and each level's time beside yours

![Hover a guildmate: XP, rested, XP per hour, ding in, played time, last ding, zone and their time per level beside yours](docs/tooltip.png)

Two extras, off until you turn them on in Settings:

- Near me: you, the 2 ahead and the 2 behind with a bar for each gap, and "Mossrun passed you" when someone overtakes
- Race replay: the History tab as lines climbing to 60 that cross where one player overtakes another; dotted stretches are time offline

![Near me: you in 4th with gap bars to Elowen and Mossrun ahead and Pallowe and Tinkrin behind, and the latest overtakes](docs/near-me.png)

Casual guild? Turn place numbers off: no podium, only how far apart you are. A player's alts in the guild share one lane. Guildmates who also have it share their XP, so their runners move between dings; the rest move a whole level at each ding.

Settings: Esc > Options > AddOns > MeioGuildRace, or `/race settings`. New extras start off.

- `/race` - open or close the race track
- `/race board` - everyone as a table: level, XP bar, gap and zone
- `/race history` - the level history graph
- `/race ding on|off` - a chat line when someone in the guild levels up
- `/race share on|off` - send your XP, XP per hour and played time to guildmates with the addon
- `/race places on|off` - place numbers and the podium
- `/race alts on|off` - one lane per player, their alts folded in
- `/race near on|off` - the Near me tab
- `/race replay on|off` - History as a race replay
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
