# Changelog

## 0.22.2 (2026-12-23)

Item tooltips now name the quests that need a material, so you don't throw away something you'll want later.

### New

- **Item tooltips:** a material none of your characters craft with now shows the quests that ask for it and how many they need, like "Quest: Crystal Force (10)". Hold Shift to see more. Quests your character can't take, has already handed in or has outleveled (grey) are left out.
- **Item tooltips:** this includes quests that are new in Forever. A few show no number, because the data doesn't say how many they need. A Craftsman's Writ shows only while it is in your quest log.
- **Item tooltips:** a material like that for a quest in your quest log says **Keep it for your quest** in green.

### Changed

- **Item tooltips:** "No use for your characters' crafting" now reads "None of your characters craft with this". The item can still be worth keeping.

## 0.22.1 (2026-12-20)

Opening a plan no longer freezes the game, and recipes are up to date with the newest game build.

### New

- **Plan to the next rank:** the plan card beside the profession window now has the **Make a new plan** button too. It works the plan out again from your current skill and materials.

### Changed

- **Recipes:** updated materials for 217 recipes, including the potions, elixirs and flasks that need fewer herbs since December 11. 70 Tailoring and Leatherworking recipes show the lower skill Forever's trainers ask for.
- **Where to learn it:** more vendors, and five more recipes name what drops them.
- **Plan to the next rank:** zone levels are updated. Burning Steppes is now 52 to 59.

### Fixed

- **Plan to the next rank:** opening the plan no longer freezes the game for a second.
- **Where to learn it:** Smoked Sagefish and Sagefish Delight no longer list the same vendor twice.

## 0.22.0 (2026-12-16)

The plan to the next rank can now use recipes you already hold or can buy at the auction house, and Horde characters see where the First Aid manuals are sold.

### New

- **Plan to the next rank:** the plan can use a recipe sold in a zone your character can't reach yet, if the recipe can be traded. It does so when one of your characters holds it, when Auctionator has a recent price for it, or when another of your characters can reach the vendor. **Recipes to learn** says which: "in your bank", "auction house, about 25s" or who buys it.

### Changed

- **Plan to the next rank:** a recipe that binds when picked up is planned too, once it is in your own bags, bank or mailbox. Under **Farther away**, a place says when its recipes can be traded, and it also shows when the plan has nothing left to make.
- **First Aid and Cooking:** the line about the Expert book says when the book is in your bags or at the auction house, or that it can be traded.
- **Where to learn it:** newer data. Three more recipes name what drops them.

### Fixed

- **First Aid:** Horde characters see who sells the Heavy Silk Bandage and Mageweave Bandage manuals, and the plan can use both. It stopped at Silk Bandage before. Some other recipes also list a vendor they were missing.

## 0.21.0 (2026-12-14)

Characters you no longer play stay out of your suggestions, and deleted characters leave Altisan by themselves.

### New

- **Deleted characters:** a character you deleted disappears from Altisan about a minute after you log in on another one. A chat line tells you. If one stays, right-click it in the sidebar and pick **Forget this character…**.

### Changed

- **Not played any more:** a character you marked this way is no longer named as someone who needs, learns, makes or gathers anything. That covers item tooltips, Gathering, Shopping, the plan and Next up. What it holds still counts, so Altisan still tells you to mail materials from it.
- **Characters:** a character you no longer play has its name in grey, and its row in the overview is dimmed and last.
- **Next up:** a recipe in the bags of a character you no longer play is offered to a character who can learn it. **Nobody has** lists only professions none of your characters has.
- **Where to learn it:** newer data. Centaur Hoofwarmers is listed with both of its vendors, and recipes changed on December 1 show their new materials. Five recipes the game can no longer make are hidden.
- **Plan to the next rank:** zone levels are updated. Burning Steppes is now 51 to 57.

## 0.20.0 (2026-12-13)

The plan now looks past your next rank, and says where to learn each rank. Altisan also moves into the game's own window frame.

### New

- **Plan to the next rank:** the pane says who teaches the next rank, with map pins, and from which skill and level. Under the plan's steps, each later rank has a folded heading: open it for its recipes, crafts and materials, as an estimate.
- **Recipe prices:** nearly every recipe a vendor sells now shows its price, and the plan counts it. Altisan also remembers the prices of merchants you visit.
- **Bug reports:** type **/alt errors** to copy Altisan's saved errors into a bug report.

### Changed

- **Window:** Altisan uses the game's own window frame. The bug report and settings buttons are at the bottom of the sidebar. The Ledger style and the Window style setting are gone.
- **Plan to the next rank:** recipes to learn show in columns: who teaches each, its price and when. Only the step you clicked is highlighted. The pane is wider.
- **First Aid and Cooking:** Artisan lists only the quest that teaches it, not the quest that sends you there.
- **Where to learn it:** more vendors and drops, from newer data.

### Fixed

- **Character page:** scrolling the pane moves a few lines at a time instead of jumping to the end. The same on the settings page.
- **Small windows:** the text beside a heading is no longer cut off.

## 0.19.0 (2026-12-11)

The plan to your next rank is rebuilt. It finds the cheapest way up, lists what to do for it, and keeps itself up to date.

### New

- **Plan to the next rank:** each step shows the skill where its recipe turns yellow, green and grey. Materials show as things to do, in order: mail from another character, take out of your mailbox or bank, buy, make first. What's already in your bags isn't listed. **Before you start** lists the tools a step needs, like an Arclight Spanner, and recipes to learn so you can make a material yourself. **Farther away** shows a zone above your level with a recipe that would make the plan cheaper. Click **Plan with** and the zone's name, for example **Plan with Arathi Highlands**, to use it. The × beside it takes it out again.

### Changed

- **Plan to the next rank:** the plan is the cheapest route to the next rank. It uses what your characters hold and recipes from places you can reach at your level. It makes a material only when that's cheaper than buying it. It updates itself as you level, loot and buy, and says when it changed and what that saves. The setting **Plan the cheapest way, by Auctionator's prices** is gone, since every plan is now the cheapest.
- **Where to learn it:** more of Forever's own NPCs, and a vendor for 15 recipes that had none, among them 12 Leatherworking patterns in Cenarion Hold.

### Fixed

- **Character page and plans:** a character of the other faction now sees their own side's trainers, vendors and quest givers.

## 0.18.0 (2026-12-08)

See what your friends ask for, and fill in the mail for them at the mailbox.

### New

- **Requests:** a **Friends** tab lists what your friends ask for that your characters can mail, A to Z. Click an item to see who asks, how many, and which character to mail it to. Search by item or name.
- **Mailbox:** on the **Send Mail** tab, a card lists the requests this character can fill. Click one to fill in the name and attach the items. You still press Send. Turn it off with **Show friends' requests at the mailbox** in Settings.
- **Chat:** when the game blocks an addon from an action, Altisan names the addon and what it tried, once per kind.

### Changed

- **Requests:** each request says which of your characters to mail it to, under **Mail to**. A search that finds nothing says why.
- **Item tooltip:** a friend's request shows only when the character you're on can mail them, and says which character to mail it to.

### Fixed

- **Characters:** Altisan knows again which ruleset each character is on, so it no longer treats PvE and PvP characters as able to mail each other.
- **Sharing:** after a battleground, friends who share with you get your requests again.
- **Mail:** items mailed to your own character count even when you type the full name.

## 0.17.0 (2026-12-07)

Ask your friends for the materials you need. They see your requests on their item tooltips.

### New

- **Requests:** a new page for the materials you ask friends for. Type a name, shift-click an item into the box, or right-click a recipe and pick its materials with **Ask friends for materials**. Each row shows which recipes it's for and how many you have. Fill in **Stop asking at** and the request ends once your characters have that many.
- **Profession window:** right-click a learned recipe for **Ask friends for materials**.
- **Sharing:** **Share with a friend** on the Requests page, or **Share material requests** when you right-click a player. Once they say yes, you see each other's requests on your item tooltips. They need Altisan too.

## 0.16.0 (2026-12-06)

Shopping can show your materials as a chain: where each one comes from and who needs it.

### New

- **Shopping:** **Show as chain** in the Materials card shows each material between where it comes from and the characters who use it. Click a character for their to-do, in the order you'd do it. Materials you have enough of fold under one line.
- **Character page:** click the name for the character's menu, with **Forget this character…**.

### Changed

- **Where to learn it:** more of the monsters that drop each recipe.

### Fixed

- **Recipes:** when Forever changes a recipe's materials, Altisan shows the new ones once you open that profession's window.

## 0.15.0 (2026-11-25)

The plan to the next rank now uses what you already have.

### New

- **Plan to the next rank:** **Make a new plan** works it out again from what your characters hold now, and says if it's still the best way.

### Changed

- **Plan to the next rank:** uses the materials your characters already have first, instead of what a vendor would pay for them, and keeps the same plan until a step can't be done.
- **Forever data:** more recipes show who drops them.

### Fixed

- **Characters:** since Forever removed realms from names, characters showed up twice or went missing. Each one shows once again, characters on your other ruleset are hidden by default again, and plans no longer count on mail between rulesets.

## 0.14.1 (2026-11-24)

Newer Forever data: vendors for more items, more recipe drops, and city NPCs on the city's map.

### Changed

- **Shopping and the profession window:** vendors for more of Forever's own items, and more vendors where only a few were listed.
- **Where to learn it:** more recipes show who drops them.
- **Map pins:** trainers and vendors in Stormwind, Ironforge, Darnassus and Thunder Bluff now show the city as their zone, and their pin goes on the city's map.
- **Forever data:** the newest LibItemDB, LibQuestDB and QuestieDB.

## 0.14.0 (2026-11-17)

The profession window now shows where to get each material you're missing, right beside it.

### New

- **Profession window:** beside each material you're short of, a line says where to get it: who on your account has it, that vendors sell it and for how much, or that you can make it. Recipes with 5 or more materials keep the list on Altisan's card.
- **Altisan's cards:** a handle past the side tabs slides them out of the way and back. It remembers your choice.

### Changed

- **Settings:** **Show Altisan's cards** is now **Show the recipe card**. The new **Beside Blizzard's window**, under the plan, hides only the plan card.

## 0.13.3 (2026-11-17)

Item tooltips now say who can use a material later, so you don't sell what an alt will need.

### Changed

- **Item tooltips:** a material only used by recipes your characters will learn later now says who can use it and at what skill ("Malric can use it at 160") instead of "No use". With Shift, each recipe you haven't learned shows the skill it needs. An empty line now keeps Altisan's lines apart from other addons'.

## 0.13.2 (2026-11-16)

Newer recipe data: Forever's skill for more recipes, more drops, and Beneris's enchants for the Horde.

### Changed

- **Where to learn it:** more Tailoring, Alchemy and Herbalism recipes ask for Forever's skill, and more recipes show who drops them.
- **Merchant's Favor:** Horde players see Beneris for six more enchants.
- **Forever data:** the newest LibProfessionDB and QuestieDB.

### Fixed

- **Item tooltips:** enchant scrolls and engineering devices no longer say who can learn them.

## 0.13.1 (2026-11-16)

Newer recipe data: Merchant's Favor prices up front, Forever's skill for more recipes, and more dungeon drops.

### Changed

- **Merchant's Favor:** recipes show their price before you've opened the quartermaster's shop.
- **Plan to the next rank:** when a recipe turns yellow now matches the game for 44 more recipes.
- **Where to learn it:** Leatherworking and First Aid recipes ask for Forever's skill, often 5 to 25 points lower than before.
- **Coverage:** 41 more recipes that only drop in dungeons are under Dungeon or raid, with their dungeons named.
- **Forever data:** the newest LibProfessionDB, LibItemDB and QuestieDB.

### Fixed

- **Quest tracker:** with Shortest Path or another ForeverCore addon, Keep in stock now sits in ForeverCore's column, and ForeverCore's quest list setting works again.

## 0.13.0 (2026-11-13)

A plan for Cooking and First Aid, recipes bought from vendors in every plan, and Shopping in whole merchant stacks.

### New

- **Plan to the next rank:** Cooking and First Aid get the plan too, in their profession window and on the character page.
- **Plan to the next rank:** recipes sold by a vendor count, not only a trainer's. The step is tinted and its tooltip says to buy the recipe first; **Add plan to shopping list** puts the recipe on Shopping.
- **Plan to the next rank:** at the top of a rank it says how to go on: Expert Cooking and First Aid from a book, with its price and who sells it; Artisan from a quest, with who starts it.

### Changed

- **Plan to the next rank:** with Auctionator, a material you can only farm yourself counts as more work, so the plan picks fish from the auction house over Dig Rats.
- **Shopping:** To buy says what a merchant hands over: "5 × Empty Vial, 20c", not one vial at a time.
- **Coverage:** cleaner columns: no Also ready column, Requires on one line ("25, 5 to go"), and a wider list of professions.
- **Where to learn it:** a recipe sold by a vendor shows the vendor, not trainers who don't teach it on Forever (Spotted Yellowtail: Gikkix).
- **Forever data:** where to learn 769 of Forever's own recipes (was 729), and vendors from LibItemDB's Forever lists.

### Fixed

- **Shopping:** vendor prices are for one item: vials, spices and drinks were 5 times too dear.
- **Coverage:** First Aid's new Forever recipes, such as Minor Healing Potion, say Trainer once a trainer has listed them.

## 0.12.0 (2026-11-11)

A plan to your next profession rank, Merchant's Favor recipes, and a Source menu on each character's recipes.

### New

- **Plan to the next rank:** what to craft to reach your next rank, using what your characters already hold. **Show plan** on a character's page shows every step, and **Add plan to shopping list** puts it on Shopping.
- **Profession window:** a second card shows the plan: what to make, in order, and the materials it takes. **Open plan in Altisan** opens it in full.
- **Settings:** **Show a plan to the next rank** turns the plan off. **Plan the cheapest way, by Auctionator's prices** plans by your auction house prices instead.
- **Merchant's Favor:** recipes sold by profession quartermasters, like Jim'bek, say they cost Merchant's Favor, not gold. The price shows once one of your characters opens that shop.
- **Character page:** a **Source** menu beside Slot and Stats: Trainer, Vendor, Merchant's Favor, Quest, Drop, Dungeon or raid, with a count for each.
- **Trainers:** talking to one saves the skill each recipe needs on Forever, often lower than Altisan showed before.

### Changed

- **Coverage:** **Merchant's Favor** and **Dungeon or raid** filters. Where names the dungeon or raid ("Dire Maul", "4 dungeons").
- **Shopping:** To buy has a **Bought with Merchant's Favor** group, left out of **Send to Auctionator**.
- **Quest tracker:** Keep in stock shows the account's stock on every character, as the Gathering page does.
- **Character page:** You can learn now ends with a **Show all N in the list** button.
- **Forever data:** where to learn 729 of Forever's own recipes (was 519) and who sells 2,306 items (was 1,089), from QuestieDB's newest data.

### Fixed

- **Window:** long names and notes wrap and their row grows at any window size, instead of being cut with "..." or drawn over the next line.
- **Recipe lists:** yellow and green skill-up colors match the game's.
- **Character page:** the search box's outline no longer stays behind the plan's title.

## 0.11.0 (2026-11-09)

Profession cooldowns, a card beside the profession window, and what you keep in stock in the quest tracker.

### New

- **Profession window:** a card beside it says which materials you're missing and who on your account holds them, that a vendor sells them, or that you can create them, and who else knows the recipe. **Show Altisan's card** in the settings turns it off.
- **Cooldowns:** every character's transmute, Mooncloth and Salt Shaker timers, in the recipe pane. Next up says who can use one again.
- **Quest tracker:** **Show in quest tracker** on the Gathering page lists the herbs and ore you keep in stock and are still short of, wherever you are. Click a line to open it on Gathering.

### Changed

- **Gathering:** **By zone** has a continent and a zone menu with every zone, and names what you're short of on its zones.
- **Gathering:** **Keep in stock** takes any number: type it in, or change it one at a time.
- **Gathering:** where a herb grows or ore is mined: most nodes first, the zone you're in marked, then **Show N more**. Quest items like Root Sample are left out.
- **Who holds it:** each character is named once: "Malric 3 (2 in bank)".
- **Names:** a character's surname shows when another character shares the first name.
- **Window:** characters on other rulesets are hidden. Settings: **Show other rulesets** brings them back.
- **Window:** the Altisan look has Blizzard's window frame. The Blizzard look is gone; if you used it, Altisan opens in the Altisan look.
- **Shopping:** vendors for Forever's own items, like Mote of Magic.
- **What's new:** easier to read; older versions fold to one line.

### Fixed

- **Window:** clicking the profession window brings it in front of Altisan.
- **Shopping:** Backspace no longer empties the **Copy list** box.

## 0.10.1 (2026-11-05)

No more "Altisan has been blocked" message from the game's options.

### Fixed

- **Settings:** after opening Altisan's settings, the game's Audio page no longer says "Altisan has been blocked from an action". The page looks the same, but the options search box no longer finds Altisan's settings.

## 0.10.0 (2026-11-04)

Ready for launch: your mailbox counts, a Gathering page, a leather window, and recipes you'll never make out of the way.

### New

- **Gathering:** a page for the whole account's herbs and ore: what you're short of, what's in stock, by zone, and **Find a herb or ore**. **Keep in stock** sets how many you want; **Add to shopping list** puts what's missing on Shopping's To buy.
- **Mailbox:** crafting items in each character's mailbox count wherever Altisan says who holds what, as "(mail)". Items you mail to your own characters count the moment you press Send.
- **Recipe lists and Coverage:** right-click a recipe, **Ignore on every character**: it leaves Next up, Coverage's counts and item tooltips, and waits behind **Show 1 ignored**. Coverage lists them under Ignored, with a × to undo.
- **Settings:** **Window style** > **Ledger**: Altisan in a painted leather cover.

### Changed

- **Recipe tooltips:** the three nearest trainers or vendors your faction can use, with their zones. Hold Shift for more.
- **Where to learn:** Forever's own recipes now say who sells them, what drops them and which quest gives them.
- **Shopping:** vendors are named in German, Spanish, French, Korean, Russian and Chinese too.
- **Icon:** a painted ledger, on the minimap button and in the AddOns list.

### Fixed

- **Camp:** works on German, Russian, Korean and Chinese clients.
- **Recipe lists:** two recipes with the same name in your language no longer hide each other.

## 0.9.0 (2026-10-20)

A calmer character page, and a shopping list that crafts what it can.

### New

- **Character page:** the list on the left, the recipe you pick on the right: where to learn it with pins, materials, who holds them, the two track buttons. With nothing picked, the right side shows what gives skill now and what you can learn.
- **Shopping:** a material one of your characters can make is made, not bought, and **Create first** says who makes what. Its own materials go on the list instead (2 bolts short: 6 Wool Cloth).
- **Shopping:** To buy is split into **From vendors**, with prices, and **Auction house**. Only the auction house items go to Auctionator.

### Changed

- **Character page:** **Show** replaces the four filter buttons. Its first choice, **What you can use**, folds the recipes you need more skill for into one line per category.
- **Character page:** a row ends with what you can do: "learn" or "needs 150". Scan times are in each profession tab's tooltip.
- **Where to learn:** words instead of counts: "World drop", "2 vendors". A recipe that drops and is found in lockboxes says World drop.

### Fixed

- **Where to learn:** lockboxes are named as lockboxes, not as the enemy that shares their number.
- **Camp:** Herbalism's and Skinning's camp objects no longer say "can learn it" before you have the skill.

## 0.8.0 (2026-10-20)

Where to learn every recipe, and tracking it.

### New

- **Coverage and recipe lists:** where to learn it: your faction's trainers, vendors and quest givers, nearest first, with a map pin.
- **Coverage and recipe lists:** **Track materials** puts a recipe in the quest log, even for another character (at their next login). **Add to shopping list** puts it on Shopping.
- **Coverage:** recipes grouped by rank, Apprentice to Artisan, each one folds; filters by where to learn it.
- **Lists:** a tracked recipe's row is faintly warm.

### Changed

- **Shopping:** a craft you haven't learned lists its recipe first under Materials, and puts it on To buy.
- **Character page:** Horde and Alliance in their colors, the scan line's professions stand out, and Tracked in the legend.
- **Coverage:** character names in class colors; tooltips start with the crafted item.
- **Coverage:** when only the other faction sells or teaches a recipe, it says so, and whether the recipe can be traded.

### Fixed

- **Settings:** no Lua error when the list scrolls or opens again.
- **Mail plan and item tooltips:** never name a character of the other faction or realm.
- **Coverage:** the Trainer and Vendor filters only count what your faction can use.
- **Window:** lines stay even and still while you resize, and Camp resizes without lag.

## 0.7.1 (2026-10-18)

- **What's new:** this page. After an update, a dot by it in the sidebar until you've read it.
- **Bugs and ideas:** the speech bubble in the title bar has the address to report a bug or share an idea. It's also at the top of Altisan's settings.

## 0.7.0 (2026-10-17)

First public beta, for WoW: Forever.

- **Overview:** every character's professions on one page, and Next up: what's worth doing now.
- **Item tooltips:** which of your characters craft with a material, and how many you hold.
- **Recipe lists:** every recipe, learned or not, with filters for skill, slot, armor type and stats, and where each one is taught.
- **Coverage:** recipes your account doesn't know yet, and which character can learn them.
- **Shopping:** track crafts, count materials across every character's bags and banks, a mail plan, and a shopping list for Auctionator.
- **Camp:** what each character can bring to a camp, and which Blueprints to look for.
