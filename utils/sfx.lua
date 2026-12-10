-- Short procedural blips. No audio files required.

local Sfx = {
    ready = false,
    failed = false,
    templates = {}
}

local SAMPLE_RATE = 44100

local function clamp(value, low, high)
    return math.max(low, math.min(high, value))
end

local function makeSound(duration, sampleAt)
    local count = math.max(1, math.floor(SAMPLE_RATE * duration))
    local data = love.sound.newSoundData(count, SAMPLE_RATE, 16, 1)

    for index = 0, count - 1 do
        local t = index / SAMPLE_RATE
        local envelope = 1 - (index / count)
        envelope = envelope * envelope
        data:setSample(index, clamp(sampleAt(t, envelope), -1, 1))
    end

    return love.audio.newSource(data, "static")
end

function Sfx.load()
    if Sfx.ready or Sfx.failed then
        return Sfx.ready
    end

    if not love.sound or not love.audio then
        Sfx.failed = true
        return false
    end

    local ok, err = pcall(function()
        Sfx.templates.shoot = makeSound(0.055, function(t)
            local tone = math.sin(2 * math.pi * 540 * t)
            local noise = math.random() * 2 - 1
            return tone * 0.35 + noise * 0.28
        end)

        Sfx.templates.hit = makeSound(0.04, function(t)
            return math.sin(2 * math.pi * 920 * t) * 0.5 + (math.random() * 2 - 1) * 0.08
        end)

        Sfx.templates.kill = makeSound(0.12, function(t)
            local freq = 240 - t * 700
            return math.sin(2 * math.pi * freq * t) * 0.45 + (math.random() * 2 - 1) * 0.3
        end)

        Sfx.templates.hurt = makeSound(0.14, function(t)
            return math.sin(2 * math.pi * 130 * t) * 0.7 + (math.random() * 2 - 1) * 0.15
        end)

        Sfx.templates.reload = makeSound(0.05, function(t)
            return (math.random() * 2 - 1) * (t < 0.01 and 0.8 or 0.25) + math.sin(2 * math.pi * 1800 * t) * 0.15
        end)

        Sfx.templates.grenade = makeSound(0.22, function(t)
            local boom = (math.random() * 2 - 1) * (1 - t * 3)
            local body = math.sin(2 * math.pi * (90 - t * 200) * t)
            return boom * 0.65 + body * 0.35
        end)

        Sfx.templates.pickup = makeSound(0.1, function(t)
            return math.sin(2 * math.pi * 680 * t) * 0.45
        end)

        Sfx.templates.levelup = makeSound(0.24, function(t)
            local freq = 420 + t * 1100
            return math.sin(2 * math.pi * freq * t) * 0.4
        end)
    end)

    if not ok then
        Sfx.failed = true
        print("SFX disabled: " .. tostring(err))
        return false
    end

    Sfx.ready = true
    return true
end

function Sfx.play(name, pitch, volume)
    if not Sfx.load() then
        return
    end

    local template = Sfx.templates[name]
    if not template then
        return
    end

    local source = template:clone()
    source:setPitch((pitch or 1) * (0.94 + math.random() * 0.12))
    source:setVolume(volume or 0.5)
    source:play()
end

return Sfx
