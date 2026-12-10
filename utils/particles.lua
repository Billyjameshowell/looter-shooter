-- Combat particles: sparks, embers, and soft motes.

local Visuals = require("utils.visuals")

local Particles = {}

function Particles.spawnBurst(list, x, y, options)
    options = options or {}

    local count = options.count or 12
    local speed = options.speed or 120
    local life = options.life or 0.5
    local radius = options.radius or 3
    local color = options.color or {1, 0.78, 0.32}
    local kind = options.kind or "soft"
    local gravity = options.gravity or 0

    local spread = options.spread or (math.pi * 2)
    local direction = options.angle

    for _ = 1, count do
        local angle
        if direction ~= nil then
            angle = direction + (love.math.random() - 0.5) * spread
        else
            angle = love.math.random() * math.pi * 2
        end
        local velocity = speed * (0.45 + love.math.random() * 0.7)

        table.insert(list, {
            x = x,
            y = y,
            vx = math.cos(angle) * velocity,
            vy = math.sin(angle) * velocity,
            life = life * (0.7 + love.math.random() * 0.5),
            maxLife = life,
            radius = radius * (0.6 + love.math.random() * 0.8),
            color = color,
            kind = kind,
            gravity = gravity,
            drag = options.drag or 0.9,
            additive = options.additive ~= false
        })
    end
end

function Particles.update(list, dt)
    for index = #list, 1, -1 do
        local particle = list[index]
        particle.life = particle.life - dt
        particle.vy = particle.vy + (particle.gravity or 0) * dt
        particle.x = particle.x + particle.vx * dt
        particle.y = particle.y + particle.vy * dt
        local drag = particle.drag or 0.9
        particle.vx = particle.vx * drag
        particle.vy = particle.vy * drag

        if particle.life <= 0 then
            table.remove(list, index)
        end
    end
end

function Particles.draw(list)
    for _, particle in ipairs(list) do
        local alpha = math.max(0, particle.life / particle.maxLife)
        local r, g, b = Visuals.rgb(particle.color)
        local additive = particle.additive
        if additive then
            love.graphics.setBlendMode("add")
        end

        if particle.kind == "spark" then
            local speed = math.sqrt(particle.vx * particle.vx + particle.vy * particle.vy)
            local length = math.max(3, math.min(14, speed * 0.04))
            local angle = math.atan2(particle.vy, particle.vx)
            love.graphics.setColor(r, g, b, alpha)
            love.graphics.push()
            love.graphics.translate(particle.x, particle.y)
            love.graphics.rotate(angle)
            love.graphics.rectangle("fill", -length, -0.6, length, 1.4)
            love.graphics.pop()
        elseif particle.kind == "square" then
            local size = particle.radius * (0.4 + alpha)
            love.graphics.setColor(r, g, b, alpha)
            love.graphics.rectangle("fill", particle.x - size / 2, particle.y - size / 2, size, size)
        else
            love.graphics.setColor(r, g, b, alpha * 0.35)
            love.graphics.circle("fill", particle.x, particle.y, particle.radius * 2.2 * alpha)
            love.graphics.setColor(r, g, b, alpha)
            love.graphics.circle("fill", particle.x, particle.y, particle.radius * alpha)
        end

        if additive then
            love.graphics.setBlendMode("alpha")
        end
    end
end

return Particles
