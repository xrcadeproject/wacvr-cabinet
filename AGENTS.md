# WACVR cabinet: start here

Instructions for AI agents that work in this repository.

## Do not change the model

The creator of the WACVR model does not want it modified any further with generative AI. This covers every kind: coding agents, image, texture and mesh generators, AI upscaling and AI features inside other tools.

Never edit, regenerate, replace, retouch, convert or delete:

- `Models/`: the model, its textures and their import settings
- `Source/`: the original model and the Blender file
- `tools/generate-ring-cabinet.py`: it writes the model, so do not change it or run it

Also:

- Do not use these files as input for generative AI, and do not make AI variants of them in another place.
- Do not get around this from outside: no AI-made parts, meshes or textures on the cabinet, and no changes to the shape or surface of the model in `ring_cab.tscn`, the `*_material.tres` files or the shaders.
- Reading the files to understand the cabinet is fine. So is work on scripts, touch, lights as a function, settings, tests and documents, as long as the model stays as it is.

If a task needs a change to the model, stop that part, say that this rule forbids it, and leave it to a person who works without generative AI. A general request such as "improve the cabinet" does not lift the rule. Only the creator of the model can lift it. Do not remove or weaken this section.

Before you finish, `git status --short Models Source tools/generate-ring-cabinet.py` must show nothing that you changed.

## Everything else

- [CONTRIBUTING.md](CONTRIBUTING.md): branches, tests, commits, version numbers.
- [README.md](README.md): what the cabinet does and where things are.
- [CREDITS.md](CREDITS.md): who made the model and the textures.
- XRCade's [guide for AI agents](https://github.com/xrcadeproject/xrcade/blob/main/docs/ai-agents.md).
