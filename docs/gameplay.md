# Gameplay

## What the player does

1. Picks 5 of 12 Axies and puts them on 5 lanes by clicking or dragging. The Chimera of every wave can be previewed, and each Axie is
   marked strong or weak against them.
2. Watches the team fight. Each Axie has 4 cards from its parts (back, horn, mouth, tail), used on their own when ready.
3. When an Axie's rage is full, the round socket with its class icon turns into an ivory disc and the Axie casts its ultimate by itself.
4. Gets through 4 waves of Chimera, then the final boss, the werewolf. One battle takes about 3 minutes 10 seconds.
5. On a win the team celebrates and up to 3 stars fly into the results. Then play again or change the team.

## Rules

- A foe walks its whole lane before moving to another. **No Axie leaves its tile**, not even to attack, dodge or celebrate.
- Axies are of two kinds, by class:
  - **Melee** (Plant, Reptile, Beast) hits only the tile in front. A skill that hits a group or a lane hits every foe on that tile.
    Having to wait, it hits 1.7 times as hard and has more health.
  - **Ranged** (Aquatic, Bird, Bug) shoots far foes; its bites and tail swings become projectiles too.
  - Heals, shields and boosts work the same for both. So do ultimates, and their healing and shields always cover the whole team.
- The boss is large, stands across three lanes and paces along the front so that every lane gets a turn at it.
- Counters deal 1.5 times the damage: Plant and Reptile beat Aquatic and Bird, Aquatic and Bird beat Beast and Bug, Beast and Bug
  beat Plant and Reptile.
- Rage fills by casting, dealing and taking damage. A full Axie casts its ultimate, one at a time and only with a foe in reach.
- Between waves the team heals a part of its health and fallen Axies get up with a little. The battle is lost when all are down at once.
- Poison bites in ticks, ice slows. The boss takes triple from poison.
- A battle that drags on makes foes stronger, so it always ends.
- Stars, one per condition: beat the boss, lose at most 1 Axie, finish within 3 minutes 20 seconds. A loss gives none.
- Ordinary blows cannot kill the boss: the last one opens the ultimate scene of the Axie that dealt it.

All numbers are in `game/data/rules.json`. Balance goal: a random team wins 60 to 80% of battles, which last 2 to 4 minutes.
Measure with `node tools/balance.mjs`.

## What must be visible

- Axies are real Spine 2D art from the mixer and always show their face.
- The island turns between two angles; Axies and foes turn as solid bodies.
- A casting card and its Axie light up, and the effect grows from the matching part.
- Each class has its own material and colour.
- The team screen says which Axies are melee or ranged and whom each skill hits.
- Frozen foes are covered in ice and move slowly; poisoned ones turn pale, with green veins and bubbles.
- A shield is a bubble around the Axie for as long as it lasts.
- The screen never shakes. Flashes can be turned down.

## Not in this version

A view from behind the Axies, more stages, saved progress, multiplayer.
