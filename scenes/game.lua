-- Game Scene - The main gameplay loop (waves, combat, loot)
local PlayerStats = require("utils.player_stats")
local Save = require("utils.save")
local Fonts = require("utils.fonts")
local Particles = require("utils.particles")
local Sprites = require("utils.sprites")
local Visuals = require("utils.visuals")
local Screen = require("utils.screen")

GameScene = {
    player = nil,
    enemies = {},
    projectiles = {},
    lootDrops = {},
    wave = 1,
    enemiesRemaining = 0,
    waveTimer = 0,
    bossSpawned = false,
    grenades = {},
    explosions = {},
    dead = false,
    waveClearTimer = 0,
    waveAnnouncement = "",
    floatingTexts = {},
    particles = {},
    time = 0,
    shake = 0,
    hurtFlash = 0,
    muzzles = {},
    decals = {},
    waveBanner = 0,
    bannerText = "",
    healthShown = nil
}

-- Gun generator
local gunNames = {
    common = {"Pistol", "Revolver", "Machine Pistol", "Shotgun"},
    rare = {"SMG", "Assault Rifle", "Combat Shotgun", "Sniper Rifle"},
    epic = {"Plasma Pistol", "Railgun", "Burst Rifle", "Flame Thrower"},
    legendary = {"Doomsday Device", "Vortex Cannon", "Quantum Rifle", "Nova Blaster"},
    grail = {"Grail Cannon", "Reality Breaker", "Infinity Gun", "Omega Destroyer"}
}

local elementNames = {"", "Frost", "Shock", "Corrosive", "Incendiary", "Explosive"}

function GameScene:load()
    Game.world = bump.newWorld(64)

    self.wave = Game.wave
    self.enemies = {}
    self.projectiles = {}
    self.lootDrops = {}
    self.grenades = {}
    self.explosions = {}
    self.bossSpawned = false
    self.dead = false
    self.waveClearTimer = 0
    self.waveAnnouncement = ""
    self.floatingTexts = {}
    self.particles = {}
    self.time = 0
    self.shake = 0
    self.hurtFlash = 0
    self.muzzles = {}
    self.decals = {}
    self.waveBanner = 1.8
    self.bannerText = ""
    self.healthShown = nil

    local maxHealth = PlayerStats.getMaxHealth(100)
    local startingHealth = Game.player and Game.player.health or maxHealth

    self.player = {
        x = 382,
        y = 268,
        w = 36,
        h = 52,
        speed = 245,
        health = math.min(startingHealth, maxHealth),
        maxHealth = maxHealth,
        angle = 0,
        weapon = nil,
        grenades = 3,
        xp = 0,
        level = 1,
        nextLevelXp = 100,
        shootCooldown = 0
    }

    if Game.equippedWeapon then
        self.player.weapon = PlayerStats.applyWeaponModifiers(Game.equippedWeapon)
    else
        self.player.weapon = PlayerStats.applyWeaponModifiers(self:generateStartingGun())
    end

    Game.world:add(self.player, self.player.x, self.player.y, self.player.w, self.player.h)
    self.healthShown = self.player.health
    love.mouse.setVisible(false)
    self:startWave()
end

function GameScene:generateStartingGun()
    return {
        name = "Starter Pistol",
        rarity = "common",
        damage = 10,
        fireRate = 0.4,
        magSize = 12,
        ammo = 12,
        spread = 0.1,
        color = Colors.common,
        level = 1
    }
end

function GameScene:generateRandomGun()
    -- Determine rarity based on weights
    local rand = math.random()
    local rarity
    if rand < 0.5 then rarity = "common"
    elseif rand < 0.75 then rarity = "rare"
    elseif rand < 0.9 then rarity = "epic"
    elseif rand < 0.97 then rarity = "legendary"
    else rarity = "grail"
    end

    -- Generate stats based on rarity
    local baseDamage = 10 + (rarity == "common" and 0 or rarity == "rare" and 15 or rarity == "epic" and 35 or rarity == "legendary" and 70 or 150)
    local damage = baseDamage + math.random(0, 15) + (self.wave * 2)
    local fireRate = ({common = 0.4, rare = 0.3, epic = 0.2, legendary = 0.15, grail = 0.1})[rarity]
    local magSize = ({common = 12, rare = 20, epic = 30, legendary = 50, grail = 100})[rarity] + math.random(0, 10)
    local spread = ({common = 0.15, rare = 0.1, epic = 0.08, legendary = 0.05, grail = 0.02})[rarity]

    -- Pick a name
    local gunType = table.random(gunNames[rarity] or gunNames.common)
    local element = math.random() < 0.3 and table.random(elementNames) or ""

    return {
        name = (element .. " " .. gunType):gsub("^ ", ""),
        rarity = rarity,
        damage = damage,
        fireRate = fireRate,
        magSize = magSize,
        ammo = magSize,
        spread = spread,
        color = Colors[rarity] or Colors.common,
        element = element,
        level = self.wave
    }
end

function GameScene:startWave()
    local enemyCount = 5 + (self.wave * 3)
    self.enemiesRemaining = enemyCount
    self.waveTimer = 0
    self.waveBanner = 1.8
    self.bannerText = "WAVE " .. self.wave

    print("=== WAVE " .. self.wave .. " ===")
    print("Enemies remaining: " .. enemyCount)

    -- Spawn enemies
    for i = 1, enemyCount do
        local isBoss = (i == enemyCount and self.wave % 5 == 0)
        self:spawnEnemy(isBoss)
    end
end

function GameScene:spawnEnemy(isBoss)
    local edge = math.random(4)
    local x, y
    if edge == 1 then x, y = math.random(800), -70
    elseif edge == 2 then x, y = 860, math.random(600)
    elseif edge == 3 then x, y = math.random(800), 660
    else x, y = -70, math.random(600)
    end

    local enemyType = isBoss and "boss" or (math.random() < 0.7 and "melee" or "ranged")
    local ew, eh = 42, 46
    if isBoss then
        ew, eh = 72, 64
    elseif enemyType == "melee" then
        ew, eh = 52, 36
    end

    local enemy = {
        x = x,
        y = y,
        w = ew,
        h = eh,
        type = enemyType,
        health = isBoss and 200 + (self.wave * 50) or 20 + (self.wave * 5),
        maxHealth = isBoss and 200 + (self.wave * 50) or 20 + (self.wave * 5),
        speed = isBoss and 92 or (enemyType == "melee" and 138 or 72),
        damage = isBoss and 30 or (enemyType == "melee" and 10 or 8),
        attackCooldown = 0,
        boss = isBoss,
        hitFlash = 0,
        name = isBoss and self:generateBossName() or nil,
        modifiers = isBoss and self:generateBossModifiers() or {}
    }

    table.insert(self.enemies, enemy)
    Game.world:add(enemy, x, y, enemy.w, enemy.h)
end

function GameScene:generateBossName()
    local prefixes = {"Alpha", "Omega", "Prime", "Ultimate", "Supreme", "Dark", "Void", "Cyber", "Toxic", "Nuclear"}
    local types = {"Beast", "Hunter", "Soldier", "Mech", "Demon", "Robot", "Behemoth", "Titan", "Warlord", "Overlord"}
    return table.random(prefixes) .. " " .. table.random(types)
end

function GameScene:generateBossModifiers()
    local mods = {}
    local numMods = math.random(0, 3)

    local possibleMods = {
        {name = "Flame Bullets", color = {255, 100, 50}},
        {name = "Knockback", color = {100, 200, 255}},
        {name = "Regeneration", color = {100, 255, 100}},
        {name = "Speed Boost", color = {255, 255, 100}},
        {name = "Armor", color = {150, 150, 150}}
    }

    for i = 1, numMods do
        local mod = table.random(possibleMods)
        if not table.contains(mods, mod.name) then
            table.insert(mods, mod)
        end
    end

    return mods
end

function GameScene:enemyHasModifier(enemy, modifierName)
    if not enemy.modifiers then
        return false
    end

    for _, mod in ipairs(enemy.modifiers) do
        if mod.name == modifierName then
            return true
        end
    end

    return false
end

function GameScene:getEnemySpeed(enemy)
    local speed = enemy.speed
    if self:enemyHasModifier(enemy, "Speed Boost") then
        speed = speed * 1.5
    end
    return speed
end

function GameScene:getEnemyDamageTaken(enemy, damage)
    if self:enemyHasModifier(enemy, "Armor") then
        return damage * 0.5
    end
    return damage
end

function GameScene:hurtPlayer(amount)
    if not amount or amount <= 0 then
        return
    end

    self.player.health = self.player.health - amount
    self.hurtFlash = 0.32
    self.shake = math.max(self.shake, math.min(9, 2.5 + amount * 0.12))
end

function GameScene:addShake(amount)
    self.shake = math.min(12, math.max(self.shake, amount))
end

function GameScene:spawnFloatingText(x, y, text, color)
    table.insert(self.floatingTexts, {
        x = x,
        y = y,
        text = text,
        life = 0.8,
        color = color or {255, 255, 120}
    })
end

function GameScene:updateFloatingTexts(dt)
    for index = #self.floatingTexts, 1, -1 do
        local floater = self.floatingTexts[index]
        floater.life = floater.life - dt
        floater.y = floater.y - 30 * dt

        if floater.life <= 0 then
            table.remove(self.floatingTexts, index)
        end
    end
end

function GameScene:beginWaveClear()
    Game.bestWave = math.max(Game.bestWave or 1, self.wave)
    self.waveClearTimer = 2.0
    self.waveAnnouncement = "WAVE " .. self.wave .. " CLEAR!"
    Particles.spawnBurst(self.particles, self.player.x + self.player.w/2, self.player.y + self.player.h/2, {
        count = 20,
        speed = 90,
        life = 0.6,
        radius = 3,
        color = {120, 220, 255}
    })
end

function GameScene:advanceWave()
    self.wave = self.wave + 1
    Game.wave = self.wave
    Game.bestWave = math.max(Game.bestWave or 1, self.wave)
    print("Wave complete! Starting wave " .. self.wave)
    self.waveAnnouncement = "WAVE " .. self.wave
    self:startWave()
end

function GameScene:update(dt)
    self.time = self.time + dt
    self.shake = math.max(0, self.shake - dt * 14)
    self.hurtFlash = math.max(0, self.hurtFlash - dt)
    self.waveBanner = math.max(0, self.waveBanner - dt)
    if self.healthShown == nil then
        self.healthShown = self.player.health
    end
    self.healthShown = self.healthShown + (self.player.health - self.healthShown) * math.min(1, dt * 5)

    for index = #self.muzzles, 1, -1 do
        self.muzzles[index].life = self.muzzles[index].life - dt
        if self.muzzles[index].life <= 0 then
            table.remove(self.muzzles, index)
        end
    end

    for index = #self.decals, 1, -1 do
        self.decals[index].life = self.decals[index].life - dt
        if self.decals[index].life <= 0 then
            table.remove(self.decals, index)
        end
    end

    for _, enemy in ipairs(self.enemies) do
        if enemy.hitFlash and enemy.hitFlash > 0 then
            enemy.hitFlash = enemy.hitFlash - dt
        end
    end

    if self.dead then
        Particles.update(self.particles, dt)
        return
    end

    if self.waveClearTimer > 0 then
        self.waveClearTimer = self.waveClearTimer - dt
        self:updateFloatingTexts(dt)
        Particles.update(self.particles, dt)

        if self.waveClearTimer <= 0 then
            self:advanceWave()
        end
        return
    end

    self:updatePlayer(dt)
    self:updateEnemies(dt)
    self:updateProjectiles(dt)
    self:updateLootDrops(dt)
    self:updateGrenades(dt)
    self:updateExplosions(dt)
    self:updateFloatingTexts(dt)
    Particles.update(self.particles, dt)

    if #self.enemies == 0 and self.waveClearTimer <= 0 then
        self:beginWaveClear()
    end

    if self.player.health <= 0 then
        self.dead = true
        print("You died! Press R to return to HQ.")
    end
end

function GameScene:updatePlayer(dt)
    local dx, dy = 0, 0
    if love.keyboard.isDown("w") then dy = dy - 1 end
    if love.keyboard.isDown("s") then dy = dy + 1 end
    if love.keyboard.isDown("a") then dx = dx - 1 end
    if love.keyboard.isDown("d") then dx = dx + 1 end

    if dx ~= 0 or dy ~= 0 then
        local len = math.sqrt(dx * dx + dy * dy)
        dx, dy = dx / len, dy / len

        local newX = self.player.x + dx * self.player.speed * dt
        local newY = self.player.y + dy * self.player.speed * dt
        newX = math.max(0, math.min(800 - self.player.w, newX))
        newY = math.max(0, math.min(600 - self.player.h, newY))

        Game.world:update(self.player, newX, newY, self.player.w, self.player.h)
        self.player.x, self.player.y = newX, newY
    end

    -- Player rotation
    self.player.angle = math.angle(
        self.player.x + self.player.w/2,
        self.player.y + self.player.h/2,
        Screen.mouse()
    )

    if self.player.shootCooldown > 0 then
        self.player.shootCooldown = self.player.shootCooldown - dt
    end
end

function GameScene:updateEnemies(dt)
    for i = #self.enemies, 1, -1 do
        local enemy = self.enemies[i]

        -- Move toward player
        local px, py = self.player.x + self.player.w/2, self.player.y + self.player.h/2
        local ex, ey = enemy.x + enemy.w/2, enemy.y + enemy.h/2
        local angle = math.angle(ex, ey, px, py)

        if enemy.type == "melee" or enemy.type == "boss" then
            local speed = self:getEnemySpeed(enemy) * dt
            local newX = enemy.x + math.cos(angle) * speed
            local newY = enemy.y + math.sin(angle) * speed

            -- Simple collision avoidance between enemies
            local blocked = false
            for j, other in ipairs(self.enemies) do
                if other ~= enemy then
                    local dist = math.sqrt((newX - other.x)^2 + (newY - other.y)^2)
                    if dist < 52 then blocked = true end
                end
            end

            if not blocked then
                Game.world:update(enemy, newX, newY, enemy.w, enemy.h)
                enemy.x, enemy.y = newX, newY
            end

            -- Attack player if close
            if enemy.attackCooldown > 0 then
                enemy.attackCooldown = enemy.attackCooldown - dt
            else
                local dist = math.sqrt((px - ex)^2 + (py - ey)^2)
                if dist < 62 then
                    self:hurtPlayer(enemy.damage)
                    enemy.attackCooldown = 1
                    print("Player hit! HP: " .. math.floor(self.player.health))
                end
            end
        elseif enemy.type == "ranged" then
            -- Shoot at player from distance
            if enemy.attackCooldown > 0 then
                enemy.attackCooldown = enemy.attackCooldown - dt
            else
                local dist = math.sqrt((px - ex)^2 + (py - ey)^2)
                if dist > 100 and dist < 400 then
                    local projColor = Colors.enemyRanged
                    local projDamage = enemy.damage
                    if self:enemyHasModifier(enemy, "Flame Bullets") then
                        projColor = {255, 100, 50}
                        projDamage = projDamage * 1.5
                    end

                    local proj = {
                        x = ex,
                        y = ey,
                        vx = math.cos(angle) * 200,
                        vy = math.sin(angle) * 200,
                        damage = projDamage,
                        color = projColor,
                        isEnemy = true
                    }
                    table.insert(self.projectiles, proj)
                    enemy.attackCooldown = 2
                elseif dist <= 100 then
                    -- Retreat
                    local newX = enemy.x - math.cos(angle) * 30 * dt
                    local newY = enemy.y - math.sin(angle) * 30 * dt
                    Game.world:update(enemy, newX, newY, enemy.w, enemy.h)
                    enemy.x, enemy.y = newX, newY
                else
                    -- Move closer
                    local speed = self:getEnemySpeed(enemy) * dt
                    local newX = enemy.x + math.cos(angle) * speed
                    local newY = enemy.y + math.sin(angle) * speed
                    Game.world:update(enemy, newX, newY, enemy.w, enemy.h)
                    enemy.x, enemy.y = newX, newY
                end
            end
        end

        if self:enemyHasModifier(enemy, "Regeneration") and enemy.health < enemy.maxHealth then
            enemy.health = math.min(enemy.maxHealth, enemy.health + 8 * dt)
        end
    end
end

function GameScene:updateProjectiles(dt)
    for i = #self.projectiles, 1, -1 do
        local proj = self.projectiles[i]
        proj.px, proj.py = proj.x, proj.y
        proj.x = proj.x + proj.vx * dt
        proj.y = proj.y + proj.vy * dt

        -- Check bounds
        if proj.x < -20 or proj.x > 820 or proj.y < -20 or proj.y > 620 then
            table.remove(self.projectiles, i)
        -- Check enemy hits
        elseif proj.isEnemy then
            local px, py = self.player.x, self.player.y
            if proj.x > px and proj.x < px + self.player.w and
               proj.y > py and proj.y < py + self.player.h then
                self:hurtPlayer(proj.damage)
                table.remove(self.projectiles, i)
            end
        -- Check player hits
        else
            for j = #self.enemies, 1, -1 do
                local enemy = self.enemies[j]
                if proj.x > enemy.x and proj.x < enemy.x + enemy.w and
                   proj.y > enemy.y and proj.y < enemy.y + enemy.h then
                    local damage = self:getEnemyDamageTaken(enemy, proj.damage)
                    enemy.health = enemy.health - damage
                    enemy.hitFlash = 0.09
                    self:addShake(0.7)
                    self:spawnFloatingText(enemy.x + enemy.w/2, enemy.y, "-" .. math.floor(damage), {255, 230, 160})
                    Particles.spawnBurst(self.particles, proj.x, proj.y, {
                        count = 5,
                        speed = 90,
                        life = 0.22,
                        radius = 1.6,
                        color = proj.color or {255, 220, 140},
                        kind = "spark",
                        drag = 0.86
                    })
                    table.remove(self.projectiles, i)

                    if enemy.health <= 0 then
                        self:enemyKilled(enemy, j)
                    end
                    break
                end
            end
        end
    end
end

function GameScene:enemyKilled(enemy, index)
    Game.world:remove(enemy)
    table.remove(self.enemies, index)

    local cx, cy = enemy.x + enemy.w / 2, enemy.y + enemy.h / 2
    local splatter = (enemy.type == "ranged" or enemy.boss) and Sprites.images.fx.splatter_green or Sprites.images.fx.splatter_red
    if splatter then
        table.insert(self.decals, {
            image = splatter,
            x = cx,
            y = cy,
            rot = love.math.random() * math.pi * 2,
            life = 12,
            maxLife = 12,
            scale = enemy.boss and 1.15 or 0.75
        })
        if #self.decals > 26 then
            table.remove(self.decals, 1)
        end
    end

    self:addShake(enemy.boss and 8 or 1.6)
    Particles.spawnBurst(self.particles, cx, cy, {
        count = enemy.boss and 26 or 12,
        speed = enemy.boss and 160 or 110,
        life = 0.45,
        radius = enemy.boss and 2.4 or 1.5,
        color = enemy.boss and Colors.boss or (enemy.type == "ranged" and {120, 230, 90} or Colors.enemyMelee),
        kind = "spark",
        gravity = 40
    })

    -- Drop loot
    local lootChance = 0.3 + (enemy.type == "boss" and 0.7 or 0)
    if math.random() < lootChance or enemy.boss then
        self:dropLoot(enemy.x + enemy.w/2, enemy.y + enemy.h/2, enemy.boss)
    end

    -- Award currency based on enemy type
    local currencyGain = 0
    if enemy.boss then
        currencyGain = 100 + (self.wave * 10)  -- Boss gives lots of currency
    elseif enemy.type == "ranged" then
        currencyGain = 25 + (self.wave * 2)    -- Ranged enemies worth more
    else
        currencyGain = 10 + (self.wave * 1)    -- Melee enemies give standard currency
    end
    
    Game.currency = (Game.currency or 0) + currencyGain
    print("Gold earned: +" .. currencyGain .. " (Total: " .. Game.currency .. ")")

    -- XP
    local xpGain = enemy.boss and 100 or 20
    self.player.xp = self.player.xp + xpGain
    if self.player.xp >= self.player.nextLevelXp then
        self.player.level = self.player.level + 1
        self.player.xp = self.player.xp - self.player.nextLevelXp
        self.player.nextLevelXp = math.floor(self.player.nextLevelXp * 1.5)
        self.player.maxHealth = self.player.maxHealth + 20
        self.player.health = self.player.maxHealth
        print("LEVEL UP! Level " .. self.player.level)
    end

    print("Enemy killed! XP: " .. self.player.xp .. "/" .. self.player.nextLevelXp)
end

function GameScene:dropLoot(x, y, isBoss)
    local gun = self:generateRandomGun()

    -- Boost for boss
    if isBoss then
        gun.damage = gun.damage * 2
        gun.level = self.wave + 2
        print("BOSS LOOT: " .. gun.name .. " (" .. gun.rarity .. ")")
    end

    local drop = {
        x = x,
        y = y,
        gun = gun,
        bobOffset = 0,
        bobSpeed = 3
    }
    table.insert(self.lootDrops, drop)
end

function GameScene:updateLootDrops(dt)
    for i = #self.lootDrops, 1, -1 do
        local drop = self.lootDrops[i]
        drop.bobOffset = drop.bobOffset + drop.bobSpeed * dt

        -- Auto-pickup when close
        local dist = math.sqrt(
            (drop.x - self.player.x - self.player.w/2)^2 +
            (drop.y - self.player.y - self.player.h/2)^2
        )

        if dist < 50 then
            table.insert(Game.collectedGuns, drop.gun)
            print("Acquired: " .. drop.gun.name .. " (" .. drop.gun.rarity .. ")")

            Particles.spawnBurst(self.particles, drop.x, drop.y, {
                count = 8,
                speed = 50,
                life = 0.35,
                radius = 2,
                color = drop.gun.color
            })
            self:spawnFloatingText(drop.x, drop.y - 10, drop.gun.name, drop.gun.color)

            -- Equip if better than current
            if not self.player.weapon or drop.gun.damage > self.player.weapon.damage then
                self.player.weapon = PlayerStats.applyWeaponModifiers(drop.gun)
                print("Equipped: " .. drop.gun.name)
            end

            table.remove(self.lootDrops, i)
        end
    end
end

function GameScene:throwGrenade()
    if self.player.grenades <= 0 then return end

    self.player.grenades = self.player.grenades - 1

    local mx, my = Screen.mouse()
    local px, py = self.player.x + self.player.w/2, self.player.y + self.player.h/2
    local angle = math.angle(px, py, mx, my)

    local grenade = {
        x = px,
        y = py,
        vx = math.cos(angle) * 300,
        vy = math.sin(angle) * 300,
        timer = 1,
        radius = 100,
        damage = 50
    }
    table.insert(self.grenades, grenade)
end

function GameScene:reloadWeapon()
    if self.player.weapon then
        self.player.weapon.ammo = self.player.weapon.magSize
    end
end

function GameScene:shoot()
    if self.dead or self.waveClearTimer > 0 then
        return
    end

    if self.player.shootCooldown > 0 then
        return
    end

    if not self.player.weapon or self.player.weapon.ammo <= 0 then
        return
    end

    self.player.weapon.ammo = self.player.weapon.ammo - 1
    self.player.shootCooldown = self.player.weapon.fireRate

    local cx, cy = self.player.x + self.player.w/2, self.player.y + self.player.h/2
    local angle = self.player.angle + (math.random() - 0.5) * self.player.weapon.spread
    local elementColors = {
        Frost = {150, 220, 255},
        Shock = {190, 170, 255},
        Corrosive = {150, 230, 80},
        Incendiary = {255, 150, 50},
        Explosive = {255, 90, 60}
    }
    local color = elementColors[self.player.weapon.element] or self.player.weapon.color or {255, 226, 140}

    local proj = {
        x = cx + math.cos(angle) * 18,
        y = cy + math.sin(angle) * 18,
        vx = math.cos(angle) * 500,
        vy = math.sin(angle) * 500,
        damage = self.player.weapon.damage,
        color = color,
        isEnemy = false
    }
    table.insert(self.projectiles, proj)
    table.insert(self.muzzles, {
        x = cx + math.cos(self.player.angle) * 28,
        y = cy + math.sin(self.player.angle) * 28,
        angle = self.player.angle,
        life = 0.05,
        maxLife = 0.05,
        color = color
    })
    self:addShake(1.1)
    Particles.spawnBurst(self.particles, proj.x, proj.y, {
        count = 3,
        speed = 40,
        life = 0.08,
        radius = 1.2,
        color = color,
        kind = "spark",
        drag = 0.7
    })
end

function GameScene:updateExplosions(dt)
    for index = #self.explosions, 1, -1 do
        local explosion = self.explosions[index]
        explosion.timer = explosion.timer - dt
        if explosion.timer <= 0 then
            table.remove(self.explosions, index)
        end
    end
end

function GameScene:updateGrenades(dt)
    for i = #self.grenades, 1, -1 do
        local grenade = self.grenades[i]
        grenade.timer = grenade.timer - dt
        grenade.x = grenade.x + grenade.vx * dt
        grenade.y = grenade.y + grenade.vy * dt
        grenade.vx = grenade.vx * 0.9

        if grenade.timer <= 0 then
            table.insert(self.explosions, {
                x = grenade.x,
                y = grenade.y,
                timer = 0.35,
                duration = 0.35,
                radius = grenade.radius
            })

            self:addShake(7)
            Particles.spawnBurst(self.particles, grenade.x, grenade.y, {
                count = 22,
                speed = 180,
                life = 0.5,
                radius = 2.2,
                color = {255, 150, 60},
                kind = "spark",
                gravity = 80
            })

            for j = #self.enemies, 1, -1 do
                local enemy = self.enemies[j]
                local dist = math.sqrt((grenade.x - (enemy.x + enemy.w/2))^2 + (grenade.y - (enemy.y + enemy.h/2))^2)
                if dist < grenade.radius then
                    enemy.health = enemy.health - self:getEnemyDamageTaken(enemy, grenade.damage)
                    if enemy.health <= 0 then
                        self:enemyKilled(enemy, j)
                    end
                end
            end
            table.remove(self.grenades, i)
        end
    end
end

function GameScene:drawEnemyPlate(enemy)
    local image = Sprites.getEnemyImage(enemy)
    local top = enemy.y
    if image then
        top = enemy.y + enemy.h / 2 - image:getHeight() / 2
    end

    local healthPercent = math.max(0, enemy.health / enemy.maxHealth)
    local barW = math.max(enemy.w, 36)
    local barX = enemy.x + enemy.w / 2 - barW / 2
    local barY = top - 8
    love.graphics.setColor(0.15, 0.02, 0.02, 0.9)
    love.graphics.rectangle("fill", barX, barY, barW, 4, 1, 1)
    local fill = enemy.boss and {1, 0.72, 0.22} or {0.45, 0.82, 0.32}
    Visuals.color(fill)
    love.graphics.rectangle("fill", barX, barY, barW * healthPercent, 4, 1, 1)

    if enemy.boss then
        love.graphics.setFont(Fonts.get(8))
        Visuals.text(enemy.name or "BOSS", barX - 20, barY - 12, {1, 0.92, 0.7}, barW + 40, "center")
        if enemy.modifiers then
            for i, mod in ipairs(enemy.modifiers) do
                love.graphics.setFont(Fonts.get(8))
                Visuals.text(mod.name, barX - 24, barY - 22 - i * 9, mod.color, barW + 48, "center")
            end
        end
    end
end

function GameScene:drawWorld()
    Visuals.drawBackdrop(Visuals.arenaCanvas())

    local pulse = Visuals.flicker(self.time, 5, 0.18)
    local lamps = {{46, 36}, {754, 36}, {46, 564}, {754, 564}}
    for _, lamp in ipairs(lamps) do
        Visuals.glow(lamp[1], lamp[2], 78, {1, 0.62, 0.22}, 0.55 * pulse)
    end
    Visuals.glow(400, 300, 120, {1, 0.55, 0.2}, 0.12)

    local px = self.player.x + self.player.w / 2
    local py = self.player.y + self.player.h / 2
    local aim = self.player.angle
    love.graphics.setBlendMode("add")
    love.graphics.setColor(1, 0.78, 0.4, 0.05)
    love.graphics.polygon("fill",
        px, py,
        px + math.cos(aim - 0.32) * 150, py + math.sin(aim - 0.32) * 150,
        px + math.cos(aim + 0.32) * 150, py + math.sin(aim + 0.32) * 150
    )
    love.graphics.setBlendMode("alpha")

    for _, decal in ipairs(self.decals) do
        local alpha = math.min(1, decal.life / 2)
        if decal.life < 2 then
            alpha = decal.life / 2
        end
        local iw, ih = decal.image:getDimensions()
        love.graphics.setColor(1, 1, 1, alpha * 0.8)
        love.graphics.draw(decal.image, decal.x, decal.y, decal.rot, decal.scale, decal.scale, iw / 2, ih / 2)
    end

    for _, drop in ipairs(self.lootDrops) do
        local bobY = drop.y + math.sin(drop.bobOffset) * 4
        local glow = 0.35 + 0.15 * math.sin(self.time * 4 + drop.x)
        Visuals.glow(drop.x, bobY, 22, Visuals.rarity(drop.gun.rarity), glow)
        Sprites.drawLootChest(drop.x, drop.y, drop.gun.rarity, bobY)
    end

    local actors = {}
    for _, enemy in ipairs(self.enemies) do
        actors[#actors + 1] = enemy
    end
    actors[#actors + 1] = self.player
    table.sort(actors, function(a, b)
        return (a.y + a.h) < (b.y + b.h)
    end)

    for _, actor in ipairs(actors) do
        if actor == self.player then
            Sprites.drawHero(self.player.x, self.player.y, self.player.w, self.player.h, self.player.angle)
        else
            Sprites.drawEnemy(actor)
            self:drawEnemyPlate(actor)
        end
    end

    for _, proj in ipairs(self.projectiles) do
        local r, g, b = Visuals.rgb(proj.color)
        love.graphics.setBlendMode("add")
        love.graphics.setColor(r, g, b, 0.55)
        love.graphics.setLineWidth(2)
        love.graphics.line(proj.px or proj.x, proj.py or proj.y, proj.x, proj.y)
        love.graphics.setLineWidth(1)
        love.graphics.setBlendMode("alpha")
        local angle = math.atan2(proj.vy, proj.vx)
        Sprites.drawProjectile(proj.x, proj.y, angle, {r, g, b, 1})
    end

    for _, grenade in ipairs(self.grenades) do
        love.graphics.setColor(0, 0, 0, 0.35)
        love.graphics.ellipse("fill", grenade.x, grenade.y + 8, 7, 3)
        Sprites.drawGrenade(grenade.x, grenade.y)
        if math.floor(self.time * 12) % 2 == 0 then
            Visuals.glow(grenade.x, grenade.y - 8, 8, {1, 0.4, 0.15}, 0.8)
        end
    end

    for _, muzzle in ipairs(self.muzzles) do
        local alpha = muzzle.life / muzzle.maxLife
        Visuals.glow(muzzle.x, muzzle.y, 16 * alpha, muzzle.color, alpha)
    end

    for _, explosion in ipairs(self.explosions) do
        local alpha = explosion.timer / explosion.duration
        Visuals.glow(explosion.x, explosion.y, explosion.radius * (1.1 - alpha), {1, 0.45, 0.12}, alpha * 0.7)
        love.graphics.setColor(1, 0.85, 0.45, alpha * 0.7)
        love.graphics.setLineWidth(2)
        love.graphics.circle("line", explosion.x, explosion.y, explosion.radius * (1 - alpha))
        love.graphics.setLineWidth(1)
        Sprites.drawExplosion(explosion.x, explosion.y, explosion.timer, explosion.duration, explosion.radius)
    end

    Particles.draw(self.particles)

    love.graphics.setFont(Fonts.get(8))
    for _, floater in ipairs(self.floatingTexts) do
        local alpha = math.max(0, floater.life / 0.8)
        local color = {floater.color[1], floater.color[2], floater.color[3], alpha}
        Visuals.text(floater.text, floater.x - 40, floater.y, color, 80, "center")
    end
end

function GameScene:drawHud()
    Visuals.panel(12, 12, 156, 40)
    love.graphics.setFont(Fonts.get(8))
    Visuals.text("WAVE", 24, 16, {0.78, 0.66, 0.42})
    love.graphics.setFont(Fonts.get(16))
    Visuals.text(string.format("%02d", self.wave), 68, 16, {0.98, 0.93, 0.82})
    love.graphics.setFont(Fonts.get(8))
    Visuals.text("HOSTILES " .. #self.enemies, 24, 34, {0.9, 0.55, 0.42})

    Visuals.panel(628, 12, 160, 40)
    love.graphics.setFont(Fonts.get(8))
    Visuals.text("GOLD", 642, 18, {0.95, 0.78, 0.32})
    love.graphics.setFont(Fonts.get(16))
    Visuals.text(Visuals.comma(Game.currency or 0), 690, 20, {1, 0.9, 0.55}, 86, "right")

    local hpFrac = math.max(0, self.player.health / self.player.maxHealth)
    local ghost = (self.healthShown or self.player.health) / self.player.maxHealth
    local hpColor = hpFrac < 0.3 and {0.9, 0.24, 0.18} or {0.42, 0.8, 0.34}
    Visuals.panel(12, 528, 250, 58)
    love.graphics.setFont(Fonts.get(8))
    Visuals.text("LV " .. self.player.level, 24, 534, {0.95, 0.84, 0.5})
    Visuals.text(math.floor(math.max(0, self.player.health)) .. " / " .. self.player.maxHealth, 80, 534, {0.9, 0.9, 0.86}, 168, "right")
    Visuals.bar(24, 548, 226, 12, hpFrac, hpColor, ghost)
    Visuals.bar(24, 566, 226, 6, self.player.xp / self.player.nextLevelXp, {0.62, 0.4, 0.95})

    if self.player.weapon then
        local weapon = self.player.weapon
        local rarity = Visuals.rarity(weapon.rarity)
        Visuals.panel(500, 508, 288, 78, rarity)
        love.graphics.setFont(Fonts.get(8))
        Visuals.text(string.upper(weapon.rarity or "common"), 516, 514, rarity)
        Visuals.text("DMG " .. math.floor(weapon.damage), 680, 514, {0.9, 0.55, 0.4}, 96, "right")
        love.graphics.setFont(Fonts.get(16))
        Visuals.text(weapon.name, 516, 526, {0.98, 0.94, 0.86}, 260, "left")
        local ammoFrac = weapon.magSize > 0 and weapon.ammo / weapon.magSize or 0
        Visuals.bar(516, 548, 180, 8, ammoFrac, {0.95, 0.78, 0.32})
        love.graphics.setFont(Fonts.get(8))
        Visuals.text(weapon.ammo .. "/" .. weapon.magSize, 700, 546, {0.95, 0.9, 0.75}, 76, "right")
        Visuals.text("GRENADES", 516, 564, {0.7, 0.64, 0.52})
        for i = 1, 3 do
            local filled = i <= self.player.grenades
            if filled then
                love.graphics.setColor(0.35, 0.7, 0.32, 1)
            else
                love.graphics.setColor(0.25, 0.22, 0.18, 1)
            end
            love.graphics.circle("fill", 590 + i * 14, 568, 4)
            love.graphics.setColor(0.9, 0.75, 0.4, filled and 0.9 or 0.3)
            love.graphics.circle("line", 590 + i * 14, 568, 4)
        end
    end

    love.graphics.setFont(Fonts.get(8))
    Visuals.text("LMB FIRE    R RELOAD    G GRENADE    ESC EXTRACT", 0, 584, {0.75, 0.68, 0.55, 0.85}, 800, "center")

    local mx, my = Screen.mouse()
    Visuals.crosshair(mx, my, self.player.weapon and Visuals.rarity(self.player.weapon.rarity) or {1, 0.95, 0.8})
end

function GameScene:drawOverlays()
    if self.waveBanner > 0 and self.waveClearTimer <= 0 and not self.dead then
        local alpha = math.min(1, self.waveBanner)
        if self.waveBanner < 0.4 then
            alpha = self.waveBanner / 0.4
        end
        love.graphics.setFont(Fonts.get(24))
        Visuals.text(self.bannerText, 0, 132, {1, 0.86, 0.45, alpha}, 800, "center")
    end

    if self.hurtFlash > 0 then
        love.graphics.setColor(0.7, 0.05, 0.04, math.min(0.35, self.hurtFlash))
        love.graphics.rectangle("fill", 0, 0, 800, 600)
    end

    if self.waveClearTimer > 0 then
        love.graphics.setColor(0.02, 0.015, 0.02, 0.55)
        love.graphics.rectangle("fill", 0, 0, 800, 600)
        love.graphics.setColor(0, 0, 0, 0.92)
        love.graphics.rectangle("fill", 0, 0, 800, 70)
        love.graphics.rectangle("fill", 0, 530, 800, 70)
        love.graphics.setFont(Fonts.get(24))
        Visuals.text(self.waveAnnouncement, 0, 250, {1, 0.84, 0.4}, 800, "center")
        love.graphics.setFont(Fonts.get(8))
        Visuals.text("NEXT WAVE INCOMING", 0, 286, {0.9, 0.86, 0.75}, 800, "center")
    end

    if self.dead then
        love.graphics.setColor(0.08, 0.01, 0.01, 0.72)
        love.graphics.rectangle("fill", 0, 0, 800, 600)
        Visuals.panel(200, 180, 400, 220)
        love.graphics.setFont(Fonts.get(24))
        Visuals.text("YOU DIED", 200, 200, {1, 0.35, 0.28}, 400, "center")
        love.graphics.setFont(Fonts.get(8))
        Visuals.text("WAVE REACHED  " .. self.wave, 220, 244, {0.95, 0.9, 0.82}, 360, "center")
        Visuals.text("BEST WAVE  " .. (Game.bestWave or self.wave), 220, 260, {0.95, 0.9, 0.82}, 360, "center")
        Visuals.text("LOOT COLLECTED  " .. #Game.collectedGuns, 220, 276, {0.95, 0.84, 0.45}, 360, "center")
        Visuals.text("GOLD  " .. Visuals.comma(Game.currency or 0), 220, 292, {1, 0.82, 0.35}, 360, "center")
        love.graphics.setFont(Fonts.get(16))
        Visuals.text("R  RETURN TO HQ", 200, 340, {0.98, 0.94, 0.86}, 400, "center")
    end
end

function GameScene:draw()
    local shakeX, shakeY = 0, 0
    if self.shake > 0.15 then
        local spin = self.time * 46
        shakeX = math.sin(spin * 1.7) * self.shake
        shakeY = math.cos(spin * 1.15) * self.shake
    end

    love.graphics.push()
    love.graphics.translate(shakeX, shakeY)
    self:drawWorld()
    love.graphics.pop()

    local missing = 0
    if self.player.health < self.player.maxHealth * 0.3 then
        missing = 1 - (self.player.health / (self.player.maxHealth * 0.3))
    end
    Visuals.grade()
    Visuals.vignette(math.max(0, missing), self.time)
    self:drawHud()
    self:drawOverlays()
end


function GameScene:keypressed(key)
    if self.dead then
        if key == "r" then
            self:returnToHQ(true)
        end
        return
    end

    if key == "r" then
        self:reloadWeapon()
    elseif key == "g" then
        self:throwGrenade()
    elseif key == "escape" then
        self:returnToHQ(false)
    end
end

function GameScene:mousepressed(x, y, button)
    if button == 1 then
        self:shoot()
    end
end

function GameScene:returnToHQ(wasDeath)
    if wasDeath then
        Game.wave = 1
    else
        Game.bestWave = math.max(Game.bestWave or 1, self.wave)
    end

    Game.player = {
        health = wasDeath and self.player.maxHealth or math.max(1, self.player.health),
        maxHealth = self.player.maxHealth,
        weapon = self.player.weapon
    }
    Game.equippedWeapon = table.copy(self.player.weapon)

    Save.save()
    Game.world = bump.newWorld(64)
    SceneManager.switch(HQScene)
end

-- Register scene
SceneManager.add("game", GameScene)
