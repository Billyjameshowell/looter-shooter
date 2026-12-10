-- Sprite loading and drawing helpers for approved art assets.

local Sprites = {
    loaded = false,
    images = {},
    explosionFrames = {},
    chests = {}
}

local DIRECTIONS = {
    "right",
    "down_right",
    "down",
    "down_left",
    "left",
    "up_left",
    "up",
    "up_right"
}

local function loadImage(path)
    if love.filesystem.getInfo(path) then
        return love.graphics.newImage(path)
    end

    print("Missing sprite: " .. path)
    return nil
end

function Sprites.load()
    if Sprites.loaded then
        return
    end

    Sprites.images.hero = {}
    for _, direction in ipairs(DIRECTIONS) do
        Sprites.images.hero[direction] = loadImage("assets/sprites/hero/" .. direction .. ".png")
    end
    Sprites.images.hero.default = loadImage("assets/sprites/hero/default.png")

    Sprites.images.enemies = {
        melee = loadImage("assets/sprites/enemies/enemy_melee.png"),
        ranged = loadImage("assets/sprites/enemies/enemy_ranged.png"),
        boss = loadImage("assets/sprites/enemies/enemy_boss.png")
    }

    Sprites.images.npcs = {
        joe = loadImage("assets/sprites/npcs/joe.png"),
        dealer = loadImage("assets/sprites/npcs/dealer.png")
    }

    Sprites.images.fx = {
        bullet = loadImage("assets/sprites/fx/bullet.png"),
        spark = loadImage("assets/sprites/fx/spark.png"),
        splatter_green = loadImage("assets/sprites/fx/splatter_green.png"),
        splatter_red = loadImage("assets/sprites/fx/splatter_red.png"),
        grenade = loadImage("assets/sprites/fx/grenade.png")
    }

    Sprites.explosionFrames = {
        loadImage("assets/sprites/fx/explosion_1.png"),
        loadImage("assets/sprites/fx/explosion_2.png"),
        loadImage("assets/sprites/fx/explosion_3.png"),
        loadImage("assets/sprites/fx/explosion_4.png")
    }

    Sprites.chests = {
        common = loadImage("assets/sprites/fx/chest_common.png"),
        rare = loadImage("assets/sprites/fx/chest_rare.png"),
        epic = loadImage("assets/sprites/fx/chest_epic.png"),
        legendary = loadImage("assets/sprites/fx/chest_legendary.png"),
        grail = loadImage("assets/sprites/fx/chest_grail.png")
    }

    for _, image in pairs(Sprites.images.fx) do
        if image then
            image:setFilter("nearest", "nearest")
        end
    end

    for _, image in pairs(Sprites.images.hero) do
        if image then
            image:setFilter("nearest", "nearest")
        end
    end

    for _, image in pairs(Sprites.images.enemies) do
        if image then
            image:setFilter("nearest", "nearest")
        end
    end

    for _, image in pairs(Sprites.images.npcs) do
        if image then
            image:setFilter("nearest", "nearest")
        end
    end

    for _, image in ipairs(Sprites.explosionFrames) do
        if image then
            image:setFilter("nearest", "nearest")
        end
    end

    for _, image in pairs(Sprites.chests) do
        if image then
            image:setFilter("nearest", "nearest")
        end
    end

    Sprites.loaded = true
end

function Sprites.angleToDirection(angle)
    local index = math.floor((angle + math.pi / 8) / (math.pi / 4)) % 8
    return DIRECTIONS[index + 1]
end

function Sprites.getHeroFrame(angle)
    local direction = Sprites.angleToDirection(angle)
    return Sprites.images.hero[direction] or Sprites.images.hero.default
end

function Sprites.getEnemyImage(enemy)
    if enemy.boss then
        return Sprites.images.enemies.boss
    end

    if enemy.type == "ranged" then
        return Sprites.images.enemies.ranged
    end

    return Sprites.images.enemies.melee
end

function Sprites.getChestImage(rarity)
    return Sprites.chests[rarity] or Sprites.chests.common
end

function Sprites.getExplosionFrame(timer, duration)
    if #Sprites.explosionFrames == 0 then
        return nil
    end

    local progress = 1 - (timer / duration)
    local index = math.min(#Sprites.explosionFrames, math.max(1, math.ceil(progress * #Sprites.explosionFrames)))
    return Sprites.explosionFrames[index]
end

function Sprites.drawCentered(image, x, y, targetW, targetH, sx, sy, angle, tint)
    if not image then
        return false
    end

    if type(sx) == "table" then
        tint = sx
        sx, sy, angle = 1, 1, 0
    end

    sx = sx or 1
    sy = sy or 1
    angle = angle or 0

    local iw, ih = image:getDimensions()
    local scale = math.min(targetW / iw, targetH / ih)
    if tint then
        love.graphics.setColor(tint[1], tint[2], tint[3], tint[4] or 1)
    else
        love.graphics.setColor(1, 1, 1, 1)
    end
    love.graphics.draw(image, x, y, angle, scale * sx, scale * sy, iw / 2, ih / 2)
    return true
end

function Sprites.visualHeight(image, scale)
    if not image then
        return 32
    end
    return image:getHeight() * (scale or 1)
end

function Sprites.drawActor(image, x, y, w, h, fallbackColor, opts)
    opts = opts or {}
    fallbackColor = fallbackColor or Colors.player
    local scale = opts.scale or 1
    local sx = (opts.sx or 1) * scale
    local sy = (opts.sy or 1) * scale
    local cx = x + w / 2
    local cy = y + h / 2

    if not image then
        love.graphics.setColor(fallbackColor[1] / 255, fallbackColor[2] / 255, fallbackColor[3] / 255)
        love.graphics.rectangle("fill", x, y, w * (opts.sx or 1), h * (opts.sy or 1))
        return
    end

    local iw, ih = image:getDimensions()
    local dw = iw * sx
    local dh = ih * sy
    love.graphics.setColor(0, 0, 0, 0.4)
    love.graphics.ellipse("fill", cx, cy + dh * 0.42, dw * 0.32, math.max(3, dh * 0.08))

    if opts.outline ~= false then
        love.graphics.setColor(0.03, 0.02, 0.015, 0.95)
        local outline = 1
        love.graphics.draw(image, cx - outline, cy, 0, sx, sy, iw / 2, ih / 2)
        love.graphics.draw(image, cx + outline, cy, 0, sx, sy, iw / 2, ih / 2)
        love.graphics.draw(image, cx, cy - outline, 0, sx, sy, iw / 2, ih / 2)
        love.graphics.draw(image, cx, cy + outline, 0, sx, sy, iw / 2, ih / 2)
    end

    local tint = opts.tint
    if tint then
        love.graphics.setColor(tint[1], tint[2], tint[3], tint[4] or 1)
    else
        love.graphics.setColor(1, 1, 1, 1)
    end
    love.graphics.draw(image, cx, cy, 0, sx, sy, iw / 2, ih / 2)
end

function Sprites.drawHero(x, y, w, h, angle, sx, sy)
    local tint = nil
    if type(sx) == "table" then
        tint = sx
        sx, sy = 1, 1
    end
    Sprites.drawActor(Sprites.getHeroFrame(angle), x, y, w, h, Colors.player, {
        tint = tint,
        sx = sx or 1,
        sy = sy or 1
    })
end

function Sprites.drawEnemy(enemy, sx, sy)
    local color = enemy.boss and Colors.boss or (enemy.type == "melee" and Colors.enemyMelee or Colors.enemyRanged)
    local tint = nil
    if enemy.hitFlash and enemy.hitFlash > 0 then
        tint = {1, 0.78, 0.68, 1}
    end
    Sprites.drawActor(Sprites.getEnemyImage(enemy), enemy.x, enemy.y, enemy.w, enemy.h, color, {
        tint = tint,
        sx = sx or 1,
        sy = sy or 1
    })
end

function Sprites.drawNpc(name, x, y, w, h)
    local image = Sprites.images.npcs[name]
    Sprites.drawActor(image, x, y, w, h, Colors.player, {outline = false, scale = 1})
end

function Sprites.drawProjectile(x, y, angle, tint)
    local image = Sprites.images.fx.bullet
    if not image then
        love.graphics.setColor(1, 0.92, 0.55)
        love.graphics.circle("fill", x, y, 3)
        return
    end

    local iw, ih = image:getDimensions()
    local scale = 20 / iw
    if tint then
        love.graphics.setColor(tint[1], tint[2], tint[3], tint[4] or 1)
    else
        love.graphics.setColor(1, 0.95, 0.75, 1)
    end
    love.graphics.draw(image, x, y, angle or 0, scale, scale * 1.4, iw * 0.72, ih / 2)
end

function Sprites.drawGrenade(x, y)
    local image = Sprites.images.fx.grenade
    if not Sprites.drawCentered(image, x, y, 16, 26) then
        love.graphics.setColor(1, 0.6, 0.2)
        love.graphics.circle("fill", x, y, 6)
    end
end

function Sprites.drawExplosion(x, y, timer, duration, radius)
    local image = Sprites.getExplosionFrame(timer, duration)
    local size = math.max(36, radius * 0.85)
    if Sprites.drawCentered(image, x, y, size, size) then
        return
    end

    love.graphics.setColor(1, 0.5, 0.2, timer / duration)
    love.graphics.circle("fill", x, y, radius * 0.35)
end

function Sprites.drawLootChest(x, y, rarity, bobY)
    local image = Sprites.getChestImage(rarity)
    if not Sprites.drawCentered(image, x, bobY or y, 36, 34) then
        local color = Colors[rarity] or Colors.common
        love.graphics.setColor(color[1] / 255, color[2] / 255, color[3] / 255)
        love.graphics.rectangle("fill", x - 12, (bobY or y) - 12, 24, 24)
    end
end

return Sprites
