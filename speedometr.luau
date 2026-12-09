-- VISE Speedometer
-- GTA VI / VISE
--
-- Confirmed telemetry:
--   ENTITY::GET_ENTITY_SPEED
--   VEHICLE::GET_IS_VEHICLE_ENGINE_RUNNING
--   VEHICLE::GET_VEHICLE_ENGINE_HEALTH
--
-- All native calls are made from on_tick.
-- HUD callback only renders cached values.

local state = {
    enabled = true,
    show_gears = true,
    show_fuel = true,
    show_rpm = true,
    show_engine_warning = true,

    in_vehicle = false,
    speed = 0,
    engine_health = 1000,
    engine_running = false,
}

local function read_setting(key: string, fallback: boolean): boolean
    local value = vise.storage.get("modmenu." .. key)

    if type(value) == "boolean" then
        return value
    end

    return fallback
end

local function refresh_settings()
    state.enabled = read_setting("speedometer_enabled", true)
    state.show_gears = read_setting("speedometer_gears", true)
    state.show_fuel = read_setting("speedometer_fuel", true)
    state.show_rpm = read_setting("speedometer_rpm", true)
    state.show_engine_warning = read_setting(
        "speedometer_engine_warning",
        true
    )
end

local function safe_native(name: string, signature: string, ...)
    local ok, a, b, c = pcall(
        vise.native.call,
        name,
        signature,
        ...
    )

    if not ok then
        return false, nil, nil, nil
    end

    return true, a, b, c
end

vise.on_tick(function()
    refresh_settings()

    if not state.enabled or not vise.native.available() then
        state.in_vehicle = false
        return
    end

    local ok_ped, ped = safe_native(
        "PLAYER::PLAYER_PED_ID",
        "->h"
    )

    if not ok_ped or not vise.native.handle_valid(ped) then
        state.in_vehicle = false
        return
    end

    local ok_vehicle, vehicle = safe_native(
        "PED::GET_VEHICLE_PED_IS_USING",
        "h,b->h",
        ped,
        false
    )

    if not ok_vehicle or not vise.native.handle_valid(vehicle) then
        state.in_vehicle = false
        return
    end

    local ok_exists, exists = safe_native(
        "ENTITY::DOES_ENTITY_EXIST",
        "h->b",
        vehicle
    )

    if not ok_exists or not exists then
        state.in_vehicle = false
        return
    end

    state.in_vehicle = true

    -- Speed: game returns meters per second.
    local ok_speed, speed_mps = safe_native(
        "ENTITY::GET_ENTITY_SPEED",
        "h->f32",
        vehicle
    )

    if ok_speed and type(speed_mps) == "number" then
        state.speed = math.max(
            0,
            math.floor(speed_mps * 3.6 + 0.5)
        )
    end

    local ok_running, running = safe_native(
        "VEHICLE::GET_IS_VEHICLE_ENGINE_RUNNING",
        "h->b",
        vehicle
    )

    if ok_running then
        state.engine_running = running == true
    end

    local ok_health, health = safe_native(
        "VEHICLE::GET_VEHICLE_ENGINE_HEALTH",
        "h->f32",
        vehicle
    )

    if ok_health and type(health) == "number" then
        state.engine_health = health
    end
end)

-- HUD
vise.ui.on_hud(function()
    if not state.enabled or not state.in_vehicle then
        return
    end

    -- Bottom-right positioning for a 1920x1080 reference.
    local x = 1530
    local y = 875
    local w = 340
    local h = 150

    -- Background.
    vise.ui.draw_rect(
        x,
        y,
        w,
        h,
        0.035,
        0.045,
        0.065,
        0.86,
        8.0
    )

    -- Accent.
    vise.ui.draw_rect(
        x,
        y,
        4,
        h,
        0.25,
        0.78,
        0.95,
        0.95,
        2.0
    )

    -- Speed.
    vise.ui.draw_text(
        x + 20,
        y + 20,
        tostring(state.speed),
        0.98,
        0.99,
        1.0,
        1.0
    )

    vise.ui.draw_text(
        x + 120,
        y + 34,
        "KM/H",
        0.55,
        0.70,
        0.78,
        1.0
    )

    -- Engine warning is based on engine health,
    -- never on body health or petrol tank health.
    if state.show_engine_warning and state.engine_health < 1000 then
        vise.ui.draw_text(
            x + 20,
            y + 75,
            "CHECK ENGINE",
            1.0,
            0.25,
            0.20,
            1.0
        )
    end

    -- These sections are deliberately not populated
    -- until their native signatures and values are verified.
    if state.show_gears then
        vise.ui.draw_text(
            x + 20,
            y + 105,
            "GEAR: DATA UNAVAILABLE",
            0.55,
            0.60,
            0.66,
            1.0
        )
    end

    if state.show_fuel then
        vise.ui.draw_text(
            x + 175,
            y + 105,
            "FUEL: DATA UNAVAILABLE",
            0.55,
            0.60,
            0.66,
            1.0
        )
    end

    if state.show_rpm then
        vise.ui.draw_text(
            x + 20,
            y + 128,
            "RPM: DATA UNAVAILABLE",
            0.55,
            0.60,
            0.66,
            1.0
        )
    end
end)

vise.log("VISE Speedometer loaded")