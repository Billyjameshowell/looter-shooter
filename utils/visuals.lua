-- Shared painting: palette, panels, lights, and the three backdrops.

local Fonts = require("utils.fonts")

local Visuals = {
    arena = nil,
    hideout = nil,
    armory = nil,
    gradeMesh = nil
}

function Visuals.rgb(color)
    if not color then
        return 1, 1, 1
    end

    local r, g, b = color[1] or 1, color[2] or 1, color[3] or 1
    if r > 1 or g > 1 or b > 1 then
        r, g, b = r / 255, g / 255, b / 255
    end
    return r, g, b
end

function Visuals.rgba(color, alpha)
    local r, g, b = Visuals.rgb(color)
    local a = alpha
    if a == nil and color then
        a = color[4]
    end
    if a == nil then
        a = 1
    elseif a > 1 then
        a = a / 255
    end
    return r, g, b, a
end

function Visuals.color(color, alpha)
    local r, g, b, a = Visuals.rgba(color, alpha)
    love.graphics.setColor(r, g, b, a)
end

function Visuals.rarity(name)
    return Colors[name] or Colors.common or {200, 200, 200}
end

function Visuals.comma(value)
    local text = tostring(math.floor(value or 0))
    local formatted = text:reverse():gsub("(%d%d%d)", "%1,"):reverse()
    return formatted:gsub("^,", "")
end

function Visuals.flicker(time, speed, amount)
    local wave = 0.5 + 0.5 * math.sin(time * speed)
    return 1 - amount + amount * wave
end

local function rng(seed)
    local state = seed % 2147483647
    if state <= 0 then
        state = state + 2147483646
    end
    return function()
        state = (1103515245 * state + 12345) % 2147483648
        return state / 2147483648
    end
end

local function paintInto(canvas, drawFn)
    local previous = love.graphics.getCanvas()
    love.graphics.push()
    love.graphics.origin()
    love.graphics.setCanvas({canvas, stencil = false})
    love.graphics.clear(0, 0, 0, 1)
    love.graphics.setBlendMode("alpha")
    drawFn()
    love.graphics.setCanvas(previous)
    love.graphics.pop()
    canvas:setFilter("nearest", "nearest")
end

function Visuals.text(text, x, y, color, width, align)
    love.graphics.setColor(0, 0, 0, 0.88)
    if width then
        love.graphics.printf(text, x + 1, y + 1, width, align or "left")
        Visuals.color(color)
        love.graphics.printf(text, x, y, width, align or "left")
    else
        love.graphics.print(text, x + 1, y + 1)
        Visuals.color(color)
        love.graphics.print(text, x, y)
    end
end

function Visuals.panel(x, y, w, h, accent)
    love.graphics.setColor(0, 0, 0, 0.42)
    love.graphics.rectangle("fill", x + 3, y + 4, w, h, 3, 3)
    love.graphics.setColor(0.09, 0.075, 0.06, 0.94)
    love.graphics.rectangle("fill", x, y, w, h, 3, 3)
    love.graphics.setColor(1, 0.86, 0.6, 0.08)
    love.graphics.rectangle("fill", x + 2, y + 2, w - 4, 8, 2, 2)
    love.graphics.setColor(0.83, 0.62, 0.28, 0.95)
    love.graphics.setLineWidth(1)
    love.graphics.rectangle("line", x + 0.5, y + 0.5, w - 1, h - 1, 3, 3)
    if accent then
        Visuals.color(accent)
        love.graphics.rectangle("fill", x + 1, y + 6, 3, h - 12)
    end
end

function Visuals.bar(x, y, w, h, frac, fill, ghost)
    frac = math.max(0, math.min(1, frac or 0))
    ghost = math.max(frac, math.min(1, ghost or frac))
    love.graphics.setColor(0, 0, 0, 0.65)
    love.graphics.rectangle("fill", x, y, w, h, 2, 2)
    if ghost > frac + 0.01 then
        love.graphics.setColor(0.95, 0.82, 0.62, 0.55)
        love.graphics.rectangle("fill", x, y, math.max(2, w * ghost), h, 2, 2)
    end
    if frac > 0 then
        local width = math.max(2, w * frac)
        Visuals.color(fill)
        love.graphics.rectangle("fill", x, y, width, h, 2, 2)
        love.graphics.setColor(1, 1, 1, 0.28)
        love.graphics.rectangle("fill", x + 1, y + 1, math.max(1, width - 2), math.max(1, math.floor(h * 0.42)))
    end
    love.graphics.setColor(0, 0, 0, 0.65)
    love.graphics.rectangle("line", x + 0.5, y + 0.5, w - 1, h - 1, 2, 2)
end

function Visuals.glow(x, y, radius, color, alpha)
    local r, g, b = Visuals.rgb(color)
    alpha = alpha or 0.45
    love.graphics.setBlendMode("add")
    love.graphics.setColor(r, g, b, alpha * 0.12)
    love.graphics.circle("fill", x, y, radius)
    love.graphics.setColor(r, g, b, alpha * 0.22)
    love.graphics.circle("fill", x, y, radius * 0.55)
    love.graphics.setColor(1, 0.96, 0.85, alpha * 0.35)
    love.graphics.circle("fill", x, y, radius * 0.16)
    love.graphics.setBlendMode("alpha")
end

function Visuals.dim()
    love.graphics.setColor(0.02, 0.015, 0.02, 0.72)
    love.graphics.rectangle("fill", 0, 0, 800, 600)
end

function Visuals.sign(cx, y, label, hot)
    love.graphics.setFont(Fonts.get(8))
    local width = Fonts.get(8):getWidth(label) + 14
    local x = math.floor(cx - width / 2)
    y = math.floor(y)
    love.graphics.setColor(0.18, 0.09, 0.05, 0.95)
    love.graphics.rectangle("fill", x, y, width, 14, 2, 2)
    if hot then
        love.graphics.setColor(1, 0.86, 0.4, 1)
    else
        love.graphics.setColor(0.72, 0.5, 0.22, 1)
    end
    love.graphics.rectangle("line", x + 0.5, y + 0.5, width - 1, 13, 2, 2)
    Visuals.text(label, x, y + 3, hot and {1, 0.95, 0.8} or {0.96, 0.9, 0.78}, width, "center")
end

function Visuals.crosshair(x, y, color)
    local gap, arm = 4, 7
    local function ticks(dx, dy, cr, cg, cb, a)
        love.graphics.setColor(cr, cg, cb, a)
        love.graphics.rectangle("fill", x + gap + dx, y - 1 + dy, arm, 2)
        love.graphics.rectangle("fill", x - gap - arm + dx, y - 1 + dy, arm, 2)
        love.graphics.rectangle("fill", x - 1 + dx, y + gap + dy, 2, arm)
        love.graphics.rectangle("fill", x - 1 + dx, y - gap - arm + dy, 2, arm)
        love.graphics.rectangle("fill", x - 1 + dx, y - 1 + dy, 3, 3)
    end
    ticks(1, 1, 0, 0, 0, 0.85)
    local r, g, b = Visuals.rgb(color or {1, 0.95, 0.85})
    ticks(0, 0, r, g, b, 1)
end

function Visuals.vignette(danger, time)
    danger = danger or 0
    for i = 0, 28 do
        local fade = (1 - i / 28) ^ 1.6
        love.graphics.setColor(0, 0, 0, fade * 0.018)
        love.graphics.rectangle("fill", 0, i, 800, 1)
        love.graphics.rectangle("fill", 0, 599 - i, 800, 1)
        love.graphics.rectangle("fill", i, 0, 1, 600)
        love.graphics.rectangle("fill", 799 - i, 0, 1, 600)
    end

    if danger > 0.02 then
        local pulse = 0.65 + 0.35 * math.sin((time or 0) * 7)
        love.graphics.setColor(0.55, 0.02, 0.02, danger * 0.28 * pulse)
        love.graphics.rectangle("fill", 0, 0, 800, 36)
        love.graphics.rectangle("fill", 0, 564, 800, 36)
        love.graphics.rectangle("fill", 0, 0, 28, 600)
        love.graphics.rectangle("fill", 772, 0, 28, 600)
    end
end

function Visuals.grade()
    if not Visuals.gradeMesh then
        Visuals.gradeMesh = love.graphics.newMesh({
            {400, 300, 0, 0, 1.0, 0.97, 0.9, 1},
            {0, 0, 0, 0, 0.62, 0.7, 0.82, 1},
            {800, 0, 0, 0, 0.62, 0.7, 0.82, 1},
            {800, 600, 0, 0, 0.78, 0.62, 0.46, 1},
            {0, 600, 0, 0, 0.78, 0.62, 0.46, 1},
            {0, 0, 0, 0, 0.62, 0.7, 0.82, 1}
        }, "fan", "static")
    end

    love.graphics.setBlendMode("multiply", "premultiplied")
    love.graphics.setColor(1, 1, 1, 1)
    love.graphics.draw(Visuals.gradeMesh)
    love.graphics.setBlendMode("alpha")
end

local function bricks(random, x, y, w, h)
    local brickW, brickH = 18, 8
    local row = 0
    local py = y
    while py < y + h do
        local offset = (row % 2) * 9
        local px = x - brickW + offset
        while px < x + w do
            local shade = 0.28 + random() * 0.1
            love.graphics.setColor(shade + 0.08, shade * 0.48, shade * 0.32)
            love.graphics.rectangle("fill", px + 1, py + 1, brickW - 2, brickH - 2)
            px = px + brickW
        end
        py = py + brickH
        row = row + 1
    end
end

function Visuals.hideoutCanvas()
    if Visuals.hideout then
        return Visuals.hideout
    end

    local canvas = love.graphics.newCanvas(800, 600)
    paintInto(canvas, function()
        local random = rng(771)
        for y = 0, 600, 12 do
            local shade = 0.30 + random() * 0.08
            love.graphics.setColor(shade + 0.1, shade * 0.62, shade * 0.32)
            love.graphics.rectangle("fill", 0, y, 800, 11)
            love.graphics.setColor(0, 0, 0, 0.18)
            love.graphics.rectangle("fill", 0, y + 11, 800, 1)
            local seam = math.floor(random() * 700) + 20
            love.graphics.setColor(0, 0, 0, 0.16)
            love.graphics.rectangle("fill", seam, y, 1, 11)
        end

        bricks(random, 0, 0, 800, 62)
        bricks(random, 0, 0, 16, 600)
        bricks(random, 784, 0, 16, 600)
        love.graphics.setColor(0.08, 0.05, 0.04, 0.45)
        love.graphics.rectangle("fill", 0, 62, 800, 10)

        love.graphics.setColor(0.42, 0.1, 0.1, 0.92)
        love.graphics.ellipse("fill", 400, 348, 128, 52)
        love.graphics.setColor(0.72, 0.52, 0.2, 0.95)
        love.graphics.setLineWidth(3)
        love.graphics.ellipse("line", 400, 348, 128, 52)
        love.graphics.setLineWidth(1)
        love.graphics.setColor(0.55, 0.36, 0.14, 0.9)
        love.graphics.ellipse("line", 400, 348, 108, 36)

        love.graphics.setColor(0.22, 0.12, 0.06, 0.35)
        love.graphics.ellipse("fill", 168, 250, 70, 28)
        love.graphics.ellipse("fill", 660, 250, 78, 30)
    end)

    Visuals.hideout = canvas
    return canvas
end

function Visuals.arenaCanvas()
    if Visuals.arena then
        return Visuals.arena
    end

    local canvas = love.graphics.newCanvas(800, 600)
    paintInto(canvas, function()
        local random = rng(42017)
        local tile = 32
        for y = 0, 599, tile do
            for x = 0, 799, tile do
                local n = random()
                local shade = 0.105 + n * 0.05
                love.graphics.setColor(shade + 0.025, shade, shade - 0.012)
                love.graphics.rectangle("fill", x, y, tile, tile)
                love.graphics.setColor(1, 0.9, 0.7, 0.045)
                love.graphics.rectangle("fill", x, y, tile, 1)
                love.graphics.rectangle("fill", x, y, 1, tile)
                love.graphics.setColor(0, 0, 0, 0.32)
                love.graphics.rectangle("fill", x, y + tile - 1, tile, 1)
                love.graphics.rectangle("fill", x + tile - 1, y, 1, tile)
                if n > 0.9 then
                    love.graphics.setColor(0.04, 0.03, 0.025, 0.7)
                    love.graphics.ellipse("fill", x + 8 + random() * 14, y + 8 + random() * 12, 7 + random() * 6, 4 + random() * 3)
                elseif n < 0.07 then
                    love.graphics.setColor(0.02, 0.015, 0.012, 0.9)
                    local x0 = x + 6 + random() * 10
                    local y0 = y + 4
                    love.graphics.line(x0, y0, x0 + 7, y0 + 12, x0 + 2, y0 + 24)
                end
            end
        end

        love.graphics.setColor(0.16, 0.11, 0.07, 0.4)
        love.graphics.circle("fill", 400, 300, 100)
        love.graphics.setColor(0.78, 0.55, 0.22, 0.55)
        love.graphics.setLineWidth(2)
        love.graphics.circle("line", 400, 300, 104)
        love.graphics.setColor(0.78, 0.55, 0.22, 0.22)
        love.graphics.circle("line", 400, 300, 78)
        love.graphics.setLineWidth(1)

        local wall = 16
        love.graphics.setColor(0.045, 0.04, 0.048)
        love.graphics.rectangle("fill", 0, 0, 800, wall)
        love.graphics.rectangle("fill", 0, 600 - wall, 800, wall)
        love.graphics.rectangle("fill", 0, 0, wall, 600)
        love.graphics.rectangle("fill", 800 - wall, 0, wall, 600)
        love.graphics.setColor(0.42, 0.38, 0.34, 0.55)
        love.graphics.rectangle("fill", wall, wall, 800 - wall * 2, 2)
        love.graphics.rectangle("fill", wall, wall, 2, 600 - wall * 2)
        love.graphics.setColor(0, 0, 0, 0.5)
        love.graphics.rectangle("fill", wall, 600 - wall - 3, 800 - wall * 2, 3)

        love.graphics.setColor(0.3, 0.27, 0.24)
        for x = 30, 770, 34 do
            love.graphics.circle("fill", x, 8, 2)
            love.graphics.circle("fill", x, 592, 2)
            love.graphics.setColor(0.55, 0.5, 0.42, 0.7)
            love.graphics.circle("fill", x - 0.6, 7.3, 0.8)
            love.graphics.setColor(0.3, 0.27, 0.24)
        end

        for i = 0, 18 do
            local x = 18 + i * 42
            if i % 2 == 0 then
                love.graphics.setColor(0.78, 0.55, 0.12, 0.7)
            else
                love.graphics.setColor(0.08, 0.06, 0.04, 0.35)
            end
            love.graphics.polygon("fill", x, 600 - wall - 1, x + 20, 600 - wall - 1, x + 30, 600 - wall - 11, x + 10, 600 - wall - 11)
        end

        local lamps = {{46, 36}, {754, 36}, {46, 564}, {754, 564}}
        for _, lamp in ipairs(lamps) do
            love.graphics.setColor(0.1, 0.09, 0.08)
            love.graphics.rectangle("fill", lamp[1] - 8, lamp[2] - 5, 16, 10, 2, 2)
            love.graphics.setColor(1, 0.78, 0.35)
            love.graphics.rectangle("fill", lamp[1] - 3, lamp[2] - 2, 6, 4)
        end
    end)

    Visuals.arena = canvas
    return canvas
end

function Visuals.armoryCanvas()
    if Visuals.armory then
        return Visuals.armory
    end

    local canvas = love.graphics.newCanvas(800, 600)
    paintInto(canvas, function()
        local random = rng(99)
        love.graphics.setColor(0.07, 0.075, 0.09)
        love.graphics.rectangle("fill", 0, 0, 800, 600)
        for x = 24, 760, 92 do
            love.graphics.setColor(0.11, 0.12, 0.15)
            love.graphics.rectangle("fill", x, 58, 70, 250, 2, 2)
            love.graphics.setColor(0.2, 0.18, 0.14, 0.8)
            love.graphics.rectangle("fill", x + 6, 70, 58, 3)
            love.graphics.rectangle("fill", x + 6, 150, 58, 3)
            love.graphics.rectangle("fill", x + 6, 230, 58, 3)
            for peg = 0, 2 do
                love.graphics.setColor(0.28, 0.24, 0.18)
                love.graphics.rectangle("fill", x + 16 + peg * 16, 78, 3, 18)
            end
        end
        love.graphics.setColor(0.05, 0.05, 0.06, 0.55)
        love.graphics.rectangle("fill", 0, 0, 800, 52)
        love.graphics.setColor(0.7, 0.52, 0.24, 0.8)
        love.graphics.rectangle("fill", 0, 52, 800, 2)
        for i = 1, 40 do
            love.graphics.setColor(1, 0.9, 0.6, 0.015 + random() * 0.03)
            love.graphics.rectangle("fill", random() * 800, 60 + random() * 500, 1, 1)
        end
    end)

    Visuals.armory = canvas
    return canvas
end

function Visuals.drawBackdrop(canvas)
    love.graphics.setColor(1, 1, 1, 1)
    love.graphics.draw(canvas, 0, 0)
end

return Visuals
