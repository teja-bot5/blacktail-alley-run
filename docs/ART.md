# Where the art comes from

Every painted sprite in `assets/art` is cut from `docs/art-reference.png`:

1. HUD, cats, fish and signs were removed and the holes filled with LaMa inpainting.
2. The picture was upscaled 2x with Real-ESRGAN (anime 6B).
3. Buildings, clouds, towers, trees, props, the cat's face and the HUD icons were masked out and saved at 2 px per game unit.
4. Brand names and foreign-language signs in the reference were painted over. The boards use generic trades only, set in Ramabhadra (OFL) and Teko (OFL). On-screen type is Lilita One, matched to the numerals in the reference, with Baloo 2 for small text (`scripts/lettering.gd`).

Drawn in code on top: the cat's body (so it can gallop, flip and slide), the kite, the charpai net, wires, pigeons, dust and light.

Colour rule: blue rug = duck. Red rugs are scenery.

Before a store release, make sure you hold the rights to `art-reference.png`; the whole look is derived from it.
