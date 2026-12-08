-- Acceleration toward a wish velocity, then snappier friction when the stick is released.

local Motion = {}

local ACCEL = 1600
local FRICTION = 2200

function Motion.wishFromKeys()
    local x, y = 0, 0
    if love.keyboard.isDown("w") then y = y - 1 end
    if love.keyboard.isDown("s") then y = y + 1 end
    if love.keyboard.isDown("a") then x = x - 1 end
    if love.keyboard.isDown("d") then x = x + 1 end

    local length = math.sqrt(x * x + y * y)
    if length > 0 then
        x, y = x / length, y / length
    end

    return x, y
end

function Motion.step(body, wishX, wishY, dt, maxSpeed)
    body.vx = body.vx or 0
    body.vy = body.vy or 0

    local moving = wishX ~= 0 or wishY ~= 0
    local rate = moving and ACCEL or FRICTION
    body.vx = math.approach(body.vx, wishX * maxSpeed, rate * dt)
    body.vy = math.approach(body.vy, wishY * maxSpeed, rate * dt)

    local intendedX = body.x + body.vx * dt
    local intendedY = body.y + body.vy * dt
    local newX = math.max(0, math.min(800 - body.w, intendedX))
    local newY = math.max(0, math.min(600 - body.h, intendedY))

    if math.abs(newX - intendedX) > 0.001 then
        body.vx = 0
    end
    if math.abs(newY - intendedY) > 0.001 then
        body.vy = 0
    end

    return newX, newY
end

return Motion
