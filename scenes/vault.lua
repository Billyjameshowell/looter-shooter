-- Gun Vault Scene - Browse and equip collected guns
local Save = require("utils.save")
local Fonts = require("utils.fonts")
local Sprites = require("utils.sprites")
local Visuals = require("utils.visuals")

VaultScene = {
    player = nil,
    guns = {},
    selectedIndex = 1,
    sortBy = "rarity",  -- "rarity" or "acquisition"
    gridCols = 5,
    gridRows = 3,
    gridSpacing = 10,
    startX = 24,
    startY = 78,
    cellWidth = 144,
    cellHeight = 86,
    title = "Gun Vault Collection",
    message = "",
    messageTimer = 0
}

function VaultScene:load()
    -- Copy collected guns to display
    self.guns = {}
    for i, gun in ipairs(Game.collectedGuns) do
        table.insert(self.guns, gun)
    end
    
    -- Sort guns by rarity (descending)
    self:sortGuns()
    
    self.selectedIndex = 1
    self.sortBy = "rarity"
    self.message = ""
    self.messageTimer = 0
    love.mouse.setVisible(true)
end

function VaultScene:sortGuns()
    local rarityOrder = {grail = 5, legendary = 4, epic = 3, rare = 2, common = 1}
    
    if self.sortBy == "rarity" then
        table.sort(self.guns, function(a, b)
            local aRarity = rarityOrder[a.rarity] or 0
            local bRarity = rarityOrder[b.rarity] or 0
            return aRarity > bRarity
        end)
    -- acquisition order (already in order from collection)
    end
end

function VaultScene:update(dt)
    -- Update message timer
    if self.messageTimer > 0 then
        self.messageTimer = self.messageTimer - dt
    end
end

function VaultScene:draw()
    Visuals.drawBackdrop(Visuals.armoryCanvas())
    Visuals.glow(400, 40, 180, {1, 0.7, 0.35}, 0.18)
    love.graphics.setFont(Fonts.get(16))
    Visuals.text("GUN VAULT", 0, 16, {0.98, 0.9, 0.68}, 800, "center")
    love.graphics.setFont(Fonts.get(8))
    Visuals.text(#self.guns .. " PIECES     SORT " .. string.upper(self.sortBy), 0, 40, {0.75, 0.68, 0.55}, 800, "center")

    if #self.guns == 0 then
        Visuals.panel(160, 220, 480, 120)
        love.graphics.setFont(Fonts.get(8))
        Visuals.text("THE RACKS ARE EMPTY", 160, 252, {0.95, 0.88, 0.7}, 480, "center")
        Visuals.text("Bring guns back from a deployment.", 160, 274, {0.7, 0.64, 0.55}, 480, "center")
    else
        self:drawGunGrid()
        self:drawGunDetails()
    end

    love.graphics.setFont(Fonts.get(8))
    if self.messageTimer > 0 then
        Visuals.text(self.message, 0, 548, {0.55, 0.9, 0.5}, 800, "center")
    end
    Visuals.text("ARROWS NAVIGATE     E EQUIP     S SORT     ESC LEAVE", 0, 568, {0.72, 0.66, 0.54}, 800, "center")
    Visuals.vignette(0, 0)
end

function VaultScene:drawGunGrid()
    local cellW = self.cellWidth
    local cellH = self.cellHeight
    local cols = self.gridCols
    local spacing = self.gridSpacing

    for i, gun in ipairs(self.guns) do
        local col = (i - 1) % cols
        local row = math.floor((i - 1) / cols)
        local x = self.startX + col * (cellW + spacing)
        local y = self.startY + row * (cellH + spacing)
        if y + cellH > 360 then
            break
        end

        local rarity = Visuals.rarity(gun.rarity)
        local selected = i == self.selectedIndex
        local equipped = Game.equippedWeapon and Game.equippedWeapon.name == gun.name and Game.equippedWeapon.damage == gun.damage
        if selected then
            love.graphics.setColor(0.2, 0.16, 0.12, 0.96)
        else
            love.graphics.setColor(0.1, 0.1, 0.12, 0.92)
        end
        love.graphics.rectangle("fill", x, y, cellW, cellH, 3, 3)
        Visuals.color(rarity)
        love.graphics.rectangle("fill", x, y, cellW, 3)
        if selected then
            love.graphics.setColor(1, 0.82, 0.38, 1)
            love.graphics.setLineWidth(2)
        else
            love.graphics.setColor(0.35, 0.32, 0.28, 0.8)
            love.graphics.setLineWidth(1)
        end
        love.graphics.rectangle("line", x + 0.5, y + 0.5, cellW - 1, cellH - 1, 3, 3)
        love.graphics.setLineWidth(1)

        Sprites.drawLootChest(x + 24, y + 40, gun.rarity, y + 40)
        love.graphics.setFont(Fonts.get(8))
        Visuals.text(string.upper(gun.rarity), x + 44, y + 12, rarity, cellW - 50, "left")
        Visuals.text(gun.name, x + 44, y + 28, {0.96, 0.93, 0.86}, cellW - 50, "left")
        Visuals.text("DMG " .. math.floor(gun.damage), x + 44, y + 52, {0.9, 0.55, 0.4}, cellW - 50, "left")
        Visuals.text(string.format("%.2fs", gun.fireRate), x + 44, y + 66, {0.55, 0.8, 0.5}, cellW - 50, "left")
        if equipped then
            Visuals.text("EQUIPPED", x + 4, y + cellH - 14, {1, 0.84, 0.4}, cellW - 8, "right")
        end
    end
end

function VaultScene:drawGunDetails()
    local gun = self.guns[self.selectedIndex]
    if not gun then
        return
    end

    local x, y, w, h = 24, 372, 752, 160
    Visuals.panel(x, y, w, h, Visuals.rarity(gun.rarity))
    Sprites.drawLootChest(x + 48, y + 78, gun.rarity, y + 74)
    love.graphics.setFont(Fonts.get(16))
    Visuals.text(gun.name, x + 90, y + 20, {0.98, 0.94, 0.86}, 400, "left")
    love.graphics.setFont(Fonts.get(8))
    Visuals.text(string.upper(gun.rarity) .. "   LV " .. (gun.level or 1), x + 90, y + 46, Visuals.rarity(gun.rarity), 400, "left")

    local stats = {
        {"DAMAGE", math.floor(gun.damage), {0.95, 0.5, 0.38}},
        {"FIRE", string.format("%.2fs", gun.fireRate), {1, 0.78, 0.35}},
        {"MAG", gun.magSize, {0.5, 0.82, 0.45}},
        {"SPREAD", string.format("%.3f", gun.spread), {0.55, 0.7, 1}}
    }
    for i, stat in ipairs(stats) do
        local sx = x + 90 + ((i - 1) % 4) * 150
        local sy = y + 78
        Visuals.text(stat[1], sx, sy, {0.65, 0.6, 0.5})
        love.graphics.setFont(Fonts.get(16))
        Visuals.text(tostring(stat[2]), sx, sy + 14, stat[3])
        love.graphics.setFont(Fonts.get(8))
    end

    local equipped = Game.equippedWeapon and Game.equippedWeapon.name == gun.name
    Visuals.text(equipped and "ON YOUR HIP" or "E TO EQUIP", x + 90, y + 128, equipped and {1, 0.84, 0.4} or {0.85, 0.8, 0.68})
end

function VaultScene:keypressed(key)
    if key == "escape" or key == "l" then
        -- Return to HQ
        SceneManager.switch(HQScene)
    
    elseif key == "right" then
        -- Navigate right
        local maxPerRow = self.gridCols
        local newIndex = self.selectedIndex + 1
        if newIndex <= #self.guns then
            self.selectedIndex = newIndex
        end
    
    elseif key == "left" then
        -- Navigate left
        local newIndex = self.selectedIndex - 1
        if newIndex >= 1 then
            self.selectedIndex = newIndex
        end
    
    elseif key == "down" then
        -- Navigate down
        local newIndex = self.selectedIndex + self.gridCols
        if newIndex <= #self.guns then
            self.selectedIndex = newIndex
        end
    
    elseif key == "up" then
        -- Navigate up
        local newIndex = self.selectedIndex - self.gridCols
        if newIndex >= 1 then
            self.selectedIndex = newIndex
        end
    
    elseif key == "e" or key == "return" then
        -- Equip selected gun
        if #self.guns > 0 then
            self:equipGun(self.selectedIndex)
        end
    
    elseif key == "s" then
        -- Toggle sort
        self.sortBy = self.sortBy == "rarity" and "acquisition" or "rarity"
        self:sortGuns()
        self.selectedIndex = 1
        self.message = "Sorted by: " .. self.sortBy
        self.messageTimer = 2
    end
end

function VaultScene:equipGun(index)
    if index < 1 or index > #self.guns then
        self.message = "Invalid gun selection"
        self.messageTimer = 1
        return
    end

    local gun = self.guns[index]
    local equipped = table.copy(gun)

    Game.equippedWeapon = equipped
    Game.player = Game.player or {}
    Game.player.weapon = equipped

    self.message = "Equipped: " .. gun.name
    self.messageTimer = 2
    Save.save()
end

function VaultScene:mousepressed(x, y, button)
    -- Handle clicking on guns
    local cellW = self.cellWidth
    local cellH = self.cellHeight
    local cols = self.gridCols
    local startX = self.startX
    local startY = self.startY
    local spacing = self.gridSpacing
    
    for i, gun in ipairs(self.guns) do
        local col = (i - 1) % cols
        local row = math.floor((i - 1) / cols)
        local gunX = startX + col * (cellW + spacing)
        local gunY = startY + row * (cellH + spacing)
        
        if x >= gunX and x <= gunX + cellW and
           y >= gunY and y <= gunY + cellH then
            self.selectedIndex = i
            if button == 1 then
                self:equipGun(i)
            end
            return
        end
    end
end

-- Register scene
SceneManager.add("vault", VaultScene)
