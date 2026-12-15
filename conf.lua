-- LooterShooter Configuration
function love.conf(t)
    t.title = "LooterShooter"
    t.version = "11.0"
    t.console = true
    t.window.width = 1600
    t.window.height = 1200
    t.window.resizable = false
    t.window.vsync = 1
    t.window.msaa = 0
    t.window.highdpi = false
    t.window.usedpiscale = false
    t.modules.audio = true
    t.modules.event = true
    t.modules.graphics = true
    t.modules.image = true
    t.modules.joystick = true
    t.modules.keyboard = true
    t.modules.math = true
    t.modules.mouse = true
    t.modules.physics = false
    t.modules.sound = true
    t.modules.system = true
    t.modules.timer = true
    t.modules.touch = false
    t.modules.video = false
    t.modules.thread = true
end
