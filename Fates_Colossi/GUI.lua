local GUI = {}
local twoTickEnabled = false
local surgeDiveEnabled = false
GUI.EnhancedExcaliburEnabled = true
GUI.FoodEnabled = true
local excalManuallyDisabled, foodManuallyDisabled = false, false

local pressed = {
    start = false,
    pause = false,
    resume = false,
    stop = false,
    exit = false,
}

local function NumberText(value)
    local number = tonumber(value)
    if not number then return "—" end
    local integer = math.floor(number + 0.5)
    local text = tostring(math.abs(integer)):reverse():gsub("(%d%d%d)", "%1."):reverse():gsub("^%.", "")
    if integer < 0 then text = "-" .. text end
    return text
end

local function DurationText(seconds)
    local value = tonumber(seconds)
    if not value or value < 0 then return "—" end
    value = math.floor(value)
    local hours = math.floor(value / 3600)
    local minutes = math.floor((value % 3600) / 60)
    if hours >= 24 then
        local days = math.floor(hours / 24)
        local remainingHours = hours % 24
        return string.format("%d D %d H", days, remainingHours)
    end
    if hours > 0 then return string.format("%d h %02d min", hours, minutes) end
    return string.format("%d min", minutes)
end

local function Metric(label, value)
    ImGui.Text(label)
    ImGui.SameLine(190)
    ImGui.Text(tostring(value))
end

function GUI.Draw(state, stats)
    stats = type(stats) == "table" and stats or {}
    state = tostring(state or "Stopped")

    ImGui.SetNextWindowSize(390, 490, ImGuiCond.Always)
    ImGui.PushStyleColor(ImGuiCol.WindowBg, 0.075, 0.070, 0.145, 0.98)
    ImGui.PushStyleColor(ImGuiCol.TitleBg, 0.13, 0.12, 0.26, 1.00)
    ImGui.PushStyleColor(ImGuiCol.TitleBgActive, 0.25, 0.20, 0.48, 1.00)
    ImGui.PushStyleColor(ImGuiCol.Border, 0.25, 0.23, 0.48, 1.00)
    ImGui.PushStyleColor(ImGuiCol.Separator, 0.38, 0.33, 0.68, 0.75)
    ImGui.PushStyleColor(ImGuiCol.FrameBg, 0.16, 0.15, 0.30, 1.00)
    ImGui.PushStyleColor(ImGuiCol.FrameBgHovered, 0.24, 0.22, 0.43, 1.00)
    ImGui.PushStyleColor(ImGuiCol.FrameBgActive, 0.30, 0.26, 0.55, 1.00)
    ImGui.PushStyleColor(ImGuiCol.Button, 0.27, 0.23, 0.52, 1.00)
    ImGui.PushStyleColor(ImGuiCol.ButtonHovered, 0.38, 0.32, 0.69, 1.00)
    ImGui.PushStyleColor(ImGuiCol.ButtonActive, 0.20, 0.35, 0.66, 1.00)
    ImGui.PushStyleColor(ImGuiCol.Text, 0.88, 0.87, 1.00, 1.00)
    ImGui.PushStyleColor(ImGuiCol.PlotHistogram, 0.42, 0.32, 0.82, 1.00)
    ImGui.PushStyleColor(ImGuiCol.CheckMark, 0.95, 0.88, 1.00, 1.00)

    local visible = ImGui.Begin("Fates of the Colossi", ImGuiWindowFlags.NoResize)
    if visible then
        ImGui.Text("Fates of the Colossi")
        ImGui.Separator()
        ImGui.Spacing()
        ImGui.Text("Status: " .. state)
        ImGui.Spacing()

        ImGui.Text("Divination")
        ImGui.Separator()
        ImGui.Spacing()
        Metric("Level", NumberText(stats.level))
        Metric("XP", NumberText(stats.xp))
        Metric("XP per hour", stats.xpPerHour and (NumberText(stats.xpPerHour) .. " XP") or "—")
        Metric("Time to next level", tonumber(stats.virtualLevel) and stats.virtualLevel >= 120
            and "Max virtual level" or DurationText(stats.timeToLevelSeconds))
        ImGui.Text(tonumber(stats.level) and stats.level >= 99
            and "Progress to next virtual level" or "Progress to next level")
        local percent = tonumber(stats.progressPercent)
        if percent then
            percent = math.max(0, math.min(100, percent))
            ImGui.ProgressBar(percent / 100, -1, 20, string.format("%.1f%%", percent))
        else
            ImGui.ProgressBar(0, -1, 20, "—")
        end

        ImGui.Separator()
        ImGui.Spacing()
        ImGui.Text("Memory stone")
        ImGui.SameLine(190)
        local changed, value = ImGui.Checkbox("2-tick harvest", twoTickEnabled)
        if changed then twoTickEnabled = value end
        ImGui.Text("Travel")
        ImGui.SameLine(190)
        local travelChanged, travelValue = ImGui.Checkbox("Surge / Dive", surgeDiveEnabled)
        if travelChanged then surgeDiveEnabled = travelValue end
        ImGui.Text("Charge")
        local stonePercent=tonumber(stats.stoneChargePercent)
        if stonePercent then
            stonePercent=math.max(0,math.min(100,stonePercent))
            ImGui.ProgressBar(stonePercent/100,-1,16,string.format("%.0f%%",stonePercent))
        else
            ImGui.ProgressBar(0,-1,16,"—")
        end
        Metric("Locate", stats.stoneLocate or "—")

        ImGui.Spacing()
        ImGui.Text("Healing")
        ImGui.Separator()
        ImGui.Spacing()
        local hpValue, hpMax, hpPercent = tonumber(stats.hp), tonumber(stats.hpMax), tonumber(stats.hpPercent)
        local hpText = (hpValue and hpMax and hpMax > 0)
            and string.format("%s / %s (%s%%)", NumberText(hpValue), NumberText(hpMax), tostring(math.floor((hpPercent or hpValue*100/hpMax)+0.5)))
            or "—"
        Metric("Health", hpText)
        local hasEnhancedExcalibur = stats.hasEnhancedExcalibur == true
        local hasFoodNow = stats.hasFood == true
        if not hasEnhancedExcalibur then
            GUI.EnhancedExcaliburEnabled = false
            excalManuallyDisabled = false
        elseif not excalManuallyDisabled then
            GUI.EnhancedExcaliburEnabled = true
        end
        if not hasFoodNow then
            GUI.FoodEnabled = false
            foodManuallyDisabled = false
        elseif not foodManuallyDisabled then
            GUI.FoodEnabled = true
        end
        local excalToggle = hasEnhancedExcalibur and GUI.EnhancedExcaliburEnabled
        ImGui.Text(hasEnhancedExcalibur and "Enhanced Excalibur" or "Enhanced Excalibur (not found)")
        ImGui.SameLine(330)
        ImGui.PushStyleColor(ImGuiCol.Text, 0.075, 0.070, 0.145, 0.98)
        local excalChanged, excalValue = ImGui.Checkbox((excalToggle and "On" or "Off").."##useEnhancedExcalibur", excalToggle)
        ImGui.PopStyleColor()
        if excalChanged and hasEnhancedExcalibur then
            GUI.EnhancedExcaliburEnabled = excalValue
            excalManuallyDisabled = not excalValue
        end
        local foodToggle = hasFoodNow and GUI.FoodEnabled
        ImGui.Text(hasFoodNow and "Food" or "Food (not found)")
        ImGui.SameLine(330)
        ImGui.PushStyleColor(ImGuiCol.Text, 0.075, 0.070, 0.145, 0.98)
        local foodChanged, foodValue = ImGui.Checkbox((foodToggle and "On" or "Off").."##useFood", foodToggle)
        ImGui.PopStyleColor()
        if foodChanged and hasFoodNow then
            GUI.FoodEnabled = foodValue
            foodManuallyDisabled = not foodValue
        end

        ImGui.Spacing()
        ImGui.Spacing()
        ImGui.Text("Activity")
        ImGui.Separator()
        ImGui.Spacing()
        Metric("Complete runs", NumberText(stats.completedRuns))
        Metric("Runs per hour", stats.runsPerHour and string.format("%.1f", stats.runsPerHour) or "—")

        ImGui.Spacing()
        ImGui.Separator()
        ImGui.Spacing()
        pcall(function() ImGui.SetCursorPosY(420) end)
        local buttonWidth, buttonHeight, gap = 112, 36, 8
        local rowWidth = buttonWidth * 2 + gap
        -- This window is fixed at 390 px wide. Use that fixed width because
        -- GetWindowWidth() reports 0 in this client binding during Draw().
        local windowWidth = 390
        ImGui.SetCursorPosX((windowWidth - rowWidth) / 2)

        if state == "Stopped" or state == "Ready" then
            if ImGui.Button("Start", buttonWidth, buttonHeight) then pressed.start = true end
            ImGui.SameLine()
            if ImGui.Button("Exit", buttonWidth, buttonHeight) then pressed.exit = true end
        else
            if state == "Paused" then
                if ImGui.Button("Resume", buttonWidth, buttonHeight) then pressed.resume = true end
            else
                if ImGui.Button("Pause", buttonWidth, buttonHeight) then pressed.pause = true end
            end
            ImGui.SameLine()
            if ImGui.Button("Stop", buttonWidth, buttonHeight) then pressed.stop = true end
        end
    end
    ImGui.End()
    ImGui.PopStyleColor(14)
end

local function Consume(name)
    local value = pressed[name]
    pressed[name] = false
    return value
end

function GUI.StartPressed() return Consume("start") end
function GUI.PausePressed() return Consume("pause") end
function GUI.ResumePressed() return Consume("resume") end
function GUI.StopPressed() return Consume("stop") end
function GUI.ExitPressed() return Consume("exit") end
function GUI.TwoTickEnabled() return twoTickEnabled end
function GUI.SurgeDiveEnabled() return surgeDiveEnabled end
return GUI
