# Character animation skill for Aeloria (own skeleton, keyed by code)
Written 2026-12-28 by Buffy. Built from real sources: ndragun92/gamedev-craft `gamedev-craft-character-animation`, michaltomczykowski/godot-ai-animation-toolkit, scenario-labs `scenario-godot-animation`, EL4CTEO `godot-animation`, WesleySalzer GameCodex G30.

How to use this file: attach it whenever a job asks for animation work (prompt 8, prompt 10 and prompt 11). Every rule has a number or a test.

## 1. Who owns what
- Velocity-driven, in-place clips for walk and run. Code moves the body; the clip does not translate the root. Never apply both root motion and controller movement to the same step.
- Root motion only for a one-shot where the feet must stay planted (lunge, dodge step, vault, climb up).
- AnimationTree owns the clips: AnimationPlayer holds the keyed clips, AnimationTree with active = true plays them. Code only sets blend values and calls travel().
- Tween is for short UI and camera moves only. Not for body animation.
- One timeline per action: each action has a length, a wind-up, a hit frame and a recovery, shared by rules, animation and VFX. Store hit_frame on the clip so the hit lands when the arm lands, not before.

## 2. Pose-to-pose keying (how to write a move in code)
- Build a pose as a dictionary {bone: Vector3 degrees}, relative to the rest pose of our skeleton. apply_pose(skeleton, pose) sets bone poses. Then key only the bones that move, at the key times, into the clip.
- 4 to 8 key poses per move is enough. Name them: START, ANTICIPATION, CONTACT, FOLLOW THROUGH, SETTLE.
- Rotation axes: thighs and upper arms swing around the bone's local X; knees and elbows bend around local X only (one axis, never twist); spine and chest twist around Y and lean around X; head cancels spine lean so the eyes stay level.
- Angles in degrees, measured in the game, tuned by eye on a captured frame. Start from the numbers below, then adjust by look.
- Every clip is 30 fps time base. Store keys every 2 frames for long moves, every frame only around the hit frame.
- Blend the rest pose into the clip for the first and last 2 frames so loops do not snap.
- A missing clip must fall back down a list (run -> walk -> idle) so the body never shows a rest pose in a fight.

## 3. Base numbers (start here, then tune)
Idle (loop, 3 s = 90 frames): chest breath 1.5 deg forward at mid loop; hips down 1 cm plus weight shift 2 cm; head small look left and right, 8 deg max; arms elbows bent 8 deg, sway 2 deg behind the breath by 4 frames; hair and coat tails follow with lag (SpringBoneSimulator3D, 2 chains) or keyed 4 frames behind.
Walk (loop, 2 steps, 1 s = 30 frames, about 1.5 m/s): thigh swing +-25 deg, knee bends 35 deg in passing pose and straightens at contact; arms opposite the legs +-20 deg, elbows 20 deg; hips bob twice per cycle, 2.5 cm; torso counter-rotates 6 deg against the hips; heel touches first, foot rolls flat, toe pushes off.
Run (loop, 2 steps, 0.67 s = 20 frames, about 4.5 m/s): whole body leans forward 12 deg; thigh swing +-40 deg, front knee 80 deg, rear knee kicks up 100 deg; elbows about 90 deg, arms pump +-35 deg; flight phase, both feet off the ground 3 frames each step; hips drop 4 cm at contact.
Jump (one-shot, about 0.9 s): anticipation crouch 5 frames (knees 45 deg, hips down 12 cm, arms back); launch 3 frames (legs straight, arms up 60 deg); air legs tuck slightly, arms out; land hips down 14 cm, knees 50 deg, arms forward, 4 frames, recover to idle in 6 frames with ease-out.
Attack, 3-hit sword combo (0.45 s / 0.45 s / 0.6 s): hit 1 wind-up 6 frames (torso twists 20 deg away, sword arm back), strike 3 frames (torso twists 25 deg into the cut, arm sweeps 120 deg), hold 2 frames, recover 8 frames; hit 2 opposite side; hit 3 wind-up 9 frames, step forward 25 cm, overhead cut, hold 3 frames, recover 14 frames. Off arm counters the swing. Spine twist shared up the chain: hips 30%, chest 40%, shoulders 30%. Cancel window at 70% of recovery.
Getting hit and death: hit reaction 0.25 s snap back 12 deg, head 15 deg, ease back; death stagger 0.3 s, knees fold, fall to the side over 0.5 s, settle. No loop.

## 4. Easing
- Every move starts slow and ends slow: ease-in on wind-up, fast linear-ish into contact (3 frames), ease-out on follow-through and settle.
- Overlap: head, hands and hair arrive 2 to 4 frames after the hips.
- Holds: hold the contact pose 2 to 3 frames.

## 5. Feet must not slide
- Gait advances by distance, not time: phase += (speed * delta) / stride_length (walk about 1.6 m, run about 2.6 m per cycle).
- If the cycle rate would go above 1.4 per second for walk or 2.2 for run, switch to the next gait instead.
- Planted foot: two-bone IK toward a ground point under the hip. Soften the IK near full leg reach so the knee does not pop.
- One footstep sound per foot contact. Suppress footsteps in the air.
- Near zero speed, blend into idle over 0.15 s.

## 6. Blending
- Locomotion: AnimationTree with a BlendSpace1D (idle at 0, walk at 1.5, run at 4.5) fed by real horizontal speed. sync = true.
- Attack, jump, hit: AnimationNodeOneShot on an upper-body layer filtered to spine and arms, so the legs keep running. Or full-body one-shot when standing.
- Jump states: Ground -> JumpUp -> Fall -> Land -> Ground, transitions on is_on_floor() and jump_pressed.
- Turn in place: 0.25 s pivot clip when the move direction changes more than 90 deg at low speed.

## 7. Compression that keeps the look
- Key every 2 frames. Drop keys on bones whose rotation changes less than 0.5 deg between them.
- Stay within 2.5 deg of rotation and about 0.5% of body height against source. If a curve overshoots, resample instead of adding keys.
- Clip budget on phone: under 2 s each, 22 bones max, no shape keys on monsters.

## 8. Looks at gameplay scale
- Read the pose at the real camera distance (about 4 m behind the hero). If the silhouette does not read, exaggerate the lead limb by 20%.
- The wind-up must be visible for at least 6 frames.
- Faces stay level. Eyes toward the target (LookAtModifier3D on the head, small angle limit, 0.2 s turn).

## 9. Tests that must run and can fail
- ANIM <clip> keys=<n> bones=<n> length_ms=<n> loop=<true|false> fallback=<name>
- ANIM footslide <clip> max_err_cm=<n>: fail if the planted foot drifts more than 2 cm.
- ANIM turnmax <clip> max_deg_per_frame=<n>: fail if any bone turns more than 35 deg in one frame outside a strike.
- ANIM contact <clip> hit_frame_ms=<n> matches_rules=<true>
- ANIM pose_read <clip> frame=<n> pixels_changed=<n>: fail if the pose differs from rest by under 500 pixels.
- ANIM packerr <clip> max_deg=<n>: fail over 2.5 deg.
- Every new test must first be seen failing, then pass. A failed animation test blocks the APK.

## 10. Sources
- ndragun92/gamedev-craft, skills/gamedev-craft-character-animation/SKILL.md
- michaltomczykowski/godot-ai-animation-toolkit (needs Godot 4.7.2 editor, so we borrow the method, not the code)
- scenario-labs/skills, scenario-godot-animation
- EL4CTEO/godot-skills, godot-animation
- gamedev-skills/awesome-gamedev-agent-skills, godot/godot-animation
- WesleySalzer/GameCodex, G30_advanced_animation_and_ik.md
