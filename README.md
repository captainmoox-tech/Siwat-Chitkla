# Steal a Blobby: how to test, publish, and start earning

## 1. Open the game
1. Install **Roblox Studio** (free) from create.roblox.com and sign in.
2. Download `StealABlobby.rbxlx`, then in Studio choose **File > Open from File** and pick it.
3. Press **Play**. The map, conveyor and bases are built by the scripts when the game starts, so the editor looks empty until you press Play. That is normal.

## 2. Test it
- **Solo:** walk to the conveyor and press **E** on a Blobby to buy it. Your cash goes up every second.
- **Stealing:** on the **Test** tab, set Clients and Servers to **2 players** and press **Start**. In one window, buy a Blobby. In the other, walk into that base, hold **E** on it, and run back to your own base.
- **Lock:** the red button by your base entrance locks it for 60 seconds.
- **Sell:** hold **F** on your own Blobby.
- **Rebirth:** use the purple button on the left (the first rebirth costs $50K).

If you see "Couldn't load your save", that's expected in Studio until step 3 is done.

### What makes Steal a Blobby different
- **Growing Blobbies:** every 45 seconds, each Blobby in your base levels up (up to Lv10). It grows bigger and earns up to 2.35x. Big ones slow thieves down.
- **Fusion Lab:** the glowing tank across the conveyor. Merge 2 Blobbies. 7 secret recipes make Hybrids (for example Jellito + Blubbo = Double Jelly). Any other pair always makes the same Blobby one rarity higher. Results are fixed on purpose: random results bought with Robux-bought cash would fall under Roblox's paid random items rules.
- **Server events every 10 minutes** (the first one comes after 3 minutes): Jelly Rain (free Blobbies fall), Golden Hour (2x cash), and Blackout Heist (all locks off for 60 seconds).
- **Friend boost:** +25% cash for each friend in the same server (up to +100%).
- **Index:** collect all 21 Blobbies. Your count shows under your cash.

To test events faster, set `Config.FirstEventDelay` to 20 while testing, then set it back to 180.

## 3. Publish
1. **File > Publish to Roblox**. Give it a name (for example "Steal a Blobby!") and a short description.
2. **Home > Game Settings > Security**: turn on **Enable Studio Access to API Services**, so saving works when you test in Studio.
3. In **Creator Hub** (create.roblox.com/dashboard/creations), open the place's settings and set **max players to 8**. The map has 8 bases.
4. Fill out the maturity questionnaire if Roblox asks for it, then set the experience to **Public**.

## 4. Turn on ways to earn (free to set up)
In Creator Hub, open your experience and go to **Monetization**:
- **Passes:** create VIP (~199 R$), +5 Base Slots (~149 R$), and Speedy Shoes (~99 R$). Put each one on sale, then copy its ID.
- **Developer Products:** create Instant Shield (~29 R$), Server Golden Hour (~79 R$), and Cash Pack (~49 R$), then copy each ID.
- In Studio, open **ReplicatedStorage > Shared > Config** and replace the `0`s at the top with your IDs. Then **File > Publish to Roblox** again.

Items still set to `0` show as "Soon" in the shop, so the game works fine before you set these up. Premium Payouts are automatic: Roblox pays you when Premium members spend time in your game.

## 5. Free promotion
- Record funny moments: last-second steals, getting caught, Rainbow Overlord spawns. Post them as TikTok and YouTube Shorts with the game link.
- Give it a bright icon and thumbnails (we can make these next).
- Update often, adding new Blobbies in `Config.Blobbies`. Updates bring players back.
- Ask friends to play at the same time. Stealing is more fun with people around.

## Changing the game
All the balance numbers (prices, income, lock time, rebirth cost) are in the **Config** script. Change a number, press Play to test, then publish.
