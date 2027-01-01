# Human Brutalising Simulator 2 — Godot plan

18+, extreme gore, single player sandbox, first person. Photoreal **and** 60 fps on an RTX 5060 / 16 GB / 6 cores.
Built from 100 answers (Dec 2026). The Unreal version is archived in `archive/unreal_Grimtown2`.

## Engine
- Godot **4.8** (same as Grimtown), **Forward+**, Vulkan.
- Fresh project; copy what works from Grimtown (`C:\Users\bypassadmin\Downloads\cool ass sjot`).
- Heavy code (crowd, ballistics, cutting meshes) in **C++ GDExtension**; game logic in GDScript.
- Physics: **Jolt**.
- NVIDIA: normal Godot + the **latency-upscaling** GDExtension (Reflex, DLSS upscaling, DLSS Frame Generation).
  It targets 4.7, so it may need fixing for 4.8. FSR 2 is the fallback. DLSS runtime DLLs are installed by the user (licence).

## Speed rules
- 60 fps at 1080p on High always wins; then maximum looks. Ultra may go below 60.
- Occlusion culling, visibility ranges (HLOD: far blocks swap to merged low-poly meshes).
- City in chunks per block, loaded on a background thread.
- Repeated things (cars, lamps, bins, trees) in MultiMesh per chunk; swapped for a real physics object when hit.
- Crowd: ~100 real skeletons near, the rest vertex-animated MultiMesh. ~3,000 people.
- Interiors stream in within ~30 m of a door.
- Disk budget 16 GB.

## Look
- Lighting: SDFGI + SSIL + SSR. Shadows: 4 cascades, soft, plus contact shadows.
- Physical sky + volumetric clouds, light volumetric fog, **fixed golden hour** (no day cycle).
- AgX tonemapping, gentle auto exposure, bloom + lens dirt, film grain + vignette. No motion blur, no DOF.
- Textures 2K: Poly Haven / ambientCG, plus Megascans **only where the licence allows Godot: ask the user for each one**.
- Against tiling: macro variation, stochastic tiling, grime decals, wet patches / puddles. Parallax occlusion close up only.

## Map: huge island, GTA-style (original, not a copy of any real game map)
- Terrain3D for hills and coast; FFT ocean with shore foam; dense GPU grass near the player.
- Districts: glassy downtown towers, beach / waterfront strip with pier, rough industrial docks (containers, cranes),
  hillside rich houses + suburbs.
- Hand-placed landmarks (tower, mall, stadium, pier, hospital, police HQ) + procedural filler.
- Buildings from **modular kit meshes**; unique shopfronts with made-up brands and lit signs, billboards and parody ads,
  street clutter (bus stops, power poles and wires, graffiti, food trucks, scaffolding, traffic lights).
- **Every building enterable**: interiors streamed; procedural room templates everywhere, hand-made for key places.
  Furniture from Sketchfab CC-BY (credits list).
- Roofs: pitched tile roofs on houses, parapets, rooftop clutter, climbable rooftops.
- Whole city visible with LOD. Trees: Poly Haven trees, wind sway, shootable leaves / branches.
- Off-limits: no airport, no schools, no religious buildings, no children.

## People
- Rocketbox, upgraded to a "MetaHuman-style" look (better faces and skin baked onto them).
- Skin: subsurface scattering, pore detail normals, wetness from sweat / blood, better hair shader.
- Outfit colour tinting for variety.
- Animation: **motion matching** on mocap clips.
- Faces: blinking + eye look-at, fear / pain expressions, lip sync with voices, death face.
- Behaviour: daily routines, groups and conversations, fight back / hide, film on phones / call the police.
- Voices: best modern AI voices, many NZ-accent people, screams from sound libraries. Must not sound fake.

## Gore
- Shader wounds + real mesh holes.
- **Dynamic dismemberment: cut exactly where the hit lands**, with skin, fat, muscle, bone layers; organs in the torso.
- Severed parts: physics, bleed and drip.
- Blood: GPU particles + decals + growing pools; clothes soak; exit wounds; bloody footprints; blood on the gun and screen.
- Bodies and blood stay 60 s.

## Weapons
- **AK-47**: new high-detail Sketchfab CC-BY model with full PBR (roughness).
  Fire modes, attachments, ammo types (FMJ, hollow point, AP).
- **RPG-7**: hand-loaded rockets, PGO-7 optical sight, visible rocket flight + smoke trail, unlimited rockets.
  Explosions throw bodies and dismember, fireball, smoke, debris.
- **Knife** melee (uses the dynamic cutting).
- **Every gun action is animated by hand**, nothing magic: attach / remove each attachment, change mags to swap ammo,
  check mag / chamber, thumb the fire selector, both hands grip properly, animated reloads, sway and inertia,
  real picture-in-picture scopes.
- No ammo counter: check the mag by hand.
- Muzzle: flash light + sprite + thin soft smoke wisps (Grimtown's smoke looked bad: no blocky puffs).
- Impacts: material-specific holes and dust, breakable glass, destructible props.
- **Stress (like Bodycam)**: raised by gunfire, being shot at and police; makes reloads fumble.

## Vehicles
- Parked + driving traffic, steal any car. Grimtown's 7 cars + new detailed CC-BY ones.
- Arcade-realistic GTA-ish handling. Deforming bodywork, parts fall off, run-over gore.

## Police
- On, toggle in settings. Patrol cars + chases; tactical AI (cover, flanking).

## Player
- Full body visible. Lean, prone / crawl, vault / climb.
- Realistic damage: bleeding, limping, bandage by hand.
- Almost no HUD.

## Audio
- Gun echo / reverb off buildings, city ambience, occlusion behind walls, real-sounding voices.

## Game shell
- Settings: presets + every option. Main menu over a live 3D city. No saves. 18+ warning kept.

## Workflow
- Private GitHub repo for this project (LFS for big files).
- **Build order: gore and the gun first**, then look / city, people, cars, police.
- Screenshots + playable .exe at each milestone.

## Graphics answers (130-question round, Jan 2027) — these override older lines above where they clash
- Speed: 60 fps, DLSS Quality + DLSS frame gen kept on. If too heavy, cut shadows first. Precompile shaders at start. Smooth dither LOD fades. Medium sharpening.
- Surfaces (FIRST TO BUILD): parallax bumps on every surface type; real blade grass out to ~30 m that bends, takes blood, burns, flattens from explosions; sun makes leaves/grass glow.
- City: lived-in, current style, all street props (breakable, debris fades), facade detail, a few wires, leafy trees, blowing leaves/paper/flags, all wall materials, CC0 decals (dirt, cracks, graffiti, markings), some tags. Bullet holes + blood fade quickly. Rust/edge wear on metal, smudges on glass. Steam from manholes, moths at lamps.
- Puddles everywhere: rippled by bullets/steps/rain/drips, tinted by blood.
- Reflections: shiny floors slightly blurry; shop windows see-in, crack then shatter into lots of shards; full body in reflections; dark tinted towers. No bathroom mirrors.
- Volumetrics: heavy always, all beam types, warm haze, dust in beams (indoors too), distance haze. Muzzle/flamer/explosions/blood mist show in haze; bullets cut swirls through smoke. Heat shimmer from fire, explosions, barrels, hot roads.
- Lighting: sharp-near/soft-far shadows, contact shadows, realistic AO, best GI. Muzzle flash, explosions and flickering fire cast light WITH shadows. Neon casts coloured light. Night lights: shadows only nearby. Player casts a shadow.
- Look: natural film grade, chromatic aberration, subtle DOF always, no motion blur, bright sun, eye adaptation, subtle bloom, moving 3D clouds, no cloud shadows, time frozen. No HDR output; brightness setup screen at first start.
- Night: moon + few stars, orange city glow on clouds, neon, lit windows, flickering lights, traffic lights.
- Weather: rain, fog, storm, snow. Full wet look; rain streaks lit by lamps, distance rain mist, rain running down glass (no lens drops). Snow footprints, blood on snow, breath. Lightning with shadows.
- People: pore + subsurface skin, wet shiny eyes, expressions, simple hair, clothes wrinkles + bullet holes, clothes soak blood, get wet/sooty.
- Gore look: dark realistic blood that dries darker, shiny fresh pools, wall splats drip down, blood on screen when close, skin/fat/muscle/bone wound layers.
- FX: good flipbook fire, smoke ~10 s lit by fire/lamps, scorch marks fade slowly, concrete dust+chips, bouncing metal sparks, casings bounce then vanish, bright tracers. No kicked-up dust, skid marks or wet footprints.
- Guns: wear, reflections, heat/smoke, dirt/blood. Real PGO-7 scope picture. Gun uses world FOV.
- Interiors: fully furnished, steady shootable lights.
- Cars: moving traffic, simple paint, damage = bullet holes + glass; shot cars leak fuel with sheen that can ignite.
