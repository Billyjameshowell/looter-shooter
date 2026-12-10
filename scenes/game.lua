-- Game Scene - The main gameplay loop (waves, combat, loot)
local PlayerStats = require("utils.player_stats")
local Save = require("utils.save")
local Fonts = require("utils.fonts")
local Particles = require("utils.particles")
local Sprites = require("utils.sprites")
local Visuals = require("utils.visuals")
local Screen = require("utils.screen")
local Feel = require("utils.feel")
local Sfx = require("utils.sfx")
local Motion = require("utils.motion")

local PICKUP_PULL = 90
local PICKUP_TOUCH = 18
local RELOAD_TIME = 0.45
local FIRE_BUFFER = 0.12
local HURT_TIME = 0.45

local LEVEL_CARDS = {
    {id = "damage", name = "Heavy Rounds", desc = "+15% damage"},
    {id = "fireRate", name = "Quick Hands", desc = "+12% fire rate"},
    {id = "health", name = "Field Dressing", desc = "+20 max HP and heal"},
    {id = "speed", name = "Light Step", desc = "+10% move speed"},
    {id = "spread", name = "Steady Aim", desc = "Tighter spread"},
    {id = "grenade", name = "Extra Grenade", desc = "+1 grenade"}
}

local PICKUP_PITCH = {
    common = 0.9,
    rare = 1.05,
    epic = 1.2,
    legendary = 1.4,
    grail = 1.7
}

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
    muzzles = {},
    fireBuffer = 0,
    pendingGun = nil,
    pendingTimer = 0,
    levelUpActive = false,
    levelUpQueue = 0,
    levelChoices = nil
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
    self.muzzles = {}
    self.fireBuffer = 0
    self.pendingGun = nil
    self.pendingTimer = 0
    self.levelUpActive = false
    self.levelUpQueue = 0
    self.levelChoices = nil
    self.time = 0
    self.decals = {}
    self.healthShown = nil
    Feel.reset()
    Sfx.load()

    local saved = Game.player or {}
    local bonusHealth = saved.bonusHealth or 0
    local maxHealth = PlayerStats.getMaxHealth(100) + bonusHealth
    local startingHealth = saved.health or maxHealth

    self.player = {
        x = 382,
        y = 268,
        w = 36,
        h = 52,
        speed = 245,
        vx = 0,
        vy = 0,
        health = math.min(startingHealth, maxHealth),
        maxHealth = maxHealth,
        angle = 0,
        weapon = nil,
        grenades = 3 + (saved.bonusGrenades or 0),
        xp = 0,
        level = 1,
        nextLevelXp = 100,
        shootCooldown = 0,
        reloadTimer = 0,
        hurtTimer = 0,
        bonusDamage = saved.bonusDamage or 0,
        bonusFireRate = saved.bonusFireRate or 0,
        bonusSpeed = saved.bonusSpeed or 0,
        bonusSpread = saved.bonusSpread or 1,
        bonusHealth = bonusHealth,
        bonusGrenades = saved.bonusGrenades or 0
    }

    if Game.equippedWeapon then
        self.player.weapon = PlayerStats.applyWeaponModifiers(Game.equippedWeapon)
    else
        self.player.weapon = PlayerStats.applyWeaponModifiers(self:generateStartingGun())
    end

    Game.world:add(self.player, self.player.x, self.player.y, self.player.w, self.player.h)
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
        name = isBoss and self:generateBossName() or nil,
        modifiers = isBoss and self:generateBossModifiers() or {},
        state = "chase",
        stateTimer = 0,
        aimAngle = 0,
        vx = 0,
        vy = 0,
        squash = 0,
        hitFlash = 0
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

function GameScene:moveSpeed()
    return self.player.speed * (1 + (self.player.bonusSpeed or 0))
end

function GameScene:weaponDamage()
    return self.player.weapon.damage * (1 + (self.player.bonusDamage or 0))
end

function GameScene:weaponFireRate()
    return self.player.weapon.fireRate / (1 + (self.player.bonusFireRate or 0))
end

function GameScene:weaponSpread()
    return self.player.weapon.spread * (self.player.bonusSpread or 1)
end

function GameScene:aimPoint()
    local ox, oy = Feel.offset()
    local mx, my = Screen.mouse()
    return mx - ox, my - oy
end

function GameScene:update(dt)
    self.time = (self.time or 0) + dt
    self.waveBanner = math.max(0, (self.waveBanner or 0) - dt)
    if self.player then
        if self.healthShown == nil then
            self.healthShown = self.player.health
        end
        self.healthShown = self.healthShown + (self.player.health - self.healthShown) * math.min(1, dt * 5)
    end
    for index = #(self.decals or {}), 1, -1 do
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

    local simDt = math.min(Feel.update(dt), 1 / 30)

    if self.fireBuffer > 0 then
        self.fireBuffer = self.fireBuffer - dt
    end
    if self.pendingTimer > 0 and not self.levelUpActive and not self.dead then
        self.pendingTimer = self.pendingTimer - dt
        if self.pendingTimer <= 0 then
            self.pendingGun = nil
        end
    end

    if self.dead then
        self:updateFloatingTexts(dt)
        Particles.update(self.particles, dt)
        self:updateMuzzles(dt)
        return
    end

    if self.levelUpActive then
        return
    end

    if self.waveClearTimer > 0 then
        self.waveClearTimer = self.waveClearTimer - simDt
        self:updateFloatingTexts(simDt)
        Particles.update(self.particles, simDt)
        self:updateMuzzles(simDt)

        if self.waveClearTimer <= 0 then
            self:advanceWave()
        end
        return
    end

    self:updatePlayer(simDt)
    self:updateEnemies(simDt)
    self:updateProjectiles(simDt)
    self:updateLootDrops(simDt)
    self:updateGrenades(simDt)
    self:updateExplosions(simDt)
    self:updateMuzzles(simDt)
    self:updateFloatingTexts(simDt)
    Particles.update(self.particles, simDt)

    if self.player.health <= 0 then
        self.dead = true
        self.levelUpActive = false
        self.levelUpQueue = 0
        print("You died! Press R to return to HQ.")
        return
    end

    if love.mouse.isDown(1) or self.fireBuffer > 0 then
        self:tryShoot()
    end

    if #self.enemies == 0 and not self.levelUpActive and self.waveClearTimer <= 0 then
        self:beginWaveClear()
    end
end

function GameScene:updatePlayer(dt)
    local wishX, wishY = Motion.wishFromKeys()
    local newX, newY = Motion.step(self.player, wishX, wishY, dt, self:moveSpeed())
    Game.world:update(self.player, newX, newY, self.player.w, self.player.h)
    self.player.x, self.player.y = newX, newY

    local mx, my = self:aimPoint()
    self.player.angle = math.angle(
        self.player.x + self.player.w / 2,
        self.player.y + self.player.h / 2,
        mx,
        my
    )

    if self.player.shootCooldown > 0 then
        self.player.shootCooldown = self.player.shootCooldown - dt
    end

    if self.player.reloadTimer > 0 then
        self.player.reloadTimer = self.player.reloadTimer - dt
        if self.player.reloadTimer <= 0 then
            self.player.reloadTimer = 0
            if self.player.weapon then
                self.player.weapon.ammo = self.player.weapon.magSize
            end
            Sfx.play("reload", 1.45, 0.35)
        end
    end

    if self.player.hurtTimer > 0 then
        self.player.hurtTimer = self.player.hurtTimer - dt
    end
end

function GameScene:moveEnemy(enemy, dirX, dirY, speed, dt)
    local chaseX = dirX * speed * dt
    local chaseY = dirY * speed * dt
    local pushX = (enemy.vx or 0) * dt
    local pushY = (enemy.vy or 0) * dt
    local newX = enemy.x + chaseX + pushX
    local newY = enemy.y + chaseY + pushY

    local blocked = false
    for _, other in ipairs(self.enemies) do
        if other ~= enemy then
            local dx = (newX + enemy.w / 2) - (other.x + other.w / 2)
            local dy = (newY + enemy.h / 2) - (other.y + other.h / 2)
            if dx * dx + dy * dy < 52 * 52 then
                blocked = true
                break
            end
        end
    end

    if blocked then
        newX = enemy.x + pushX
        newY = enemy.y + pushY
    end

    Game.world:update(enemy, newX, newY, enemy.w, enemy.h)
    enemy.x, enemy.y = newX, newY
end

function GameScene:updateMeleeEnemy(enemy, dt, angle, dist)
    local speed = self:getEnemySpeed(enemy)
    enemy.state = enemy.state or "chase"

    if enemy.state == "windup" then
        self:moveEnemy(enemy, math.cos(angle), math.sin(angle), speed * 0.15, dt)
        if enemy.stateTimer <= 0 then
            if dist < 74 then
                self:hurtPlayer(enemy.damage, enemy.x + enemy.w / 2, enemy.y + enemy.h / 2, enemy)
            end
            enemy.state = "recover"
            enemy.stateTimer = 0.28
            enemy.attackCooldown = 0.55
        end
    elseif enemy.state == "recover" then
        self:moveEnemy(enemy, math.cos(angle), math.sin(angle), speed * 0.35, dt)
        if enemy.stateTimer <= 0 then
            enemy.state = "chase"
        end
    else
        self:moveEnemy(enemy, math.cos(angle), math.sin(angle), speed, dt)
        if enemy.attackCooldown > 0 then
            enemy.attackCooldown = enemy.attackCooldown - dt
        elseif dist < 62 then
            enemy.state = "windup"
            enemy.stateTimer = 0.30
            enemy.aimAngle = angle
        end
    end
end

function GameScene:enemyShoot(enemy)
    local ex = enemy.x + enemy.w / 2
    local ey = enemy.y + enemy.h / 2
    local angle = enemy.aimAngle or 0
    local projColor = Colors.enemyRanged
    local projDamage = enemy.damage
    if self:enemyHasModifier(enemy, "Flame Bullets") then
        projColor = {255, 100, 50}
        projDamage = projDamage * 1.5
    end

    table.insert(self.projectiles, {
        x = ex,
        y = ey,
        vx = math.cos(angle) * 200,
        vy = math.sin(angle) * 200,
        angle = angle,
        damage = projDamage,
        color = projColor,
        isEnemy = true,
        source = enemy
    })
    Sfx.play("shoot", 0.7, 0.28)
end

function GameScene:updateRangedEnemy(enemy, dt, angle, dist)
    local speed = self:getEnemySpeed(enemy)
    enemy.state = enemy.state or "chase"

    if enemy.state == "windup" then
        enemy.aimAngle = enemy.aimAngle or angle
        local diff = angle - enemy.aimAngle
        while diff > math.pi do diff = diff - math.pi * 2 end
        while diff < -math.pi do diff = diff + math.pi * 2 end
        enemy.aimAngle = enemy.aimAngle + diff * math.min(1, dt * 3)
        self:moveEnemy(enemy, 0, 0, 0, dt)
        if enemy.stateTimer <= 0 then
            self:enemyShoot(enemy)
            enemy.state = "recover"
            enemy.stateTimer = 0.2
            enemy.attackCooldown = 1.6
        end
    elseif enemy.state == "recover" then
        self:moveEnemy(enemy, 0, 0, 0, dt)
        if enemy.stateTimer <= 0 then
            enemy.state = "chase"
        end
    else
        if enemy.attackCooldown > 0 then
            enemy.attackCooldown = enemy.attackCooldown - dt
        end

        if enemy.attackCooldown <= 0 and dist > 100 and dist < 400 then
            enemy.state = "windup"
            enemy.stateTimer = 0.35
            enemy.aimAngle = angle
            self:moveEnemy(enemy, 0, 0, 0, dt)
        elseif dist <= 100 then
            self:moveEnemy(enemy, -math.cos(angle), -math.sin(angle), 30, dt)
        else
            self:moveEnemy(enemy, math.cos(angle), math.sin(angle), speed, dt)
        end
    end
end

function GameScene:updateEnemies(dt)
    for _, enemy in ipairs(self.enemies) do
        enemy.squash = math.max(0, (enemy.squash or 0) - dt * 6)
        enemy.vx = (enemy.vx or 0) * math.exp(-7 * dt)
        enemy.vy = (enemy.vy or 0) * math.exp(-7 * dt)
        if enemy.stateTimer and enemy.stateTimer > 0 then
            enemy.stateTimer = enemy.stateTimer - dt
        end

        local px = self.player.x + self.player.w / 2
        local py = self.player.y + self.player.h / 2
        local ex = enemy.x + enemy.w / 2
        local ey = enemy.y + enemy.h / 2
        local angle = math.angle(ex, ey, px, py)
        local dist = math.sqrt((px - ex) ^ 2 + (py - ey) ^ 2)

        if enemy.type == "ranged" then
            self:updateRangedEnemy(enemy, dt, angle, dist)
        else
            self:updateMeleeEnemy(enemy, dt, angle, dist)
        end

        if self:enemyHasModifier(enemy, "Regeneration") and enemy.health < enemy.maxHealth then
            enemy.health = math.min(enemy.maxHealth, enemy.health + 8 * dt)
        end
    end
end

function GameScene:hurtPlayer(amount, srcX, srcY, attacker)
    if self.dead or self.player.hurtTimer > 0 then
        return
    end

    self.player.health = self.player.health - amount
    self.player.hurtTimer = HURT_TIME
    Feel.hitstop(0.03)
    Feel.addTrauma(0.34)
    Feel.flash({1, 0.18, 0.18}, 0.14)
    Feel.addRecoil(0.65)
    Sfx.play("hurt", 0.95, 0.6)

    local px = self.player.x + self.player.w / 2
    local py = self.player.y + self.player.h / 2
    local angle = math.angle(srcX or px, srcY or py, px, py)
    local shove = 220
    if attacker and self:enemyHasModifier(attacker, "Knockback") then
        shove = shove * 1.8
    end
    self.player.vx = (self.player.vx or 0) + math.cos(angle) * shove
    self.player.vy = (self.player.vy or 0) + math.sin(angle) * shove
    self:spawnFloatingText(px, self.player.y, "-" .. math.floor(amount), {255, 80, 80})
end

function GameScene:updateProjectiles(dt)
    for i = #self.projectiles, 1, -1 do
        local proj = self.projectiles[i]
        proj.px = proj.x
        proj.py = proj.y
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
                self:hurtPlayer(proj.damage, proj.x, proj.y, proj.source)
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
                    enemy.squash = 1
                    enemy.vx = (enemy.vx or 0) + proj.vx * 0.22
                    enemy.vy = (enemy.vy or 0) + proj.vy * 0.22
                    Feel.addTrauma(0.08)
                    Sfx.play("hit", 1, 0.32)
                    self:spawnFloatingText(enemy.x + enemy.w/2, enemy.y, "-" .. math.floor(damage), {255, 220, 120})
                    Particles.spawnBurst(self.particles, proj.x, proj.y, {
                        count = 5,
                        speed = 90,
                        life = 0.2,
                        radius = 2,
                        color = {255, 220, 120},
                        angle = proj.angle,
                        spread = 0.9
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

    Feel.hitstop(enemy.boss and 0.08 or 0.045)
    Feel.addTrauma(enemy.boss and 0.7 or 0.42)
    Sfx.play("kill", enemy.boss and 0.65 or 1, enemy.boss and 0.7 or 0.55)
    if enemy.boss then
        Feel.flash({1, 0.85, 0.4}, 0.12)
    end

    Particles.spawnBurst(self.particles, enemy.x + enemy.w/2, enemy.y + enemy.h/2, {
        count = enemy.boss and 24 or 10,
        speed = enemy.boss and 140 or 80,
        life = 0.45,
        radius = enemy.boss and 5 or 3,
        color = enemy.boss and Colors.boss or Colors.enemyMelee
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

    self:grantXp(enemy.boss and 100 or 20)
    print("Enemy killed! XP: " .. self.player.xp .. "/" .. self.player.nextLevelXp)
end

function GameScene:grantXp(amount)
    self.player.xp = self.player.xp + amount
    local leveled = false

    while self.player.xp >= self.player.nextLevelXp do
        self.player.level = self.player.level + 1
        self.player.xp = self.player.xp - self.player.nextLevelXp
        self.player.nextLevelXp = math.floor(self.player.nextLevelXp * 1.5)
        self.levelUpQueue = (self.levelUpQueue or 0) + 1
        leveled = true
        print("LEVEL UP! Level " .. self.player.level)
    end

    if leveled and not self.levelUpActive and not self.dead then
        self:openLevelUp()
    end
end

function GameScene:openLevelUp()
    local pool = {}
    for index, card in ipairs(LEVEL_CARDS) do
        pool[index] = card
    end

    self.levelChoices = {}
    for _ = 1, 3 do
        local pick = math.random(#pool)
        table.insert(self.levelChoices, pool[pick])
        table.remove(pool, pick)
    end

    self.levelUpActive = true
    Feel.flash({0.65, 0.85, 1}, 0.18)
    Sfx.play("levelup", 1, 0.55)
    self:spawnFloatingText(self.player.x + self.player.w / 2, self.player.y, "LEVEL UP", {180, 220, 255})
end

function GameScene:applyLevelChoice(index)
    local card = self.levelChoices and self.levelChoices[index]
    if not card then
        return
    end

    local player = self.player
    if card.id == "damage" then
        player.bonusDamage = (player.bonusDamage or 0) + 0.15
    elseif card.id == "fireRate" then
        player.bonusFireRate = (player.bonusFireRate or 0) + 0.12
    elseif card.id == "health" then
        player.bonusHealth = (player.bonusHealth or 0) + 20
        player.maxHealth = player.maxHealth + 20
        player.health = math.min(player.maxHealth, player.health + 20)
    elseif card.id == "speed" then
        player.bonusSpeed = (player.bonusSpeed or 0) + 0.10
    elseif card.id == "spread" then
        player.bonusSpread = (player.bonusSpread or 1) * 0.8
    elseif card.id == "grenade" then
        player.bonusGrenades = (player.bonusGrenades or 0) + 1
        player.grenades = player.grenades + 1
    end

    Sfx.play("pickup", 1.3, 0.45)
    self.levelUpQueue = self.levelUpQueue - 1
    if self.levelUpQueue > 0 then
        self:openLevelUp()
    else
        self.levelUpActive = false
        self.levelChoices = nil
        if not self.dead and #self.enemies == 0 and self.waveClearTimer <= 0 then
            self:beginWaveClear()
        end
    end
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
    local px = self.player.x + self.player.w / 2
    local py = self.player.y + self.player.h / 2

    for i = #self.lootDrops, 1, -1 do
        local drop = self.lootDrops[i]
        drop.bobOffset = drop.bobOffset + drop.bobSpeed * dt

        local dx = px - drop.x
        local dy = py - drop.y
        local dist = math.sqrt(dx * dx + dy * dy)

        if dist < PICKUP_PULL and dist > 1 then
            local pull = (1 - dist / PICKUP_PULL) * 320
            drop.x = drop.x + (dx / dist) * pull * dt
            drop.y = drop.y + (dy / dist) * pull * dt
            dx = px - drop.x
            dy = py - drop.y
            dist = math.sqrt(dx * dx + dy * dy)
        end

        if dist < PICKUP_TOUCH then
            self:collectLoot(drop)
            table.remove(self.lootDrops, i)
        end
    end
end

function GameScene:collectLoot(drop)
    table.insert(Game.collectedGuns, drop.gun)
    self.pendingGun = drop.gun
    self.pendingTimer = 3
    print("Acquired: " .. drop.gun.name .. " (" .. drop.gun.rarity .. ")")

    Sfx.play("pickup", PICKUP_PITCH[drop.gun.rarity] or 1, 0.5)
    Particles.spawnBurst(self.particles, drop.x, drop.y, {
        count = 8,
        speed = 50,
        life = 0.35,
        radius = 2,
        color = drop.gun.color
    })
    self:spawnFloatingText(drop.x, drop.y - 10, drop.gun.name, drop.gun.color)
end

function GameScene:equipPending()
    if not self.pendingGun then
        return
    end

    self.player.weapon = PlayerStats.applyWeaponModifiers(self.pendingGun)
    self.player.weapon.ammo = self.player.weapon.magSize
    self.player.reloadTimer = 0
    Game.equippedWeapon = table.copy(self.player.weapon)
    print("Equipped: " .. self.pendingGun.name)
    Feel.flash({1, 0.9, 0.45}, 0.1)
    Sfx.play("pickup", 1.25, 0.45)
    self.pendingGun = nil
    self.pendingTimer = 0
end

function GameScene:throwGrenade()
    if self.dead or self.levelUpActive or self.waveClearTimer > 0 then return end
    if self.player.grenades <= 0 then return end

    self.player.grenades = self.player.grenades - 1

    local mx, my = self:aimPoint()
    local px, py = self.player.x + self.player.w/2, self.player.y + self.player.h/2
    local angle = math.angle(px, py, mx, my)
    Sfx.play("shoot", 0.55, 0.3)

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
    local weapon = self.player.weapon
    if not weapon or self.player.reloadTimer > 0 then
        return
    end
    if weapon.ammo >= weapon.magSize then
        return
    end

    self.player.reloadTimer = RELOAD_TIME
    Sfx.play("reload", 0.9, 0.4)
end

function GameScene:tryShoot()
    if self.dead or self.levelUpActive or self.waveClearTimer > 0 then
        return
    end
    if not self.player.weapon then
        return
    end
    if self.player.shootCooldown > 0 or self.player.reloadTimer > 0 then
        return
    end
    if self.player.weapon.ammo <= 0 then
        self:reloadWeapon()
        return
    end

    self:shoot()
end

function GameScene:shoot()
    local weapon = self.player.weapon
    weapon.ammo = weapon.ammo - 1
    local fireRate = self:weaponFireRate()
    self.player.shootCooldown = fireRate
    self.fireBuffer = 0

    local cx = self.player.x + self.player.w / 2
    local cy = self.player.y + self.player.h / 2
    local angle = self.player.angle + (math.random() - 0.5) * self:weaponSpread()
    local kick = 80 + fireRate * 260
    self.player.vx = (self.player.vx or 0) - math.cos(self.player.angle) * kick
    self.player.vy = (self.player.vy or 0) - math.sin(self.player.angle) * kick
    Feel.addRecoil(0.35 + math.min(0.5, fireRate))
    Feel.addTrauma(fireRate * 0.22)

    local pitch = math.max(0.75, math.min(1.55, 0.65 + 0.12 / math.max(0.05, fireRate)))
    Sfx.play("shoot", pitch, 0.4)

    local elementColors = {
        Frost = {150, 220, 255},
        Shock = {190, 170, 255},
        Corrosive = {150, 230, 80},
        Incendiary = {255, 150, 50},
        Explosive = {255, 90, 60}
    }
    local color = elementColors[weapon.element] or weapon.color or {255, 226, 140}

    table.insert(self.projectiles, {
        x = cx,
        y = cy,
        vx = math.cos(angle) * 500,
        vy = math.sin(angle) * 500,
        angle = angle,
        damage = self:weaponDamage(),
        color = color,
        isEnemy = false
    })

    local muzzle = 22
    table.insert(self.muzzles, {
        x = cx + math.cos(self.player.angle) * muzzle,
        y = cy + math.sin(self.player.angle) * muzzle,
        angle = angle,
        life = 0.05,
        max = 0.05
    })
    Particles.spawnBurst(self.particles, cx + math.cos(angle) * muzzle, cy + math.sin(angle) * muzzle, {
        count = 4,
        speed = 160,
        life = 0.1,
        radius = 2,
        color = color,
        angle = angle,
        spread = 0.7,
        kind = "spark"
    })

    if weapon.ammo <= 0 then
        self:reloadWeapon()
    end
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

            Feel.hitstop(0.06)
            Feel.addTrauma(0.75)
            Feel.flash({1, 0.55, 0.2}, 0.12)
            Sfx.play("grenade", 1, 0.7)
            Particles.spawnBurst(self.particles, grenade.x, grenade.y, {
                count = 18,
                speed = 160,
                life = 0.5,
                radius = 4,
                color = {255, 140, 60}
            })

            for j = #self.enemies, 1, -1 do
                local enemy = self.enemies[j]
                local enemyX = enemy.x + enemy.w / 2
                local enemyY = enemy.y + enemy.h / 2
                local dist = math.sqrt((grenade.x - enemyX)^2 + (grenade.y - enemyY)^2)
                if dist < grenade.radius then
                    local dealt = self:getEnemyDamageTaken(enemy, grenade.damage)
                    enemy.health = enemy.health - dealt
                    enemy.squash = 1
                    local blast = math.angle(grenade.x, grenade.y, enemyX, enemyY)
                    enemy.vx = (enemy.vx or 0) + math.cos(blast) * 160
                    enemy.vy = (enemy.vy or 0) + math.sin(blast) * 160
                    self:spawnFloatingText(enemyX, enemy.y, "-" .. math.floor(dealt), {255, 160, 80})
                    if enemy.health <= 0 then
                        self:enemyKilled(enemy, j)
                    end
                end
            end
            table.remove(self.grenades, i)
        end
    end
end

function GameScene:updateMuzzles(dt)
    for index = #self.muzzles, 1, -1 do
        local flash = self.muzzles[index]
        flash.life = flash.life - dt
        if flash.life <= 0 then
            table.remove(self.muzzles, index)
        end
    end
end

function GameScene:heroScale()
    local sx, sy = Feel.playerScale()
    local speed = math.sqrt((self.player.vx or 0) ^ 2 + (self.player.vy or 0) ^ 2)
    local stretch = math.min(1, speed / math.max(1, self.player.speed))
    return sx * (1 - stretch * 0.05), sy * (1 + stretch * 0.08)
end

function GameScene:enemyScale(enemy)
    local squash = enemy.squash or 0
    local sx = 1 + squash * 0.35
    local sy = 1 - squash * 0.25
    if enemy.state == "windup" then
        local duration = enemy.type == "ranged" and 0.35 or 0.30
        local progress = 1 - math.max(0, (enemy.stateTimer or 0) / duration)
        local swell = progress * 0.18
        sx = sx + swell
        sy = sy + swell
    end
    return sx, sy
end

function GameScene:drawTelegraphs()
    for _, enemy in ipairs(self.enemies) do
        if enemy.state == "windup" then
            local ex = enemy.x + enemy.w / 2
            local ey = enemy.y + enemy.h / 2
            if enemy.type == "ranged" then
                local angle = enemy.aimAngle or 0
                love.graphics.setColor(1, 0.35, 0.3, 0.9)
                love.graphics.setLineWidth(2)
                love.graphics.line(
                    ex,
                    ey,
                    ex + math.cos(angle) * 150,
                    ey + math.sin(angle) * 150
                )
            else
                local progress = 1 - math.max(0, (enemy.stateTimer or 0) / 0.30)
                love.graphics.setColor(1, 0.28, 0.22, 0.35 + progress * 0.5)
                love.graphics.circle("line", ex, ey, 16 + progress * 28)
            end
        end
    end
    love.graphics.setLineWidth(1)
end

function GameScene:drawMuzzles()
    for _, flash in ipairs(self.muzzles) do
        local alpha = math.max(0, flash.life / flash.max)
        love.graphics.setColor(1, 0.9, 0.4, alpha)
        love.graphics.push()
        love.graphics.translate(flash.x, flash.y)
        love.graphics.rotate(flash.angle or 0)
        love.graphics.ellipse("fill", 8, 0, 16, 5)
        love.graphics.pop()
    end
end

function GameScene:drawLevelUp()
    if not self.levelUpActive or not self.levelChoices then
        return
    end

    Visuals.dim()
    love.graphics.setFont(Fonts.get(24))
    Visuals.text("LEVEL " .. self.player.level, 0, 118, {1, 0.9, 0.55}, 800, "center")
    love.graphics.setFont(Fonts.get(8))
    Visuals.text("CHOOSE ONE", 0, 152, {0.9, 0.84, 0.7}, 800, "center")

    local cardW, cardH, gap = 200, 148, 24
    local startX = (800 - (cardW * 3 + gap * 2)) / 2
    for index, card in ipairs(self.levelChoices) do
        local x = startX + (index - 1) * (cardW + gap)
        local y = 188
        Visuals.panel(x, y, cardW, cardH, {0.95, 0.78, 0.35})
        love.graphics.setFont(Fonts.get(16))
        Visuals.text(tostring(index), x, y + 12, {1, 0.86, 0.45}, cardW, "center")
        love.graphics.setFont(Fonts.get(8))
        Visuals.text(card.name, x + 12, y + 48, {1, 0.96, 0.88}, cardW - 24, "center")
        Visuals.text(card.desc, x + 16, y + 78, {0.78, 0.74, 0.66}, cardW - 32, "center")
    end
    love.graphics.setFont(Fonts.get(8))
    Visuals.text("1  2  3", 0, 352, {0.7, 0.64, 0.52}, 800, "center")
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

    local pulse = Visuals.flicker(self.time or 0, 5, 0.18)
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

    for _, decal in ipairs(self.decals or {}) do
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
        local glow = 0.35 + 0.15 * math.sin((self.time or 0) * 4 + drop.x)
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

    local blink = self.player.hurtTimer > 0 and math.floor(Feel.time * 16) % 2 == 0
    for _, actor in ipairs(actors) do
        if actor == self.player then
            if not blink then
                local sx, sy = self:heroScale()
                Sprites.drawHero(self.player.x, self.player.y, self.player.w, self.player.h, self.player.angle, sx, sy)
            end
        else
            local sx, sy = self:enemyScale(actor)
            Sprites.drawEnemy(actor, sx, sy)
            self:drawEnemyPlate(actor)
        end
    end

    self:drawTelegraphs()

    for _, proj in ipairs(self.projectiles) do
        local r, g, b = Visuals.rgb(proj.color)
        love.graphics.setBlendMode("add")
        love.graphics.setColor(r, g, b, 0.55)
        love.graphics.setLineWidth(2)
        love.graphics.line(proj.px or proj.x, proj.py or proj.y, proj.x, proj.y)
        love.graphics.setLineWidth(1)
        love.graphics.setBlendMode("alpha")
        local angle = proj.angle or math.atan2(proj.vy, proj.vx)
        Sprites.drawProjectile(proj.x, proj.y, angle, {r, g, b, 1})
    end

    for _, grenade in ipairs(self.grenades) do
        love.graphics.setColor(0, 0, 0, 0.35)
        love.graphics.ellipse("fill", grenade.x, grenade.y + 8, 7, 3)
        Sprites.drawGrenade(grenade.x, grenade.y)
        if math.floor((self.time or 0) * 12) % 2 == 0 then
            Visuals.glow(grenade.x, grenade.y - 8, 8, {1, 0.4, 0.15}, 0.8)
        end
    end

    self:drawMuzzles()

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

    local hpFrac = 0
    if self.player.maxHealth > 0 then
        hpFrac = math.max(0, self.player.health / self.player.maxHealth)
    end
    local ghost = (self.healthShown or self.player.health) / math.max(1, self.player.maxHealth)
    local hpColor = hpFrac < 0.3 and {0.9, 0.24, 0.18} or {0.42, 0.8, 0.34}
    Visuals.panel(12, 528, 250, 58)
    love.graphics.setFont(Fonts.get(8))
    Visuals.text("LV " .. self.player.level, 24, 534, {0.95, 0.84, 0.5})
    Visuals.text(math.floor(math.max(0, self.player.health)) .. " / " .. self.player.maxHealth, 80, 534, {0.9, 0.9, 0.86}, 168, "right")
    Visuals.bar(24, 548, 226, 12, hpFrac, hpColor, ghost)
    local xpFrac = 0
    if self.player.nextLevelXp > 0 then
        xpFrac = self.player.xp / self.player.nextLevelXp
    end
    Visuals.bar(24, 566, 226, 6, xpFrac, {0.62, 0.4, 0.95})

    if self.player.weapon then
        local weapon = self.player.weapon
        local rarity = Visuals.rarity(weapon.rarity)
        Visuals.panel(500, 508, 288, 78, rarity)
        love.graphics.setFont(Fonts.get(8))
        Visuals.text(string.upper(weapon.rarity or "common"), 516, 514, rarity)
        Visuals.text("DMG " .. math.floor(self:weaponDamage()), 680, 514, {0.9, 0.55, 0.4}, 96, "right")
        love.graphics.setFont(Fonts.get(16))
        Visuals.text(weapon.name, 516, 526, {0.98, 0.94, 0.86}, 260, "left")
        local ammoFrac = weapon.magSize > 0 and weapon.ammo / weapon.magSize or 0
        if self.player.reloadTimer > 0 then
            ammoFrac = 1 - (self.player.reloadTimer / RELOAD_TIME)
        end
        Visuals.bar(516, 548, 180, 8, ammoFrac, {0.95, 0.78, 0.32})
        love.graphics.setFont(Fonts.get(8))
        if self.player.reloadTimer > 0 then
            Visuals.text("RELOADING", 700, 546, {1, 0.8, 0.4}, 76, "right")
        else
            Visuals.text(weapon.ammo .. "/" .. weapon.magSize, 700, 546, {0.95, 0.9, 0.75}, 76, "right")
        end
        Visuals.text("GRENADES " .. self.player.grenades, 516, 564, {0.7, 0.64, 0.52})
        local pips = math.max(3, math.min(5, self.player.grenades))
        for i = 1, pips do
            local filled = i <= self.player.grenades
            if filled then
                love.graphics.setColor(0.35, 0.7, 0.32, 1)
            else
                love.graphics.setColor(0.25, 0.22, 0.18, 1)
            end
            love.graphics.circle("fill", 620 + i * 14, 568, 4)
            love.graphics.setColor(0.9, 0.75, 0.4, filled and 0.9 or 0.3)
            love.graphics.circle("line", 620 + i * 14, 568, 4)
        end
    end

    if self.pendingGun and self.pendingTimer > 0 and self.player.weapon then
        local gun = self.pendingGun
        local current = self.player.weapon
        Visuals.panel(160, 468, 480, 32, Visuals.rarity(gun.rarity))
        love.graphics.setFont(Fonts.get(8))
        Visuals.text(
            string.format("Q EQUIP  %s    DMG %d / %d", gun.name, math.floor(gun.damage), math.floor(current.damage)),
            160, 476, {1, 0.92, 0.7}, 480, "center"
        )
    end

    love.graphics.setFont(Fonts.get(8))
    Visuals.text("HOLD LMB FIRE    R RELOAD    G GRENADE    Q EQUIP    ESC EXTRACT", 0, 584, {0.75, 0.68, 0.55, 0.85}, 800, "center")

    local mx, my = Screen.mouse()
    Visuals.crosshair(mx, my, self.player.weapon and Visuals.rarity(self.player.weapon.rarity) or {1, 0.95, 0.8})
end

function GameScene:drawOverlays()
    if (self.waveBanner or 0) > 0 and self.waveClearTimer <= 0 and not self.dead and not self.levelUpActive then
        local alpha = math.min(1, self.waveBanner)
        if self.waveBanner < 0.4 then
            alpha = self.waveBanner / 0.4
        end
        love.graphics.setFont(Fonts.get(24))
        Visuals.text(self.bannerText or "", 0, 132, {1, 0.86, 0.45, alpha}, 800, "center")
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

    self:drawLevelUp()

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
    local ox, oy = Feel.offset()
    love.graphics.push()
    love.graphics.translate(math.floor(ox + 0.5), math.floor(oy + 0.5))
    self:drawWorld()
    love.graphics.pop()

    local missing = 0
    if self.player.health < self.player.maxHealth * 0.3 then
        missing = 1 - (self.player.health / (self.player.maxHealth * 0.3))
    end
    Visuals.grade()
    Visuals.vignette(math.max(0, missing), self.time or 0)
    Feel.drawFlash()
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

    if self.levelUpActive then
        if key == "1" or key == "kp1" then
            self:applyLevelChoice(1)
        elseif key == "2" or key == "kp2" then
            self:applyLevelChoice(2)
        elseif key == "3" or key == "kp3" then
            self:applyLevelChoice(3)
        end
        return
    end

    if key == "r" then
        self:reloadWeapon()
    elseif key == "g" then
        self:throwGrenade()
    elseif key == "q" then
        self:equipPending()
    elseif key == "escape" then
        self:returnToHQ(false)
    end
end

function GameScene:mousepressed(x, y, button)
    if self.dead or self.levelUpActive then
        return
    end
    if button == 1 then
        self.fireBuffer = FIRE_BUFFER
        self:tryShoot()
    end
end

function GameScene:returnToHQ(wasDeath)
    if wasDeath then
        Game.wave = 1
        local shopHealth = PlayerStats.getMaxHealth(100)
        Game.player = {
            health = shopHealth,
            maxHealth = shopHealth,
            weapon = self.player.weapon
        }
    else
        Game.bestWave = math.max(Game.bestWave or 1, self.wave)
        Game.player = {
            health = math.max(1, self.player.health),
            maxHealth = self.player.maxHealth,
            weapon = self.player.weapon,
            bonusDamage = self.player.bonusDamage or 0,
            bonusFireRate = self.player.bonusFireRate or 0,
            bonusSpeed = self.player.bonusSpeed or 0,
            bonusSpread = self.player.bonusSpread or 1,
            bonusHealth = self.player.bonusHealth or 0,
            bonusGrenades = self.player.bonusGrenades or 0
        }
    end

    Game.equippedWeapon = table.copy(self.player.weapon)

    Save.save()
    Game.world = bump.newWorld(64)
    SceneManager.switch(HQScene)
end

-- Register scene
SceneManager.add("game", GameScene)
