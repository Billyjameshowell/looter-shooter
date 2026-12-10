-- Pixel font, cached. Silkscreen is drawn at its native sizes and
-- scaled with the world canvas so the glyphs stay crisp.

local Fonts = {
    cache = {},
    path = "assets/fonts/Silkscreen-Regular.ttf"
}

function Fonts.get(size)
    size = math.max(8, math.floor(size / 8) * 8)
    if not Fonts.cache[size] then
        local font
        if love.filesystem.getInfo(Fonts.path) then
            font = love.graphics.newFont(Fonts.path, size)
        else
            font = love.graphics.newFont(size)
        end
        font:setFilter("nearest", "nearest")
        Fonts.cache[size] = font
    end

    return Fonts.cache[size]
end

function Fonts.clear()
    Fonts.cache = {}
end

return Fonts
