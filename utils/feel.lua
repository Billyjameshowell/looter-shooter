-- Hitstop, trauma shake, flash, and recoil punch.
-- Visual time always advances. Simulation time stops during hitstop.

local Feel = {
    trauma = 0,
    hitstopLeft = 0,
    flashColor = {1, 1, 1},
    flashLeft = 0,
    flashDuration = 0.12,
    recoil = 0,
    time = 0
}

function Feel.reset()
    Feel.trauma = 0
    Feel.hitstopLeft = 0
    Feel.flashLeft = 0
    Feel.flashDuration = 0.12
    Feel.recoil = 0
    Feel.time = 0
end

function Feel.addTrauma(amount)
    Feel.trauma = math.min(1, Feel.trauma + amount)
end

function Feel.hitstop(seconds)
    if seconds > Feel.hitstopLeft then
        Feel.hitstopLeft = seconds
    end
end

function Feel.flash(color, seconds)
    Feel.flashColor = color or {1, 0.25, 0.25}
    Feel.flashDuration = seconds or 0.12
    Feel.flashLeft = Feel.flashDuration
end

function Feel.addRecoil(amount)
    Feel.recoil = math.min(1, Feel.recoil + (amount or 0.45))
end

function Feel.update(dt)
    Feel.time = Feel.time + dt
    Feel.trauma = math.max(0, Feel.trauma - dt * 1.6)
    Feel.flashLeft = math.max(0, Feel.flashLeft - dt)
    Feel.recoil = math.max(0, Feel.recoil - dt * 5.5)

    if Feel.hitstopLeft > 0 then
        Feel.hitstopLeft = math.max(0, Feel.hitstopLeft - dt)
        return 0
    end

    return dt
end

local function noise(seed)
    local value = math.sin(seed) * 43758.5453
    return (value % 1) * 2 - 1
end

function Feel.offset()
    local power = Feel.trauma * Feel.trauma
    if power < 0.0001 then
        return 0, 0
    end

    local magnitude = power * 28
    local sample = Feel.time * 73
    return noise(sample) * magnitude, noise(sample + 17.2) * magnitude
end

function Feel.playerScale()
    local punch = Feel.recoil
    return 1 + punch * 0.28, 1 - punch * 0.2
end

function Feel.drawFlash()
    if Feel.flashLeft <= 0 or Feel.flashDuration <= 0 then
        return
    end

    local alpha = (Feel.flashLeft / Feel.flashDuration) * 0.45
    local color = Feel.flashColor
    love.graphics.setColor(color[1], color[2], color[3], alpha)
    love.graphics.rectangle("fill", 0, 0, 800, 600)
end

return Feel
