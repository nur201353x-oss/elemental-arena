# Think before doing: check a technique before it goes in a job

Nur: "get this to skill ... you ask before doing, you think before doing." He has played a lot of games and had never seen characters turned into cards. He was right to ask.

## The rule
Before any technique, trick or asset idea goes into a job, answer these five questions and write the answers in one line under the idea:

1. **Who shipped it?** Name a real game, engine or official guide that uses it. If nobody did, it is an experiment, and it stays out of the main build (or goes in as a test that must prove a win before it ships).
2. **For what kind of thing did they use it?** Trees and rocks are not characters. Cards are proven for far, numerous, simple things. Character cards are proven only for old style RPGs or far army units, not for people the player walks up to and talks to.
3. **Where does it fail?** Write the failure case. A still card reads wrong at mid range. Baked shadows break on moving doors. A 5 Hz logic tick breaks hit timing if applied to combat.
4. **What is the cheaper safe option?** Low-poly LOD mesh, shorter distance, smaller texture. If the safe option gives most of the win, take it first.
5. **What proves it here?** One number and one picture from our own build. On paper numbers are labelled "on paper". A trick that does not win its number is removed.

## When to ask Nur
Ask when the answer to 1 or 3 is unsure and the change touches what the player sees up close (characters, menus, combat feel, look). Ask one short question, with the risk in plain words. Do not ask for things already proven and small.

## The example that made this rule
I added "NPC cards" to the far-distance plan. Nur asked if any game really does this for NPCs. Checked: cards are common for trees, rocks and buildings, far Total War units use sprite LODs, and old RPGs used billboards for everyone. Modern 3D games keep characters real at talking range, and guides warn still cards read wrong at mid range. New rule: monsters may go flat at 35 m, never mid-fight; NPCs stay 3D up to 45 m and only go flat past 45 m while idle, 3D back on approach or aim.

## Where this applies next
- Every new optimization idea.
- Every asset (cards, textures, icons): is this style used in games that look good on phones?
- Every "AAA trick" copied from another game: keep the part that fits our phone and our art, leave the part that only works at their scale.
