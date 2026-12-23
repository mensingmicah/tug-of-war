# tug-of-war

A single-player 3D hero-commander game: fight on foot, capture pads, build on them, and lead pushes toward the enemy base.

This file defines terms that have a specific meaning in this project. Decisions live in `docs/decisions.md`.

## Language

Add a term when a session resolves what it means. One or two lines each, with the decision it comes from where there is one.

**Hero**:
The one unit the player controls directly. Fights on foot and is how the player claims pads, builds and commands (D-002, D-028).

**Pad**:
A fixed spot on the map that can be captured. An owned pad holds buildings chosen from a short list, one per slot: three on most pads, one on small ones (D-002, #45).

**Squad**:
A small group of allied or enemy units that moves and fights as one. The player commands squads, never single units (D-002). For squad orders, a squad is every living unit one pad trained.

**Base**:
Each side's home structure, called the main base where it could be confused with a pad. Pushing to and breaking the enemy base is the default way to win (D-002).

**Terrain**:
What blocks open ground: ridges, ruins and city blocks stop movement and shots, canals stop movement only. Units path round it (D-035).

**Squad order**:
Sending one pad's squad to a spot to hold it; later recruits follow. Separate from Rally and Charge.

**Aimed order**:
A squad order or an order to followers that names one enemy to kill first (#47).

**Front**:
Where squads without an order gather: just ahead of the owned pad nearest the enemy base.

**Bounty**:
Money the hero earns for a kill it makes itself.

**Hunt**:
An enemy squad sent after the hero, which keeps following it.

**Slot**:
A footing on a pad where one building goes.

**Supply Post**:
A pad building that earns money and trains nobody.

**Shield Dome**:
A pad building, the generator, and the dome it keeps over the whole pad. Stops enemy shots, strikes and vehicles; infantry and heroes on foot walk in (#47).

**Cannon**:
A big gun in a slot. It is never destroyed: killing its crew silences it, and then either hero can take it, or fire their own by hand.

**Tank**:
The armored vehicle a hero drives in person, one per side. Not to be confused with the armored vehicles a Motor Pool trains, which fight as squads.

**Rally**:
The hero's command that makes nearby ready units form up and follow the hero; holding it sounds the Rally Horn, calling all ready units map-wide (D-027).

**Charge**:
The hero's command that sends following squads to the pad or base the hero aims at, then on toward the enemy base (D-027, D-035).

**Push**:
A committed attack by a gathered army, usually rallied and then charged (D-027).

**Reinforcements**:
Troops bought with money, on top of the free ones, with no limit per building. Spending a lot of savings at once on them is how a side raises an army for a big push.

**Dug in**:
A main base with no enemy army next to it. It takes only part of the damage.

**Call-in**:
A hero ability bought and triggered directly. Call-ins are not units and never follow the hero (D-011). The only one so far is the Strike.

**Strike**:
The artillery call-in: a warning ring on the ground, then a burst of shells inside it. Both sides can call one.

**Special weapon**:
A limited-ammo hero weapon found on the map, such as the Scattergun. Separate from the Armory's unlocks, which never run out.

**Juggernaut**:
The mid-match boss: a walking war machine that fights both sides until one of them restarts its wreck. Once restarted, it fights for that side until it burns out.

**Weapon drop**:
A crate that parachutes a special weapon onto contested ground for whoever reaches it first.

**Home Guard**:
The free infantry each base trains, faster the more pads its side is behind.

**Depot**:
A pad that pays double income, placed off the direct route.

**Choke point**:
A bridge or a gap in the terrain that funnels units, so fights gather there (D-035).

**Air defense**:
A pad building that protects an area from enemy air units and call-ins (D-014).

**Tunnel**:
A link between owned pads the hero can use to fast-travel (D-014, provisional).

**Objective**:
A map's win condition, such as destroying the base, holding pads, destroying a key target, or rescuing someone (D-016).

**Unit class**:
Soft, armored or air. Decides how much each damage type hurts a unit (D-017).

**Damage type**:
Bullets, explosives or flak. Each unit and each hero weapon deals one (D-017).

**Enemy AI**:
The sect's rule-based player, bound by the same rules as the player: builds, holds, pushes and defends based on the board (D-031). Difficulty changes its income, training speed, aim, first attack time and hunts. In briefings it is the Chief Architect (D-034).

**Claim**:
The hero taking a neutral pad by standing on it for a short time. Enemy-held pads must first be neutralized by destroying their building (D-028).

**Cap**:
The most ready units a production building can hold. Shown as pips over the building, on both sides (D-010, D-031).

**Dash**:
The hero's ground movement skill, on cooldown (D-026).

**Armory**:
A paid main-base unlock for the Launcher and Flak gun (D-029).

## World

Names from the setting (D-034). Use them in briefings, UI text and asset names; full descriptions are in `docs/design.md` under "World and factions".

**White Meridian**:
The game's working title, subject to change (D-034).

**The Called**:
Everyday and radio name for the Church of the Third Calling, the invented sect that rules the temple-states. "The sect" in older docs means the same thing (D-023, D-034).

**Crooked Age**:
The Called's name for pre-sect America (D-034).

**Civil Vigil**:
The Called's army: the enemy side in every match (D-034).

**Task Force Danbury**:
The player's side: a remnant US strike force (D-034).

**Linekeeper**:
Civil Vigil infantry; the enemy soft unit (D-034).

**Draftsman**:
Civil Vigil armor and heavy-weapons crew; the enemy armored unit (D-034).

**Proctor**:
The enemy's hero on the field. It walks to pads to claim and build, fights beside its army, and the sect stops claiming and building while it is dead. In the setting, a Civil Vigil rank (D-034).

**Surveyor**:
One of a pair of Called envoys who catalog addresses and demand compliance before force. Briefing flavor only (D-034).

**Chief Architect**:
The sector-level enemy commander; the in-fiction face of the Enemy AI (D-034).

**Plumb Needle**:
Called symbol: a tall white bar pierced by a crimson diamond. Marks bases, banners and facades (D-034).

**Twin Bars**:
Called symbol: two parallel vertical stripes. Marks armor, hovercraft and barricades (D-034).

**Split Square**:
Called symbol: a hollow square split by a crimson line. Marks capture pads (D-034).
