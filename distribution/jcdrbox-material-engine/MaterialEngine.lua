-- JB26.3.34 | WoW Forever Material Engine (Lua 5.1)
-- No inventory reads, network sync, polling, tickers or SavedVariables writes.
-- Generated recipe records carry sources; unverified items stay unresolved.
local PG = assert(HaploBoxProfessionGuide, "Profession Guide data must load first")
local M = {}
PG.Materials = M
M.RECIPES = __JCDR_RECIPES__
M.RAW = __JCDR_RAW__
M.VERSION = "JB26.3.34"

local function integer(n, allowZero)
    return type(n) == "number" and n == math.floor(n)
       and n >= (allowZero and 0 or 1) and n <= 10000000
end
local function add(t, key, amount)
    t[key] = (t[key] or 0) + amount
end
local function clamp(n, low, high)
    return math.max(low, math.min(high, n))
end

-- Accepted stock is explicitly supplied by a caller; never silently read bags.
-- Unknown inventory is NOT represented as confirmed zero.
function M.Compute(targets, options)
    options = options or {}
    if type(targets) ~= "table" then return nil, "targets must be a list" end
    if options.stock ~= nil and type(options.stock) ~= "table" then
        return nil, "stock must be a table when supplied"
    end
    local suppliedStock = options.stock or {}
    local stock = {}
    for item, amount in pairs(suppliedStock) do
        if type(item) ~= "string" or not integer(amount, true) then
            return nil, "invalid stock entry"
        end
        stock[item] = amount
    end
    for _, target in ipairs(targets) do
        if type(target) ~= "table" or type(target.item) ~= "string"
            or target.item == "" or not integer(target.count, true) then
            return nil, "invalid target entry"
        end
    end
    local result = {
        requested = {}, required = {}, crafts = {}, produced = {},
        stockUsed = {}, stockRemaining = stock, raw = {},
        unresolved = {}, surplus = {}, stockStatus =
            options.stock == nil and "unknown" or (options.stockStatus or "supplied"),
        estimated = false, recipeVersion = M.VERSION,
    }
    local carry = {}
    local stack = {}
    local function demand(item, quantity, depth)
        if quantity == 0 then return end
        if depth > 64 then error("recipe nesting exceeds safe depth") end
        if stack[item] then error("recipe cycle: " .. item) end
        add(result.required, item, quantity)
        local extra = math.min(quantity, carry[item] or 0)
        if extra > 0 then
            carry[item] = carry[item] - extra
            quantity = quantity - extra
        end
        local onHand = math.min(quantity, stock[item] or 0)
        if onHand > 0 then
            stock[item] = stock[item] - onHand
            add(result.stockUsed, item, onHand)
            quantity = quantity - onHand
        end
        if quantity == 0 then return end
        local recipe = M.RECIPES[item]
        if recipe then
            assert(integer(recipe.output), "invalid recipe output: " .. item)
            local number = math.ceil(quantity / recipe.output)
            local made = number * recipe.output
            add(result.crafts, item, number)
            add(result.produced, item, made)
            carry[item] = (carry[item] or 0) + made - quantity
            stack[item] = true
            for _, ing in ipairs(recipe.ingredients) do
                assert(type(ing.item) == "string" and integer(ing.count), "invalid ingredient")
                demand(ing.item, number * ing.count, depth + 1)
            end
            stack[item] = nil
        elseif M.RAW[item] then
            add(result.raw, item, quantity)
        else
            -- A missing recipe must NOT be mislabeled as a farmable raw resource.
            add(result.unresolved, item, quantity)
        end
    end
    local ok, err = pcall(function()
        for _, target in ipairs(targets) do
            add(result.requested, target.item, target.count)
            demand(target.item, target.count, 0)
        end
    end)
    if not ok then return nil, tostring(err) end
    for item, quantity in pairs(carry) do
        if quantity > 0 then result.surplus[item] = quantity end
    end
    result.complete = next(result.unresolved) == nil
    result.exactRecipes = result.complete
    return result
end

function M.ForOutput(item, quantity, options)
    return M.Compute({{item = item, count = quantity}}, options)
end

-- The old .33 guide stores full-range *estimated* craft/material totals.
-- This interpolation is explicitly a planning estimate; no guaranteed
-- skill-up rate or missing material recipe is invented.
function M.RemainingCrafts(step, skill, goal, manualBrowse)
    if type(step) ~= "table" or not integer(step.crafts or 0, true)
        or type(step.from) ~= "number" or type(step.to) ~= "number"
        or step.to <= step.from then return nil, "invalid guide step" end
    if step.crafts == 0 then return 0 end
    local from = step.from
    local current = manualBrowse and from or clamp(
        type(skill) == "number" and skill or from, from, step.to)
    local limit = manualBrowse and step.to or clamp(
        type(goal) == "number" and goal or step.to, from, step.to)
    local remaining = math.max(0, limit - current)
    return math.ceil(step.crafts * remaining / (step.to - step.from))
end

function M.PlanStep(step, skill, goal, options)
    options = options or {}
    local crafts, err = M.RemainingCrafts(step, skill, goal, options.manualBrowse)
    if not crafts then return nil, err end
    local direct = {}
    if step.crafts > 0 then
        for _, material in ipairs(step.materials or {}) do
            if type(material.item) ~= "string" or not integer(material.count, true) then
                return nil, "invalid legacy estimated material"
            end
            local required = math.ceil(material.count * crafts / step.crafts)
            if required > 0 then direct[#direct + 1] = {
                item = material.item, count = required
            } end
        end
    end
    local plan, computeErr = M.Compute(direct, options)
    if not plan then return nil, computeErr end
    plan.remainingCrafts = crafts
    plan.direct = direct
    plan.estimated = step.crafts > 0
    plan.estimateReason = "Full-range .33 totals; yellow/green skill-ups are not guaranteed"
    plan.step = {from = step.from, to = step.to, goal = goal}
    plan.gatheringOnly = step.crafts == 0
    -- Exact recipe expansion of an estimated craft count is still an estimate.
    plan.confirmedRawNeed = plan.complete and not plan.estimated
    return plan
end

-- UI RefreshUI is already invoked by existing profession skill events.
-- Explicitly respect manual browsing and existing character selection.
function M.Recalculate(code, member, step, objective, manualIndex)
    if not step then
        M.current = {profession = code, status = "no-step"}
        return M.current
    end
    local skill = member and member.skill and member.skill.skill
    local goal = objective and objective.goal or step.to
    local plan, err = M.PlanStep(step, skill, goal, {
        manualBrowse = manualIndex ~= nil
    })
    if not plan then
        M.current = {profession = code, status = "error", error = err}
        return M.current
    end
    plan.profession = code
    plan.characterGUID = member and member.guid or nil
    plan.manualBrowse = manualIndex ~= nil
    plan.status = plan.gatheringOnly and "gather" or "estimated"
    M.current = plan
    return plan
end
