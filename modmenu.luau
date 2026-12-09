-- VISE Mod Menu
-- Main menu and shared settings for compatible Luau scripts.
-- All native calls are executed from vise.on_tick.

local SETTINGS = {
    speedometer_enabled = true,
    speedometer_gears = true,
    speedometer_fuel = true,
    speedometer_rpm = true,
    speedometer_engine_warning = true,
}

local function load_setting(key: string, fallback: boolean): boolean
    local value = vise.storage.get("modmenu." .. key)
    if type(value) == "boolean" then
        return value
    end
    return fallback
end

local function save_setting(key: string, value: boolean)
    SETTINGS[key] = value
    vise.storage.set("modmenu." .. key, value)
end

for key, default in SETTINGS do
    SETTINGS[key] = load_setting(key, default)
end

-- Trainer state
local invincible = false
local never_wanted = false
local infinite_ammo = false
local slow_motion = false

-- Actions requested by the UI.
-- Native calls must not be made from on_menu.
local pending = {
    repair = false,
    advance_clock = false,
    teleport = false,
    boost = false,
}

local function get_player()
    local ok, ped = pcall(
        vise.native.call,
        "PLAYER::PLAYER_PED_ID",
        "->h"
    )

    if not ok or not vise.native.handle_valid(ped) then
        return nil
    end

    return ped
end

local function get_vehicle()
    local ped = get_player()
    if not ped then
        return nil
    end

    local ok, vehicle = pcall(
        vise.native.call,
        "PED::GET_VEHICLE_PED_IS_USING",
        "h,b->h",
        ped,
        false
    )

    if not ok or not vise.native.handle_valid(vehicle) then
        return nil
    end

    return vehicle
end

local function toggle_invincibility()
    local ped = get_player()
    if not ped then return end

    local next_state = not invincible

    local ok = pcall(
        vise.native.call,
        "ENTITY::SET_ENTITY_INVINCIBLE",
        "h,b->",
        ped,
        next_state
    )

    if ok then
        invincible = next_state
    end
end

local function toggle_never_wanted()
    local next_state = not never_wanted

    local ok = pcall(
        vise.native.call,
        "PLAYER::SET_MAX_WANTED_LEVEL",
        "i32->",
        if next_state then 0 else 6
    )

    local ped = get_player()

    if ped then
        pcall(
            vise.native.call,
            "PLAYER::SET_POLICE_IGNORE_PLAYER",
            "h,b->",
            ped,
            next_state
        )

        if next_state then
            pcall(
                vise.native.call,
                "PLAYER::SET_PLAYER_WANTED_LEVEL",
                "h,i32->",
                ped,
                0
            )
        end
    end

    if ok then
        never_wanted = next_state
    end
end

local function toggle_infinite_ammo()
    local ped = get_player()
    if not ped then return end

    local next_state = not infinite_ammo

    local ok1 = pcall(
        vise.native.call,
        "WEAPON::_SET_PED_INFINITE_AMMO_ALL",
        "h,b->",
        ped,
        next_state
    )

    local ok2 = pcall(
        vise.native.call,
        "WEAPON::_SET_PED_INFINITE_AMMO_CLIP",
        "h,b->",
        ped,
        next_state
    )

    if ok1 or ok2 then
        infinite_ammo = next_state
    end
end

local function toggle_slow_motion()
    local next_state = not slow_motion

    local ok = pcall(
        vise.native.call,
        "MISC::SET_TIME_SCALE",
        "f32->",
        if next_state then 0.3 else 1.0
    )

    if ok then
        slow_motion = next_state
    end
end

-- Native actions are processed on the tick thread.
vise.on_tick(function()
    if not vise.native.available() then
        return
    end

    if pending.repair then
        pending.repair = false

        local vehicle = get_vehicle()
        if vehicle then
            pcall(
                vise.native.call,
                "VEHICLE::SET_VEHICLE_FIXED",
                "h->",
                vehicle
            )
        end
    end

    if pending.advance_clock then
        pending.advance_clock = false

        local ok, hours = pcall(
            vise.native.call,
            "CLOCK::GET_CLOCK_HOURS",
            "->i32"
        )

        if ok then
            local ok_min, minutes = pcall(
                vise.native.call,
                "CLOCK::GET_CLOCK_MINUTES",
                "->i32"
            )

            pcall(
                vise.native.call,
                "CLOCK::SET_CLOCK_TIME",
                "i32,i32,i32,b->",
                (hours + 2) % 24,
                if ok_min then minutes else 0,
                0,
                false
            )
        end
    end

    if pending.boost then
        pending.boost = false

        local vehicle = get_vehicle()
        if vehicle then
            pcall(
                vise.native.call,
                "VEHICLE::SET_VEHICLE_FORWARD_SPEED",
                "h,f32,b->",
                vehicle,
                45.0,
                false
            )
        end
    end

    if pending.teleport then
        pending.teleport = false

        local ped = get_player()
        if ped then
            local ok, active = pcall(
                vise.native.call,
                "MAP::IS_WAYPOINT_ACTIVE",
                "->b"
            )

            if ok and active then
                local ok_wp, x, y, z = pcall(
                    vise.native.call,
                    "MAP::_GET_WAYPOINT_COORDS",
                    "->v3"
                )

                if ok_wp then
                    local vehicle = get_vehicle()
                    local target = vehicle or ped

                    pcall(
                        vise.native.call,
                        "ENTITY::SET_ENTITY_COORDS_NO_OFFSET",
                        "h,v3,b,b,b,f32->",
                        target,
                        x,
                        y,
                        if z > 1.0 then z + 1.5 else 35.0,
                        false,
                        false,
                        false,
                        0.0
                    )
                end
            end
        end
    end
end)

-- Main menu.
vise.ui.on_menu(function()
    vise.ui.window("VISE Mod Menu", function()
        vise.ui.text("PLAYER")

        local value, changed = vise.ui.checkbox(
            "Invincibility",
            invincible
        )
        if changed then
            toggle_invincibility()
        end

        value, changed = vise.ui.checkbox(
            "Never Wanted",
            never_wanted
        )
        if changed then
            toggle_never_wanted()
        end

        value, changed = vise.ui.checkbox(
            "Infinite Ammo",
            infinite_ammo
        )
        if changed then
            toggle_infinite_ammo()
        end

        value, changed = vise.ui.checkbox(
            "Slow Motion",
            slow_motion
        )
        if changed then
            toggle_slow_motion()
        end

        vise.ui.separator()
        vise.ui.text("VEHICLE")

        if vise.ui.button("Repair Vehicle") then
            pending.repair = true
        end

        if vise.ui.button("Boost Vehicle") then
            pending.boost = true
        end

        vise.ui.separator()
        vise.ui.text("WORLD")

        if vise.ui.button("Advance Clock +2 Hours") then
            pending.advance_clock = true
        end

        if vise.ui.button("Teleport to Waypoint") then
            pending.teleport = true
        end

        vise.ui.separator()
        vise.ui.text("SCRIPTS")

        local next_value, next_changed = vise.ui.checkbox(
            "Speedometer",
            SETTINGS.speedometer_enabled
        )
        if next_changed then
            save_setting("speedometer_enabled", next_value)
        end

        vise.ui.separator()
        vise.ui.text("SPEEDOMETER SETTINGS")

        local options = {
            { "Display Gears", "speedometer_gears" },
            { "Display Fuel", "speedometer_fuel" },
            { "Display RPM Bar", "speedometer_rpm" },
            { "Engine Warning", "speedometer_engine_warning" },
        }

        for _, option in options do
            local key = option[2]

            local new_value, was_changed = vise.ui.checkbox(
                option[1],
                SETTINGS[key]
            )

            if was_changed then
                save_setting(key, new_value)
            end
        end
    end, {
        x = 50,
        y = 50,
        w = 360,
        h = 500,
    })
end)

vise.log("VISE Mod Menu loaded")