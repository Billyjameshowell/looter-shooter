-- LooterShooter: A Love2D Looter-Shooter Game
-- By Botthew

local Save = require("utils.save")
local Sprites = require("utils.sprites")

function love.load()
  love.window.setTitle("LooterShooter")
  love.window.setMode(800, 600)
  love.graphics.setDefaultFilter("nearest", "nearest")

  -- Scenes pass 0-255 channels. New effects pass 0-1. Scale only the channels
  -- that are still in the old range so both can share one pipeline.
  local setColor = love.graphics.setColor
  local function channel(value)
    if type(value) == "number" and value > 1 then
      return value / 255
    end
    return value
  end
  function love.graphics.setColor(r, g, b, a)
    if a == nil then
      setColor(channel(r), channel(g), channel(b))
    else
      setColor(channel(r), channel(g), channel(b), channel(a))
    end
  end

  bump = require("lib.bump")
  SceneManager = require("lib.scene_manager")
  require("lib.math_utils")

  Colors = require("config.constants")
  Sprites.load()

  Game = {
    world = bump.newWorld(64),
    collectedGuns = {},
    player = nil,
    equippedWeapon = nil,
    playerUpgrades = {},
    currency = 0,
    wave = 1,
    bestWave = 1
  }

  Save.load()

  require("scenes.hq")
  require("scenes.game")
  require("scenes.vault")

  SceneManager.switch(HQScene)

  print("LooterShooter loaded!")
  print("Controls: WASD move | Hold click to shoot | R reload | G grenade | Q equip last drop")
end

function love.update(dt)
  SceneManager.update(dt)
end

function love.draw()
  SceneManager.draw()
end

function love.keypressed(key)
  SceneManager.keypressed(key)
end

function love.mousepressed(x, y, button)
  SceneManager.mousepressed(x, y, button)
end

function love.quit()
  Save.save()
end
