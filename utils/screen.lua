-- Presents the 800x600 world on a crisp 2x pixel canvas.

local Screen = {
    width = 800,
    height = 600,
    scale = 2,
    canvas = nil
}

function Screen.init()
    love.window.setMode(Screen.width * Screen.scale, Screen.height * Screen.scale, {
        resizable = false,
        vsync = 1,
        minwidth = Screen.width,
        minheight = Screen.height,
        highdpi = false,
        usedpiscale = false,
        msaa = 0
    })
    love.graphics.setDefaultFilter("nearest", "nearest")
    love.graphics.setLineStyle("rough")
    Screen.canvas = love.graphics.newCanvas(Screen.width * Screen.scale, Screen.height * Screen.scale)
    Screen.canvas:setFilter("nearest", "nearest")
end

function Screen.begin()
    love.graphics.setCanvas(Screen.canvas)
    love.graphics.clear(0.04, 0.03, 0.03, 1)
    love.graphics.push()
    love.graphics.scale(Screen.scale, Screen.scale)
    love.graphics.setBlendMode("alpha")
    love.graphics.setLineStyle("rough")
end

function Screen.present()
    love.graphics.pop()
    love.graphics.setCanvas()
    love.graphics.setColor(1, 1, 1, 1)
    love.graphics.setBlendMode("alpha", "premultiplied")
    love.graphics.draw(Screen.canvas, 0, 0)
    love.graphics.setBlendMode("alpha")
end

function Screen.mouse()
    local x, y = love.mouse.getPosition()
    return x / Screen.scale, y / Screen.scale
end

return Screen
