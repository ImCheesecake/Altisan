-- Merchant.lua: what merchants charge for the items recipes use, read from their window when a
-- player opens one and saved for the account: gold for one item, and any currency or item cost.

local _, ns = ...

local Merchant = {}
ns.Merchant = Merchant

local function LinkID(link, kind)
    return tonumber(link:match("|H" .. kind .. ":(%d+)"))
end

local function Cost(index)
    local cost, any = {}, false
    local info = C_MerchantFrame and C_MerchantFrame.GetItemInfo and C_MerchantFrame.GetItemInfo(index)
    if info and (info.price or 0) > 0 then
        cost.gold, any = info.price / math.max(info.stackCount or 1, 1), true
    end
    for c = 1, GetMerchantItemCostInfo and GetMerchantItemCostInfo(index) or 0 do
        local _, amount, link = GetMerchantItemCostItem(index, c)
        for _, kind in ipairs(link and amount and { "currency", "item" } or {}) do
            local id = LinkID(link, kind)
            if id then
                cost[kind] = cost[kind] or {}
                cost[kind][id], any = amount, true
            end
        end
    end
    return any and cost or nil
end

-- Another shop may sell the same item for another kind of cost: only what this one shows changes.
local function Merge(seen, cost)
    local changed = cost.gold ~= nil and seen.gold ~= cost.gold
    seen.gold = cost.gold or seen.gold
    for _, kind in ipairs({ "currency", "item" }) do
        for id, amount in pairs(cost[kind] or {}) do
            seen[kind] = seen[kind] or {}
            changed = changed or seen[kind][id] ~= amount
            seen[kind][id] = amount
        end
    end
    return changed
end

function Merchant.Read()
    if not (GetMerchantNumItems and GetMerchantItemID and GetMerchantItemCostItem) then return end
    local changed = false
    for i = 1, GetMerchantNumItems() do
        local itemID = GetMerchantItemID(i)
        local cost = itemID and ns.ItemUses.IsCraftingItem(itemID) and Cost(i)
        if cost then
            ns.db.merchantCost[itemID] = ns.db.merchantCost[itemID] or {}
            changed = Merge(ns.db.merchantCost[itemID], cost) or changed
        end
    end
    if changed then ns.RefreshWindow() end
end

local function Seen(itemID) return ns.db and ns.db.merchantCost and ns.db.merchantCost[itemID] or {} end

function Merchant.Gold(itemID) return Seen(itemID).gold end

function Merchant.Currency(itemID, currencyID) return (Seen(itemID).currency or {})[currencyID] end

function Merchant.MoveFavorPrices(db, currencyID)
    for itemID, amount in pairs(db.favorPrice or {}) do
        local cost = db.merchantCost[itemID] or {}
        cost.currency = cost.currency or {}
        cost.currency[currencyID] = cost.currency[currencyID] or amount
        db.merchantCost[itemID] = cost
    end
    db.favorPrice = nil
end
