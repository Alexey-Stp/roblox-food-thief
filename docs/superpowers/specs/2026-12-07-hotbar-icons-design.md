# Hotbar icons — design

## Intent

On the play-test, every item in the hotbar showed only its name. The user wants a picture for every item, using images that already exist rather than new artwork.

## Goals

- Each tool the game hands out gets an icon (`Tool.TextureId`). That covers the 9 foods, the bat, the pistol, the rifle and the flying carpet. The night carpet uses the carpet's icon.
- Food lying in the world shows the same picture as its hotbar icon.

**Why the world food changes too:** the old food "textures" in Config weren't food pictures.
- Pizza and Sushi pointed at a *model* ("SPAWN SPAWN SPAWN…").
- Bread pointed at a *place*.
- Burger and Donut pointed at a graffiti image; Cake and Apple pointed at unrelated images.
- Gingerbread and Candy Cane had none.

## Non-goals

- A custom hotbar. Roblox's own backpack shows `TextureId`.
- New artwork, or uploads by the game's owner.

## Approaches

| | Approach | Trade-off |
|---|---|---|
| **Picked** | Existing Creator Store images as `TextureId` | Small change. An image Roblox later removes leaves a blank slot. |
| Rejected | A custom hotbar that draws each tool's 3D model in a ViewportFrame | Needs no outside images, but replaces Roblox's backpack on PC and mobile: a project. The blocky models also read worse at 60 px. |

The user asked for existing images, so the first approach was the obvious pick.

## Icons

Each candidate was found by searching the Creator Store, previewed at hotbar size on a dark slot, and checked against Roblox's asset records on 2026-12-07.
- **Checks passed:** each id is an Image asset (type 1), free, by a creator the Creator Store shows as verified.
- **Why the image id:** `TextureId` needs the image id, not the decal id.
- **Guns:** picked for contrast, since black guns vanish on the dark slots.
- **Public check:** each image's thumbnail must come back as a public `Image`. The first Bread pick (128224518628303) came back `PrivateImage` and might not load in this game, so it was replaced.

| Item | Image id | Image name / creator |
|---|---|---|
| Pizza | 106703465051539 | Pizza_Icon / Drsubscribe |
| Burger | 17342021333 | Burger icon / W3stTheDrag0n |
| Cake | 76008770537472 | Cake / damianypapi1 |
| Bread | 18379435844 | Bread Icon / PLKUPA2 |
| Apple | 77922396709535 | Apple icon / ctccdhntytdg |
| Donut | 17714361801 | Rosquinha / Vnni765 |
| Sushi | 125600473647639 | 1000001245 / skylife04230 |
| Gingerbread | 8146437704 | Gingerbread Man / testingforsites |
| Candy Cane | 85590212785498 | 296621-candy / German Hangout Development |
| Bat | 7309607594 | png / kairu_gamerofc |
| Pistol | 6235381685 | Pistol Icon / isaacdragon888 |
| Rifle | 11927170177 | AR-15 / DesiredEqxual |
| Carpet | 86904114053986 | (red flying carpet) / Heish |

## Design

- **Food icons:** a food's `texture` in `Config.FOOD_TYPES` becomes its one picture. `makeFoodTool` sets it as `TextureId`, and `addFoodDecals` still puts it on top of the food part. All `sideTexture` entries are dropped: an icon squashed onto a thin side face looks wrong. The optional `sideTexture` support stays in the code.
- **Gear icons:** `Config.TOOL_ICONS = { Bat, Pistol, Rifle, Carpet }`. The bat, gun and carpet builders set `TextureId` from it.
- **Tests:**
  - A food tool shows its food's picture.
  - Each gear builder sets its icon.
  - Every icon is an `rbxassetid://<digits>` and no two items share one.
  - A source scan fails if any file creates a `Tool` without setting `TextureId`, so a future tool can't ship without an icon.
- **Docs:** CLAUDE.md's "add a food type" rule says `texture` must be a Roblox *image* id. A new rule says every Tool gets a `TextureId`.

## Left to the builder

Studio check: every slot shows its picture, and table food shows the picture on top.
