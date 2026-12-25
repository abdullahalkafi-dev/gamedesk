# Activity logic review

Reviewed at revision `128886a`, against the activity rules and handover notes. File references are relative to `games/island/`. Reproduction steps are traced in the code for groups of 2–8 friends. Multiplayer sessions were not run.

## Breaks a game

### 1. Horror objectives need the host to be a seeker

- **Severity:** breaks a game. `activities/horror_things.gd:100–148`, `:155–159`; `activities/horror_night.gd:90–93`; `core/interactable.gd:31–38`.
- **How:** 1. Host volunteers as the ghost, or clients start the night while the host stays outside. 2. A remote seeker tries to open a chest, pick up a tool or use the altar. 3. The host's `seeking` is false, so its use points are disabled. 4. `_ask` rejects the seeker's F request before the horror rules see it. Both ways out become impossible.
- **Smallest fix:** keep host use points enabled when the object is available. Filter selection locally by role and leave `_free_to_use` to check the requesting seeker.

### 2. One match takes away the guns of another

- **Severity:** breaks a game. `activities/port_match.gd:132–144`; `activities/camp/camp_raid.gd:241–269`; `activities/bot_match.gd:15`, `:56–70`; `activities/hunt/island_hunt.gd:308–322`.
- **How:** 1. Two friends raid camp, and two others start or finish a port match. 2. Port membership or phase changes trigger `_dress`. 3. A raider's local membership in the port is false, so the port holsters their gun. Camp restores it only if the loadout differs, which it does not. Conversely a camp state update clears any nonempty hunt loadout of a person outside the raid.
- **Smallest fix:** change arms only for current or just-departed members. Track which activity owns the temporary loadout and restore it once on departure. Check `drawn` as well as the loadout when a weapon is required.

### 3. A disconnected camp carrier drops the objective at the island origin

- **Severity:** breaks a game. `core/net.gd:23–24`, `:117–119`; `core/main.gd:101–104`; `activities/camp/camp_raid.gd:154–184`; `activities/camp/mission_rules.gd:100–105`; `activities/camp/secret_rules.gd:92–97`; `activities/activity.gd:69–77`.
- **How:** 1. A client takes the bunker files or a secret. 2. Their connection drops. 3. Net removes the person, and the main scene removes their player before the raid's disconnect handler drops the item. 4. `Activity.position_of` returns zero for a missing player. The objective drops near (0, 0, 0), hundreds of metres from camp, possibly underground. The mission's only files can be lost this way.
- **Smallest fix:** keep the last valid carrier position until the raid has dropped the item. If unavailable, return the item to its original reachable marker.

### 4. Host departure from horror can leave rooms locked in the next session

- **Severity:** breaks a game. `activities/horror_night.gd:338–341`, `:368–376`, `:416–424`, `:1117–1139`; `core/interactable.gd:53–55`; `core/net.gd:72–79`.
- **How:** 1. Start a night with locked rooms or let the ghost slam a door. 2. Host leaves before results. 3. `_forget_all` clears the night board without releasing the doors; shared-state reset only changes `state`, never `enabled`. 4. In a subsequent session a door may stay closed and disabled even when the new night has no lock on it. A required tool can become inaccessible.
- **Smallest fix:** locally release every door disabled by this night and clear `_held` and `_wards` before discarding the board.

### 5. Camp bots respawn as unshootable corpses on clients

- **Severity:** breaks a game. `activities/camp/camp_raid.gd:488–502`; `activities/bot.gd:110–121`, `:125–140`, `:173–180`; `activities/bot_match.gd:107–117`.
- **How:** 1. In secrets mode, kill a bot as a client. 2. Its zero-health update sets dead stance and disables hit boxes everywhere. 3. Twelve seconds later the host calls `place` or `station` and sends full health. 4. The client's `show_health` has no revival branch, and motion carries no stance. The host fights a standing bot whose client copies still have dead stance and disabled hit boxes.
- **Smallest fix:** restore stance, hit boxes and motion tracking on a positive-health update after death, or send an explicit placement for all camp bot respawns.

### 6. Match placement can leave the player in their old seat

- **Severity:** breaks a game. `activities/camp/camp_raid.gd:515–519`; `activities/horror_night.gd:427–432`; `player/player.gd:100–106`, `:118–120`; `player/player_motion.gd:60–63`; `vehicles/vehicle.gd:156–174`, `:251–255`; `activities/port_match.gd:277–286`.
- **How:** 1. Join a countdown and sit in a car, boat or bench before the start. 2. Camp or horror teleports the player but leaves `seat` assigned. 3. The next frame moves the person back to that seat. Port asks for an exit, but for a client the asynchronous reply teleports them back to the car's exit point; a moving or blocked car refuses exit entirely. The same problem occurs on placement back at the gate.
- **Smallest fix:** add a host operation that releases ownership and detaches the seat before the activity placement, independent of normal exit restrictions.

### 7. Rewind after finishing a race reads past the final gate

- **Severity:** breaks a game. `activities/games/race.gd:219–226`, `:269–282`, `:336–341`.
- **How:** 1. In a two-person race, finish first. 2. While the second friend is still going, press R. 3. `_ask_back` sees a running race and a car. 4. `_put_back` reads `_gates[gate + 1]` when `gate` is already the last index. The host gets an invalid index error.
- **Smallest fix:** refuse rewind for a finished racer both on local input and in the host request handler.

### 8. Host fishing blocks other friends from taking rods

- **Severity:** breaks a game. `activities/games/fishing.gd:69–71`, `:191–192`; `core/interactable.gd:27–38`.
- **How:** 1. Host takes a rod at any stand. 2. Fishing disables all three stands on the host. 3. A friend at another pond sees the stand enabled and presses F. 4. The host discards the request before the friend's join handler hears of it.
- **Smallest fix:** keep the host's stands enabled for requests. Hide local selection while the local player is fishing.

### 9. Race cars are available to other players, including on the grid

- **Severity:** breaks a game. `activities/games/race.gd:186–196`, `:303–312`; `vehicles/vehicle.gd:128–152`, `:260–268`.
- **How:** 1. Enter a race while a third friend stays near the start. 2. Cars appear 0.8 s before the racers are seated. Other players can board them, and anyone can also take a vacated driver seat during the race. 3. `put_driver` overwrites a slot without checking if the assigned racer already sits somewhere else. 4. A racer can lose access to their assigned car or be owned by more than one vehicle.
- **Smallest fix:** reserve race driver seats for the assigned racer and force-release any prior seat before grid assignment.

### 10. Inherited join and leave messages bypass activity rules

- **Severity:** breaks a game. `activities/activity.gd:97–127`; `activities/port_match.gd:52–70`; `activities/hunt/island_hunt.gd:191–192`, `:253–269`; `activities/camp/camp_raid.gd:125–169`; `activities/horror_night.gd:195–230`.
- **How:** 1. A free client sends `_join` directly to the camp, horror, hunt or port node. 2. The inherited RPC inserts `details_for`, an empty dictionary for these activities. 3. Their next share or update reads missing team, role, state or guns fields. The host has a broken membership entry. A direct `_leave` also skips camp item dropping and horror role cleanup because those activities use other departure functions.
- **Smallest fix:** restrict base join to games that use it, validate registered player and phase on the host, and route all departure requests through full cleanup.

### 11. Clients can kill opponents with a direct hit message

- **Severity:** breaks a game. `player/player.gd:280–295`; `activities/bot_match.gd:93–100`; `activities/bot.gd:155–170`; `activities/activity.gd:44–46`.
- **How:** 1. A client joins camp, port or the hunt. 2. They send a hit request with damage 200 for a vulnerable opponent anywhere on the island. 3. The host checks membership and the activity's team/phase rules, then clamps to 200. It requires no actual shot, weapon, ammo, range or living shooter. 4. A dead port or camp member can still kill enemies by message.
- **Smallest fix:** validate attacker state, allowed weapon, plausible damage/range and firing cadence on the host. Associate damage with one validated shot or grenade.

### 12. Horror powers, grab timing and torch charge trust the client

- **Severity:** breaks a game. `activities/horror_night.gd:1075–1104`, `:1161–1168`, `:1041–1057`, `:976–1005`.
- **How:** 1. The ghost sends `_power("door")` repeatedly or sends powers during the initial blind period. 2. The host checks only role and phase, so the ghost can keep slamming doors and using unseen without waiting for the local cooldown. A direct `_grab` skips the local 0.6 s hold. 3. A seeker can likewise send `_ask_torch(true)` even after their local battery is empty.
- **Smallest fix:** keep cooldown deadlines, blind checks, grab timing and battery charge on the host. Synchronize the local display from those rules.

### 13. Two throws of salt at the same doorway make a permanent ward

- **Severity:** breaks a game. `activities/horror_night.gd:503–508`, `:784–786`, `:798–799`.
- **How:** 1. Two seekers throw salt at the same doorway within 25 seconds, or one throws twice. 2. The position is appended twice to `board.wards`, while `_wards` has one timer key. 3. Expiry erases one array entry and the timer key. 4. The remaining ward has no timer and blocks the ghost for the rest of the night.
- **Smallest fix:** add the ward position only if absent; renew its existing timer on a second throw.

### 14. Dead car and boat occupants keep their seats and can still drive

- **Severity:** breaks a game. `vehicles/vehicle.gd:273–278`, `:299–339`; `player/player.gd:203–218`, `:328–337`; `player/player_motion.gd:52–63`.
- **How:** 1. In camp or port, get in a car and let the opposing team kill the driver. 2. Death sets dead stance but leaves the driver in `_owners`. 3. Driving checks the owner and controls, without checking health. The dead driver can accelerate and steer. 4. A teammate cannot take over the occupied seat.
- **Smallest fix:** host-release vehicle seats on death and disable driving immediately while there is no living assigned driver.

### 15. Horror has no way to give up without leaving the island

- **Severity:** breaks a game. `activities/horror_night.gd:56–72`, `:219–230`; `activities/activity.gd:19`, `:124–127`; `ui/pause_menu.gd:33–46`.
- **How:** 1. Start a night with a friend. 2. Decide to give up while the friend wants to keep playing. Pause has no Leave Horror night button. 3. Membership persists even after walking away, potentially for 20 minutes. The only supported way to leave is disconnecting; for the host that ends everybody's session.
- **Smallest fix:** implement `quit_member` to drop things, release hiding, restore movement and placement, and recheck the winner. Set `can_quit`.

### 16. A frozen ghost can jump, climb or swim

- **Severity:** breaks a game. `activities/horror_night.gd:1029–1037`; `player/player_motion.gd:64–76`, `:98–105`, `:118–128`, `:135–164`.
- **How:** 1. A friend is the ghost. 2. During blindness, salt stun or a torch freeze, ghost pace becomes zero. 3. Movement applies pace to ordinary walk speed, while sliding, climbing, jumping and swimming use separate paths. The ghost can jump/climb during the freeze or swim away despite zero pace.
- **Smallest fix:** apply a hard movement lock at zero pace before all movement modes.

### 17. A quick Ludo replacement inherits the departed player's tokens

- **Severity:** breaks a game. `activities/games/board_game.gd:145–179`, `:182–211`; `zones/sit_spot.gd:52–64`.
- **How:** 1. Two people are playing Ludo. 2. Red stands up and a nearby third friend sits in that seat before the next `_seat_players` poll. 3. Membership changes directly from two players to two players. 4. The match never sees fewer than two and the new red inherits the old red's tokens and turn, with no resignation result.
- **Smallest fix:** detect a change of peer assigned to either side during play and resolve the old game before accepting a replacement.

## Confusing

### 18. Shared use requests accept distant or through-wall actions

- **Severity:** confusing. `core/interactable.gd:31–38`; `player/player.gd:146–177`; `activities/camp/camp_raid.gd:625–627`; `activities/camp/mission_rules.gd:36–52`; `activities/exploration/props.gd:52–69`, `:95`.
- **How:** 1. A client sends F requests for an interactable anywhere on the island. 2. The host checks only `enabled`, toggles state and emits `used`. 3. A raider can begin the charge or alarm job from safety because it starts at the raider's own position. A distant player can ring exploration bells, set lamps or change the shared world clock. Ordinary selection through a thin wall is possible too, since local selection uses a sphere and angle without a wall ray.
- **Smallest fix:** host-check registered living player, appropriate reach and sight for the use. Bind camp jobs to their real locations.

### 19. Simultaneous deliveries can add extra points after a camp round ends

- **Severity:** confusing. `activities/camp/secret_rules.gd:37–49`, `:52–64`, `:128–133`; `activities/camp/camp_raid.gd:374–382`.
- **How:** 1. Four raiders carry secrets and reach exits close together. 2. The item loop delivers three and ends the round. 3. It continues processing the fourth item despite the results phase and increases `totals` again. 4. The two-round result can change even though the text was computed when the third secret was delivered.
- **Smallest fix:** return from the delivery loop when the round ends; check running phase before scoring.

### 20. The camp mission keeps running when its last standing raider leaves

- **Severity:** confusing. `activities/camp/camp_raid.gd:154–169`, `:437–441`; `activities/camp/mission_rules.gd:108–114`.
- **How:** 1. Two friends play the mission; one is down. 2. The standing friend disconnects or quits. 3. The raid only checks if any human remains; the sole remaining human is down. The all-down loss check happens only on a new death. 4. The fallen player has nobody to revive them and must wait out the clock or quit.
- **Smallest fix:** run the mission's all-down check after removing a member as well as on death.

### 21. Port and camp allow too many people on one team

- **Severity:** confusing. `activities/port_match.gd:52–70`, `:91–108`; `activities/camp/camp_raid.gd:125–145`, `:188–214`, `:505–511`.
- **How:** 1. Five or more friends select the same team. 2. Port grows both teams past four, up to sixteen fighters with eight humans. Camp caps bot filling at four but permits eight humans on one side. 3. Its raider starts use only four markers from the selected group, repeating positions for the fifth and later raiders. 4. A port member can also switch teams during combat and get a fresh gun, health and spawn protection while previous kills remain in the old team's total.
- **Smallest fix:** enforce four human slots per side in versus modes and lock teams after countdown. Use distinct markers for all eight mission raiders.

### 22. Joining or editing character info can restore the wrong uniform

- **Severity:** confusing. `core/main.gd:91–100`; `player/player.gd:83–87`; `activities/port_match.gd:132–141`; `activities/camp/camp_raid.gd:241–253`.
- **How:** 1. A friend joins or changes character info during combat. 2. `people_changed` calls `apply_info` on all existing players. 3. This restores ordinary appearance without consulting the current activity's team or uniform. Existing peers get no fresh match clothing update just because someone registered. 4. Until the next match update, a raider or guard may look like a civilian. Port also leaves a `dressed` metadata value of false but later checks its existence, so a port update can reset camp uniforms.
- **Smallest fix:** layer activity appearance over the normal look on every info change. Restore clothes once when their owning activity ends, removing its marker.

### 23. Camp cameras track a raider through walls after losing sight

- **Severity:** confusing. `activities/camp/garrison.gd:112–116`, `:207–210`, `:228–238`, `:274–277`.
- **How:** 1. A camera marks a raider for five seconds. 2. The raider runs behind a wall or a friend cuts the power. 3. Camera sight stops, but each personal update maps that marked ID to the raider's current live position. Guards can track the moving person through cover or with cameras off. A departed marked player's position becomes the island origin.
- **Smallest fix:** store and send the observed position at detection time, refreshing only on another sighting. Erase marks when players leave.

### 24. Hard camp guards also make port bots hard

- **Severity:** confusing. `activities/bot.gd:18–25`, `:299–317`; `activities/camp/camp_raid.gd:217–219`; `activities/camp/guard.gd:151–152`.
- **How:** 1. Some friends play port. 2. Others start a Hard raid. 3. The camp bot constructor sets global static `Bot.level`. Every port bot reads that same level for reaction and accuracy. 4. Port difficulty changes mid-match and stays changed after the raid.
- **Smallest fix:** make difficulty a per-bot or per-match field initialized when the bot is created.

### 25. Hunt spotting reveals a player through a wall by message

- **Severity:** confusing. `activities/hunt/island_hunt.gd:510–517`, `:520–537`.
- **How:** 1. A ghost sends `_ask_spot` naming a living hunter behind a wall within 140 m. 2. The host checks roles, cooldown and distance only. 3. The player is revealed to everybody and the ghost earns points and reduces their wait. The ordinary client's ray test is bypassed.
- **Smallest fix:** host-check line of sight with the same wall mask used by local spotting before awarding it.

### 26. Hunt can promise a return even after all lights are outside the circle

- **Severity:** confusing. `activities/hunt/island_hunt.gd:33–36`, `:335–346`, `:445–447`, `:477–489`; `activities/hunt/hunt_hud.gd:98–106`; `world/layout.json:13`.
- **How:** 1. Play a hunt centred on Japan (-300, -380). Near elapsed second 640, the circle is about 206 m wide in radius; the nearest lights are over 210 m away. More than 180 s remain. 2. A ghost with a remaining life is told to fly to a yellow light, although `lights()` is empty. 3. `can_return` still returns true and the end check treats them as hopeful. The one survivor may have to wait for the cutoff despite nobody being able to return.
- **Smallest fix:** require a usable light in `can_return` and the end check, or keep one light in the circle until returns close.

### 27. Camp job sounds keep looping after the host leaves

- **Severity:** confusing. `activities/camp/camp_raid.gd:421–428`, `:587–592`, `:615–622`; `activities/camp/raid_props.gd:181–191`.
- **How:** 1. Begin a repair or sabotage job while another friend hosts. 2. A looping repair sound is created on every PC. 3. The host leaves during the job, so the ordinary `_stop_job` message never arrives. `_forget_all` clears membership but neither stops these loops nor clears the pending jobs. 4. In the next island session the old job sound still plays at the spot, despite there being no job.
- **Smallest fix:** stop and clear every local job sound and clear pending jobs in the disconnect reset.

### 28. Race gates count when the racer has left their vehicle

- **Severity:** confusing. `activities/games/race.gd:199–226`, `:332–333`.
- **How:** 1. Drive close to the next gate and step out. 2. The car coasts or a different driver moves it into the gate radius within six seconds. 3. The host counts the gate for the absent racer and may record their finish. Any car within the radius also counts regardless of crossing direction or height (9 m car, 14 m boat).
- **Smallest fix:** require the racer in the assigned driver seat; count crossing the gate plane within its width and height, in course order.

### 29. Football carries the old score into the next group

- **Severity:** confusing. `activities/games/football.gd:73–78`, `:142–160`, `:186–224`, `:236–248`; `activities/games/mini_game.gd:85–91`; `activities/activity.gd:117–127`.
- **How:** 1. Two players score four goals, then both press Esc or use the board to stop. 2. Base `quit_member` erases their memberships without calling Football's `drop` and reset. 3. `_judge` keeps processing the ball even with nobody playing. 4. The next group inherits the old score; a vehicle can even score and set a record on an empty field.
- **Smallest fix:** route voluntary quitting through `drop`, reset score and ball on the last departure, and only judge goals when people are playing.

### 30. Ludo's clock freezes on a remote player's screen

- **Severity:** confusing. `activities/games/board_game.gd:145–168`, `:189–244`, `:301–308`, `:384`; `activities/games/mini_game.gd:43–57`.
- **How:** 1. A remote friend rolls a die with multiple distinct moves. 2. The host sends `data.left = 30`. 3. Only the host decrements it, and the client's display never advances it. 4. The remote screen says 30 until the host automatically moves the token; the same happens while waiting to roll.
- **Smallest fix:** tick displayed time locally between host snapshots and periodically reconcile it while keeping turn decisions on the host.

### 31. Fishing records can be faked and a fight has no host timeout

- **Severity:** confusing. `activities/games/fishing.gd:87–106`, `:150–166`, `:228–250`.
- **How:** 1. A client strikes a bite and enters reel stage. 2. Tension, fish runs and progress are calculated on that PC. 3. Sending `_reeled(true)` after two seconds makes the host save the catch and any record, regardless of real tension or landed progress. If the client never sends a result, the host keeps increasing the fight timer forever while they stay at the stand.
- **Smallest fix:** calculate reel progress on the host from bounded pull input, add a fight deadline, and share progress and tension for display.

### 32. Match clocks are not periodically reconciled

- **Severity:** confusing. `activities/camp/camp_raid.gd:312–327`, `:431–446`, `:701–723`; `activities/horror_night.gd:234–254`, `:461–491`; `activities/hunt/island_hunt.gd:195–212`, `:354–378`; `activities/port_match.gd:157–174`, `:202–224`.
- **How:** 1. Friends start a match with different network delays or PC stalls. 2. Each independently subtracts frame delta from the phase's start value. Port, hunt and horror send time only at phase transitions or joining; camp sends time with state changes. 3. The displayed time can reach zero before or after the host ends the phase. The hunt's visible mist and return lights also depend on this clock.
- **Smallest fix:** send periodic host time snapshots or deadlines and reconcile local countdowns. Keep timed rule checks on the host.

### 33. Old port respawn timers can teleport a different bot

- **Severity:** confusing. `activities/port_match.gd:91–108`, `:227–237`, `:342–359`; `activities/bot_match.gd:56–70`.
- **How:** 1. Kill a red bot, which creates a three-second respawn entry for its ID. 2. A friend joins red before it respawns, changing the number of red bots. 3. `_fill` reuses sequential negative IDs across sides. The last red ID can now be a blue bot, but `_back` and `_safe` keep that ID. 4. The new living blue bot is unexpectedly teleported and refilled when the old red bot's deadline expires.
- **Smallest fix:** use stable IDs per team or erase timers whenever a bot ID is removed or reassigned.

### 34. Mini-game records follow the wrong host

- **Severity:** confusing. `activities/games/mini_game.gd:19–34`, `:44–57`, `:95–99`; `core/net.gd:43–59`, `:72–79`.
- **How:** 1. Join a friend's island, where they have different fishing, race or Ludo records. 2. `_game` replaces local `records` with the host's copy. 3. Leave and host your own session. Mini-game disconnect reset does not reload the records, and `_ready` is not called again on the same scene. 4. The friend's records show up as yours. The next win or catch writes them into your save file.
- **Smallest fix:** reload the local record file on becoming host or after leaving a session, before accepting a new result.

### 35. Horror changes the camera without restoring the chosen view; Ludo shares its view key

- **Severity:** confusing. `activities/horror_night.gd:1250–1269`; `activities/horror_mood.gd:107–126`; `player/player_view.gd:43–55`; `activities/games/board_game.gd:278–286`, `:350–363`; `core/main.tscn:23–26`.
- **How:** 1. Play in first person and enter horror, or hide while in a chosen view. 2. Leaving hiding or the night always sets third person, losing the previous choice. 3. At the Ludo table, V toggles the player's usual view as well as the overhead camera: the Players branch comes after Games in the scene, so its unhandled input sees V first. Standing up can leave the player in an unintended view.
- **Smallest fix:** remember the previous view at entry and restore it on leaving. Let an activity which supplies a camera handle V exclusively while that camera is in use.

### 36. The port cannot reliably avoid overlapping human spawn places

- **Severity:** confusing. `activities/port_match.gd:188–191`, `:246–273`, `:277–286`.
- **How:** 1. Several remote friends start on one team. 2. The host calls `_spawn` for each in one loop and chooses a marker based on teammates' current positions. `_place` teleports only the player on their own PC. 3. Until the clients' next movement packets arrive, the host still sees them at the gate instead of their chosen spawn. 4. The next teammate may be assigned the same marker despite the occupied-spawn penalty.
- **Smallest fix:** reserve each selected spawn position during the placement loop and update the host's logical player position promptly.

## Small

### 37. Horror help states the wrong round length and remaining chances

- **Severity:** small. `ui/horror_hud.gd:13`; `activities/horror_rules.gd:47–52`; `activities/horror_night.gd:283`, `:914–919`, `:941–947`.
- **How:** 1. Help says to escape before 15 minutes, but a two-seeker Nishi friend round is nine minutes and one-seeker Onryo friend is twenty. 2. On a catch with one remaining extra life, the host decrements lives to zero but passes 1 to `_caught`, which says there is one more chance. The next catch actually makes the seeker a spirit.
- **Smallest fix:** show the actual round length and distinguish a respawn that just occurred from the number of extra lives remaining.

### 38. Camp instructions describe the side swap at the wrong time

- **Severity:** small. `activities/camp/join_panel.gd:5–8`; `activities/camp/camp_raid.gd:385–399`.
- **How:** 1. Read "Two rounds, then you change sides." 2. At the end of the first round the code swaps the teams. 3. At the end of the second it closes the match.
- **Smallest fix:** explain that sides change halfway through the two rounds.

### 39. The camp computer's radar label becomes outdated

- **Severity:** small. `activities/camp/map_computer.gd:29–37`, `:63–74`.
- **How:** 1. Open the map while the radar works. 2. A raider destroys it or guards repair it while the map stays open. 3. Marks follow the new radar state, but the explanatory line was created once, so it lies about the current state until the map is reopened.
- **Smallest fix:** refresh the explanatory label alongside the map markers.

### 40. Horror and small-game winners hear losing music

- **Severity:** small. `audio/music.gd:58–84`; `activities/horror_night.gd:368–376`; `activities/games/board_game.gd:214–220`; `activities/games/football.gd:212–223`; `activities/games/race.gd:231–233`.
- **How:** 1. Win Ludo, escape horror, win football or finish first in a race. 2. The activity enters results. 3. Music only recognizes port, a `won` method, or an `alive` method; the other activities have none of these winner checks, so `won` stays false and the winning player hears losing music.
- **Smallest fix:** expose `won(peer)` for activities with a winner and use their recorded outcome.

## Summary (15 lines)

1. Keep horror objective interactions available to remote seekers, even with the host playing ghost.
2. Give each activity ownership of its temporary weapons, clothes and movement changes.
3. Drop carried objectives at valid positions before removing disconnected players.
4. Restore horror locks and wards on every exit from a night or session.
5. Replicate camp bot respawn stance and hit boxes.
6. Release seats on death and before sending participants to starts or gates.
7. Reserve race cars for their racers and guard the final gate index.
8. Keep fishing stands usable by remote friends while the host fishes.
9. Close inherited join and leave bypasses; validate use and damage requests on the host.
10. Move ghost power, battery and fishing rules onto the host.
11. Stop secret deliveries at the round boundary and adjudicate departures immediately.
12. Enforce team and spawn limits, separate bot difficulty, and remember observed camera positions.
13. Fix Ludo replacements and clocks, and reset football after voluntary departure.
14. Sync phase clocks, correct hunt return hints, stop abandoned job sounds and restore records and camera choices.
15. Correct help text and result music, then verify these cases with two to eight friends before release.
