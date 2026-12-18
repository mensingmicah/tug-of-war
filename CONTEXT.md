# tug-of-war

A single-player 3D hero-commander game: fight on foot, capture pads, build on them, and lead pushes toward the enemy base.

This file defines terms that have a specific meaning in this project. Decisions live in `docs/decisions.md`.

## Language

Add a term when a session resolves what it means. One or two lines each, with the decision it comes from where there is one.

**Hero**:
The one unit the player controls directly. Fights on foot and is how the player captures, builds and commands (D-002).

**Pad**:
A fixed spot on the map that can be captured. An owned pad holds one building chosen from a short list (D-002).

**Squad**:
A small group of allied or enemy units that moves and fights as one. The player commands squads, never single units (D-002).

**Base**:
Each side's home structure. Pushing to and breaking the enemy base is the default way to win (D-002).

**Lane**:
A fixed path that both sides' units travel along. Pads sit on lanes (D-006, D-012).

**Rally**:
The hero's command that makes nearby rallyable squads follow the hero along the lane. Not every unit can be rallied (D-006).

**Surge**:
A large enemy wave sent on a clock; surges grow over the match (D-009).

**Push**:
The player sending their gathered units forward together, by choice (D-009).

**Call-in**:
A hero ability bought and triggered directly, such as a bombing run. Call-ins are not units and never follow the hero (D-011).

**Lane network**:
A map's set of lanes and the pads where they meet. Each map has its own; lanes can be wide (units spread across them) or narrow (choke points) (D-013).

**Air defense**:
A pad building that protects an area from enemy air units and call-ins; takes the place of shields (D-014, provisional).

**Tunnel**:
A link between owned pads the hero can use to fast-travel (D-014, provisional).

**Objective**:
A map's win condition, such as destroying the base, holding pads, destroying a key target, or rescuing someone (D-016).

**Unit class**:
Soft, armored or air. Decides how much each damage type hurts a unit (D-017).

**Damage type**:
Bullets, explosives or flak. Each unit and each hero weapon deals one (D-017).

**Commander**:
The enemy's rule-based decision-maker: picks lanes, pads and builds and reacts to the player (D-019).
