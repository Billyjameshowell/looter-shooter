-- HQ Scene - The player's home base
local Shop = require("utils.shop")
local Dialogue = require("utils.dialogue")
local PlayerStats = require("utils.player_stats")
local Save = require("utils.save")
local Fonts = require("utils.fonts")
local Sprites = require("utils.sprites")
local Visuals = require("utils.visuals")
local Screen = require("utils.screen")
local Motion = require("utils.motion")

HQScene = {
    player = nil,
    zones = {},
    npcs = {},
    shopOpen = false,
    shopMode = nil,
    shopItems = {},
    shopSelection = 1,
    shopMessage = "",
    shopMessageTimer = 0,
    barOpen = false,
    barSelection = 1,
    barQuote = "",
    barMessage = "",
    barMessageTimer = 0
}

function HQScene:load()
    Game.world = bump.newWorld(64)

    local bonusHealth = Game.player and Game.player.bonusHealth or 0
    local maxHealth = PlayerStats.getMaxHealth(100) + bonusHealth
    local currentHealth = Game.player and Game.player.health or maxHealth

    self.player = {
        x = 382,
        y = 290,
        w = 36,
        h = 52,
        speed = 230,
        vx = 0,
        vy = 0,
        health = math.min(currentHealth, maxHealth),
        maxHealth = maxHealth,
        angle = 0,
        weapon = Game.equippedWeapon,
        grenades = 3,
        xp = 0,
        level = 1
    }
    Game.world:add(self.player, self.player.x, self.player.y, self.player.w, self.player.h)

    Game.currency = Game.currency or 0
    Game.collectedGuns = Game.collectedGuns or {}
    Game.playerUpgrades = Game.playerUpgrades or {}

    -- Define interactive zones
    self.zones = {
        store = {x = 100, y = 150, w = 100, h = 80, label = "STORE", color = {100, 200, 100}},
        bar = {x = 600, y = 150, w = 120, h = 80, label = "BAR (Joe)", color = {200, 150, 100}},
        vault = {x = 350, y = 80, w = 140, h = 60, label = "GUN VAULT", color = {150, 100, 200}},
        mission = {x = 318, y = 430, w = 164, h = 72, label = "START MISSION", color = {200, 80, 80}}
    }

    -- NPCs
    self.npcs = {
        joe = {x = 660, y = 180, w = 30, h = 40, name = "Joe the Bartender", dialog = "Welcome back! The bar's always open. Need something to drink?"},
        shopkeeper = {x = 150, y = 170, w = 25, h = 35, name = "Shopkeeper", dialog = "Welcome to my store! Looking for some gear?"}
    }

    self.shopOpen = false
    self.shopMode = nil
    self.shopItems = {}
    self.shopSelection = 1
    self.shopMessage = ""
    self.shopMessageTimer = 0
    self.barOpen = false
    self.barSelection = 1
    self.barQuote = ""
    self.barMessage = ""
    self.barMessageTimer = 0
    self.time = 0
    love.mouse.setVisible(true)
end

function HQScene:getShopMenuItems()
    if self.shopMode == "main" then
        return {
            {name = "Buy Gun", type = "action", action = "guns"},
            {name = "Buy Upgrade", type = "action", action = "upgrades"},
            {name = "Leave Store", type = "action", action = "leave"}
        }
    end

    return self.shopItems
end

function HQScene:getShopItemCount()
    return #self:getShopMenuItems()
end

function HQScene:hasUpgrade(upgradeType)
    for _, upgrade in ipairs(Game.playerUpgrades or {}) do
        if upgrade.type == upgradeType then
            return true
        end
    end

    return false
end

function HQScene:update(dt)
    self.time = (self.time or 0) + dt
    if self.shopMessageTimer > 0 then
        self.shopMessageTimer = self.shopMessageTimer - dt
    end

    if self.barMessageTimer > 0 then
        self.barMessageTimer = self.barMessageTimer - dt
    end

    local wishX, wishY = Motion.wishFromKeys()
    local newX, newY = Motion.step(self.player, wishX, wishY, dt, self.player.speed)
    Game.world:update(self.player, newX, newY, self.player.w, self.player.h)
    self.player.x, self.player.y = newX, newY

    -- Player rotation toward mouse
    self.player.angle = math.angle(
        self.player.x + self.player.w/2,
        self.player.y + self.player.h/2,
        Screen.mouse()
    )
end

function HQScene:nearestZone()
    local px = self.player.x + self.player.w / 2
    local py = self.player.y + self.player.h / 2
    local bestName, bestDist
    for name, zone in pairs(self.zones) do
        local dist = math.sqrt((px - (zone.x + zone.w / 2)) ^ 2 + (py - (zone.y + zone.h / 2)) ^ 2)
        if dist < 90 and (not bestDist or dist < bestDist) then
            bestName = name
            bestDist = dist
        end
    end
    return bestName
end

function HQScene:drawVaultDoor(hot)
    local x, y, w, h = 352, 64, 148, 108
    love.graphics.setColor(0, 0, 0, 0.35)
    love.graphics.rectangle("fill", x + 5, y + 6, w, h, 8, 8)
    love.graphics.setColor(0.24, 0.2, 0.18, 1)
    love.graphics.rectangle("fill", x, y, w, h, 8, 8)
    love.graphics.setColor(0.12, 0.11, 0.14, 1)
    love.graphics.rectangle("fill", x + 12, y + 12, w - 24, h - 20, 4, 4)
    love.graphics.setColor(0.4, 0.34, 0.28, 0.9)
    love.graphics.rectangle("fill", x + 12, y + 12, w - 24, 3)
    love.graphics.setColor(0.62, 0.5, 0.28, 1)
    for _, rivetX in ipairs({22, w - 22}) do
        for _, rivetY in ipairs({24, 54, 84}) do
            love.graphics.circle("fill", x + rivetX, y + rivetY, 2.4)
            love.graphics.setColor(1, 0.9, 0.6, 0.7)
            love.graphics.circle("fill", x + rivetX - 0.6, y + rivetY - 0.6, 0.8)
            love.graphics.setColor(0.62, 0.5, 0.28, 1)
        end
    end
    local cx, cy = x + w / 2, y + 68
    love.graphics.setLineWidth(2)
    love.graphics.circle("line", cx, cy, 16)
    love.graphics.circle("fill", cx, cy, 3)
    love.graphics.line(cx - 14, cy, cx + 14, cy)
    love.graphics.line(cx, cy - 14, cx, cy + 14)
    love.graphics.setLineWidth(1)
    local pulse = Visuals.flicker(self.time or 0, 2.4, 0.4)
    love.graphics.setColor(0.62, 0.28, 1, 0.4 + pulse * 0.45)
    love.graphics.rectangle("fill", cx - 10, y + 22, 20, 8, 1, 1)
    if hot then
        love.graphics.setColor(1, 0.86, 0.45, 1)
    else
        love.graphics.setColor(0.55, 0.42, 0.22, 0.95)
    end
    love.graphics.rectangle("line", x + 0.5, y + 0.5, w - 1, h - 1, 8, 8)
    Visuals.sign(x + w / 2, y - 18, "VAULT", hot)
end

function HQScene:drawMissionGate(hot)
    local zone = self.zones.mission
    local x, y, w, h = zone.x, zone.y, zone.w, zone.h
    love.graphics.setColor(0.08, 0.05, 0.05, 1)
    love.graphics.rectangle("fill", x, y, w, h, 3, 3)
    for i = 0, 6 do
        if i % 2 == 0 then
            love.graphics.setColor(0.75, 0.18, 0.12, 0.85)
        else
            love.graphics.setColor(0.18, 0.08, 0.06, 0.9)
        end
        love.graphics.rectangle("fill", x + 8 + i * 22, y + h - 16, 18, 8)
    end
    local pulse = Visuals.flicker(self.time or 0, 7, 0.5)
    love.graphics.setColor(1, 0.25, 0.15, 0.4 + pulse * 0.5)
    love.graphics.circle("fill", x + 16, y + 16, 5)
    love.graphics.circle("fill", x + w - 16, y + 16, 5)
    love.graphics.setColor(hot and 1 or 0.7, hot and 0.45 or 0.22, 0.16, 1)
    love.graphics.setLineWidth(2)
    love.graphics.rectangle("line", x + 1, y + 1, w - 2, h - 2, 3, 3)
    love.graphics.setLineWidth(1)
    Visuals.sign(x + w / 2, y - 18, "DEPLOY", hot)
end

function HQScene:draw()
    Visuals.drawBackdrop(Visuals.hideoutCanvas())
    local time = self.time or 0
    local near = self:nearestZone()
    Visuals.glow(170, 160, 100, {1, 0.62, 0.28}, 0.42 * Visuals.flicker(time, 3.2, 0.22))
    Visuals.glow(680, 160, 110, {1, 0.5, 0.18}, 0.48 * Visuals.flicker(time, 2.6, 0.2))
    Visuals.glow(430, 90, 46, {0.65, 0.35, 1}, 0.28 * Visuals.flicker(time, 2, 0.35))

    self:drawVaultDoor(near == "vault")
    self:drawMissionGate(near == "mission")

    local actors = {
        {kind = "npc", id = "dealer", npc = self.npcs.shopkeeper, label = "ARMS", hot = near == "store"},
        {kind = "npc", id = "joe", npc = self.npcs.joe, label = "JOE'S", hot = near == "bar"},
        {kind = "hero"}
    }
    table.sort(actors, function(a, b)
        local ay = a.kind == "hero" and (self.player.y + self.player.h) or (a.npc.y + a.npc.h)
        local by = b.kind == "hero" and (self.player.y + self.player.h) or (b.npc.y + b.npc.h)
        return ay < by
    end)

    for _, actor in ipairs(actors) do
        if actor.kind == "hero" then
            local speed = math.sqrt((self.player.vx or 0) ^ 2 + (self.player.vy or 0) ^ 2)
            local stretch = math.min(1, speed / math.max(1, self.player.speed))
            Sprites.drawHero(
                self.player.x,
                self.player.y,
                self.player.w,
                self.player.h,
                self.player.angle,
                1 - stretch * 0.06,
                1 + stretch * 0.08
            )
        else
            local npc = actor.npc
            Sprites.drawNpc(actor.id, npc.x, npc.y, npc.w, npc.h)
            local image = Sprites.images.npcs[actor.id]
            local top = npc.y + npc.h / 2
            if image then
                top = top - image:getHeight() / 2
            end
            Visuals.sign(npc.x + npc.w / 2, top - 18, actor.label, actor.hot)
        end
    end

    Visuals.grade()
    Visuals.vignette(0, time)

    Visuals.panel(12, 12, 210, 28)
    love.graphics.setFont(Fonts.get(16))
    Visuals.text("HIDEOUT", 20, 16, {0.98, 0.9, 0.7}, 190, "center")

    Visuals.panel(12, 548, 776, 40)
    love.graphics.setFont(Fonts.get(8))
    Visuals.text("GOLD  " .. Visuals.comma(Game.currency or 0), 24, 556, {1, 0.84, 0.38})
    Visuals.text("LOOT  " .. #Game.collectedGuns, 24, 570, {0.9, 0.86, 0.75})
    Visuals.text("BEST  " .. (Game.bestWave or 1), 180, 556, {0.9, 0.86, 0.75})
    local equipped = Game.equippedWeapon and Game.equippedWeapon.name or "STARTER PISTOL"
    Visuals.text(equipped, 180, 570, Game.equippedWeapon and Visuals.rarity(Game.equippedWeapon.rarity) or {0.8, 0.8, 0.8}, 250, "left")

    if self.shopOpen then
        self:drawShop()
    elseif self.barOpen then
        self:drawBar()
    else
        local prompts = {
            store = "E    BROWSE THE ARMORY",
            bar = "E    TALK TO JOE",
            vault = "E    OPEN THE VAULT",
            mission = "E    DEPLOY"
        }
        love.graphics.setFont(Fonts.get(8))
        local hint = (near and prompts[near]) or "WASD MOVE     E INTERACT"
        local hintColor = near and {1, 0.92, 0.7} or {0.75, 0.68, 0.55}
        Visuals.text(hint, 430, 562, hintColor, 340, "right")
    end
end

function HQScene:drawMenuRows(items, selection, x, y, width, rowH, mode)
    for i, item in ipairs(items) do
        local rowY = y + (i - 1) * (rowH + 6)
        local selected = i == selection
        if selected then
            love.graphics.setColor(0.32, 0.22, 0.1, 1)
        else
            love.graphics.setColor(0.15, 0.12, 0.09, 1)
        end
        love.graphics.rectangle("fill", x, rowY, width, rowH, 2, 2)
        local accent = item.rarity and Visuals.rarity(item.rarity) or {0.78, 0.56, 0.24}
        Visuals.color(accent)
        love.graphics.rectangle("fill", x + 1, rowY + 5, 3, rowH - 10)
        love.graphics.setColor(selected and 0.95 or 0.42, selected and 0.74 or 0.32, 0.2, 1)
        love.graphics.rectangle("line", x + 0.5, rowY + 0.5, width - 1, rowH - 1, 2, 2)

        love.graphics.setFont(Fonts.get(8))
        Visuals.text(item.name, x + 14, rowY + 6, {1, 0.96, 0.9}, width - 130, "left")

        local detail = item.description
        if not detail and item.damage then
            detail = "DMG " .. item.damage .. "    MAG " .. item.magSize
        end
        if detail then
            Visuals.text(detail, x + 14, rowY + 20, {0.68, 0.62, 0.52}, width - 140, "left")
        end

        if item.price then
            local price = tostring(item.price) .. " G"
            local priceColor = {1, 0.84, 0.38}
            if mode == "upgrades" and item.type and self:hasUpgrade(item.type) then
                price = "OWNED"
                priceColor = {0.5, 0.85, 0.45}
            elseif Game.currency < item.price then
                priceColor = {0.85, 0.4, 0.32}
            end
            Visuals.text(price, x + width - 110, rowY + 12, priceColor, 96, "right")
        end
    end
end

function HQScene:drawShop()
    Visuals.dim()
    local items = self:getShopMenuItems()
    local x, w = 100, 600
    local h = 108 + #items * 48
    local y = math.floor((600 - h) / 2)
    Visuals.panel(x, y, w, h)
    local titles = {main = "THE ARMORY", guns = "GUNS FOR SALE", upgrades = "FIELD UPGRADES"}
    love.graphics.setFont(Fonts.get(16))
    Visuals.text(titles[self.shopMode] or "STORE", x, y + 16, {1, 0.86, 0.48}, w, "center")
    love.graphics.setFont(Fonts.get(8))
    Visuals.text("GOLD  " .. Visuals.comma(Game.currency or 0), x + 20, y + 42, {1, 0.84, 0.38}, w - 40, "center")

    self:drawMenuRows(items, self.shopSelection, x + 24, y + 64, w - 48, 42, self.shopMode)

    if self.shopMessageTimer > 0 then
        love.graphics.setFont(Fonts.get(8))
        Visuals.text(self.shopMessage, x, y + h - 36, {0.55, 0.9, 0.5}, w, "center")
    end
    love.graphics.setFont(Fonts.get(8))
    Visuals.text("UP DOWN NAVIGATE     ENTER BUY     ESC BACK", x, y + h - 18, {0.7, 0.64, 0.52}, w, "center")
end

function HQScene:drawBar()
    Visuals.dim()
    local x, y, w, h = 120, 90, 560, 400
    Visuals.panel(x, y, w, h, {0.85, 0.5, 0.22})
    love.graphics.setFont(Fonts.get(16))
    Visuals.text("JOE'S BAR", x, y + 16, {1, 0.86, 0.62}, w, "center")
    love.graphics.setFont(Fonts.get(8))
    Visuals.text(self.barQuote or "", x + 24, y + 46, {0.9, 0.84, 0.74}, w - 48, "left")

    local items = Dialogue.getDrinkMenu()
    self:drawMenuRows(items, self.barSelection, x + 24, y + 110, w - 48, 40, "bar")

    love.graphics.setFont(Fonts.get(8))
    Visuals.text("HP  " .. math.floor(self.player.health) .. " / " .. self.player.maxHealth, x, y + h - 36, {0.85, 0.9, 0.75}, w, "center")
    if self.barMessageTimer > 0 then
        Visuals.text(self.barMessage, x, y + h - 50, {0.55, 0.95, 0.55}, w, "center")
    end
    Visuals.text("UP DOWN NAVIGATE     ENTER SELECT     ESC CLOSE", x, y + h - 18, {0.7, 0.64, 0.52}, w, "center")
end

function HQScene:openBar()
    self.barOpen = true
    self.barSelection = 1
    self.barQuote = Dialogue.getRandomQuote()
    self.barMessage = ""
end

function HQScene:closeBar()
    self.barOpen = false
    self.barSelection = 1
    self.barMessage = ""
end

function HQScene:selectBarItem()
    local item = Dialogue.getDrinkMenu()[self.barSelection]
    if not item then
        return
    end

    if item.name == "Leave" then
        self:closeBar()
    elseif item.name == "Just Chatting" then
        self.barQuote = Dialogue.getRandomQuote()
        self.barMessage = "Joe shares a story."
        self.barMessageTimer = 2
    else
        local restored = item.hpRestore or 0
        self.player.health = math.min(self.player.maxHealth, self.player.health + restored)
        Game.player = Game.player or {}
        Game.player.health = self.player.health
        Game.player.maxHealth = self.player.maxHealth
        self.barMessage = item.name .. " restored " .. restored .. " HP!"
        self.barMessageTimer = 2
        Save.save()
    end
end

function HQScene:openStore()
    self.shopOpen = true
    self.shopMode = "main"
    self.shopItems = {}
    self.shopSelection = 1
    self.shopMessage = ""
end

function HQScene:closeStore()
    self.shopOpen = false
    self.shopMode = nil
    self.shopItems = {}
    self.shopSelection = 1
end

function HQScene:showGuns()
    self.shopMode = "guns"
    self.shopItems = Shop.guns
    self.shopSelection = 1
end

function HQScene:showUpgrades()
    self.shopMode = "upgrades"
    self.shopItems = Shop.upgrades
    self.shopSelection = 1
end

function HQScene:buySelectedItem()
    if self.shopMode == "guns" then
        local gun = self.shopItems[self.shopSelection]
        if Game.currency >= gun.price then
            Game.currency = Game.currency - gun.price
            local purchasedGun = PlayerStats.normalizeWeapon(table.copy(gun))
            table.insert(Game.collectedGuns, purchasedGun)
            self.shopMessage = "Bought " .. gun.name .. "!"
            self.shopMessageTimer = 2
            Save.save()
        else
            self.shopMessage = "Not enough currency!"
            self.shopMessageTimer = 2
        end
    elseif self.shopMode == "upgrades" then
        local upgrade = self.shopItems[self.shopSelection]
        if self:hasUpgrade(upgrade.type) then
            self.shopMessage = "Upgrade already owned!"
            self.shopMessageTimer = 2
        elseif Game.currency >= upgrade.price then
            Game.currency = Game.currency - upgrade.price
            self:applyUpgrade(upgrade)
            self.shopMessage = "Bought " .. upgrade.name .. "!"
            self.shopMessageTimer = 2
            Save.save()
        else
            self.shopMessage = "Not enough currency!"
            self.shopMessageTimer = 2
        end
    elseif self.shopMode == "main" then
        local selection = self.shopSelection
        if selection == 1 then
            self:showGuns()
        elseif selection == 2 then
            self:showUpgrades()
        elseif selection == 3 then
            self:closeStore()
        end
    end
end

function HQScene:applyUpgrade(upgrade)
    -- Store upgrade in player data for use in missions
    if not Game.playerUpgrades then
        Game.playerUpgrades = {}
    end
    table.insert(Game.playerUpgrades, upgrade)
end

function HQScene:applyUpgrade(upgrade)
    Game.playerUpgrades = Game.playerUpgrades or {}
    table.insert(Game.playerUpgrades, upgrade)

    if upgrade.type == "health" then
        local bonusHealth = Game.player and Game.player.bonusHealth or 0
        self.player.maxHealth = PlayerStats.getMaxHealth(100) + bonusHealth
        self.player.health = math.min(self.player.health + upgrade.value, self.player.maxHealth)
        Game.player = Game.player or {}
        Game.player.maxHealth = self.player.maxHealth
        Game.player.health = self.player.health
    end
end

function HQScene:keypressed(key)
    if self.barOpen then
        local menuCount = #Dialogue.getDrinkMenu()

        if key == "down" or key == "j" then
            if self.barSelection < menuCount then
                self.barSelection = self.barSelection + 1
            end
        elseif key == "up" or key == "k" then
            if self.barSelection > 1 then
                self.barSelection = self.barSelection - 1
            end
        elseif key == "return" or key == "space" then
            self:selectBarItem()
        elseif key == "escape" or key == "q" then
            self:closeBar()
        end
        return
    end

    if self.shopOpen then
        if key == "down" or key == "j" then
            if self.shopSelection < self:getShopItemCount() then
                self.shopSelection = self.shopSelection + 1
            end
        elseif key == "up" or key == "k" then
            if self.shopSelection > 1 then
                self.shopSelection = self.shopSelection - 1
            end
        elseif key == "return" or key == "space" then
            self:buySelectedItem()
        elseif key == "escape" or key == "q" then
            if self.shopMode == "main" then
                self:closeStore()
            else
                self.shopMode = "main"
                self.shopSelection = 1
            end
        end
        return
    end

    if key == "escape" then
        love.event.quit()
        return
    end

    if key == "e" then
        local px, py = self.player.x + self.player.w/2, self.player.y + self.player.h/2

        for name, zone in pairs(self.zones) do
            local cz, ct = zone.x + zone.w/2, zone.y + zone.h/2
            local dist = math.sqrt((px - cz)^2 + (py - ct)^2)
            if dist < 80 then
                if name == "mission" then
                    SceneManager.switch(GameScene)
                elseif name == "store" then
                    self:openStore()
                elseif name == "bar" then
                    self:openBar()
                elseif name == "vault" then
                    SceneManager.switch(VaultScene)
                end
            end
        end
    end
end

function HQScene:mousepressed(x, y, button)
    if self.shopOpen or self.barOpen then
        return
    end

    -- Check if clicking zones
    for name, zone in pairs(self.zones) do
        if x >= zone.x and x <= zone.x + zone.w and
           y >= zone.y and y <= zone.y + zone.h then
            if name == "mission" and button == 1 then
                SceneManager.switch(GameScene)
            elseif name == "store" and button == 1 then
                self:openStore()
            end
        end
    end
end

-- Register scene
SceneManager.add("hq", HQScene)
