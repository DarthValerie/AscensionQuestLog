local addonFrame = CreateFrame("Frame")
addonFrame:RegisterEvent("ADDON_LOADED")
addonFrame:RegisterEvent("QUEST_ACCEPTED")
addonFrame:RegisterEvent("QUEST_TURNED_IN")

-- Create the Display Window
local displayFrame = CreateFrame("Frame", "AscensionQuestLogDisplay", UIParent, "BackdropTemplate")
displayFrame:SetSize(220, 60)
displayFrame:SetPoint("TOPRIGHT", -200, -200)
displayFrame:SetMovable(true)
displayFrame:EnableMouse(true)
displayFrame:RegisterForDrag("LeftButton")
displayFrame:SetScript("OnDragStart", displayFrame.StartMoving)
displayFrame:SetScript("OnDragStop", displayFrame.StopMovingOrSizing)

displayFrame:SetBackdrop({
    bgFile = "Interface/Tooltips/UI-Tooltip-Background",
    edgeFile = "Interface/Tooltips/UI-Tooltip-Border",
    tile = true,
    tileSize = 16,
    edgeSize = 16,
    insets = { left = 4, right = 4, top = 4, bottom = 4 }
})
displayFrame:SetBackdropColor(0, 0, 0, 0.8)
displayFrame:SetBackdropBorderColor(0.6, 0.6, 0.6, 1)

local statusText = displayFrame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
statusText:SetPoint("CENTER", 0, 5)
statusText:SetText("Quest Log: 0")

local hintTitle = displayFrame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
hintTitle:SetPoint("BOTTOM", 0, 5)
hintTitle:SetText("Drag to move")

displayFrame:Hide()

local function UpdateDisplay()
    local count = AscensionQuestLog and #AscensionQuestLog or 0
    statusText:SetText("Quests Logged: " .. count)
end

local function LogQuestData(questID, questName, action, x, y)
    if not AscensionQuestLog then
        AscensionQuestLog = {}
    end

    -- FILTER: Skip the bugged "Stay Awhile" quest
    if questID == 1660065 then
        return
    end

    if not questID or questID == 0 then
        print("AscensionQuestLog: ERROR - Invalid Quest ID (" .. tostring(questID) .. ")")
        return
    end

    local raceName = select(2, UnitRace("player"))
    local zoneName = GetRealZoneText()
    local coordStr = string.format("%.2f, %.2f", x * 100, y * 100)

    table.insert(AscensionQuestLog, {
        questID = questID,
        questName = questName or "Unknown",
        race = raceName,
        zone = zoneName,
        action = action,
        coords = coordStr
    })

    print("AscensionQuestLog: " .. action
            .. " Quest ID " .. questID
            .. " (" .. (questName or "Unknown")
            .. ") in " .. zoneName)
    UpdateDisplay()
end

local function ScanAndLog()
    local numEntries = GetNumQuestLogEntries()
    if numEntries == 0 then
        print("AscensionQuestLog: Timer failed - Quest log is empty.")
        return
    end

    local x, y = GetPlayerMapPosition("player")
    if x == 0 and y == 0 then
        x, y = 0.5, 0.5
    end

    -- Scan from the bottom (newest) up
    for i = numEntries, 1, -1 do
        local name, _, _, _, isHeader, _, _, _ = GetQuestLogTitle(i)

        if not isHeader and name then
            local link = GetQuestLink(i)
            local questID = nil

            if link then
                questID = tonumber(string.match(link, "quest:(%d+):"))
            end

            -- Removed the < 1000000 check to allow Ascension's high IDs
            if questID and questID > 0 then
                LogQuestData(questID, name, "ACCEPTED", x, y)
                return -- Success
            end
        end
    end
    print("AscensionQuestLog: Timer failed - No valid quest found.")
end

addonFrame:SetScript("OnEvent", function (self, event, arg1, arg2)
    if event == "ADDON_LOADED" and arg1 == "AscensionQuestLog" then
        if not AscensionQuestLog then
            AscensionQuestLog = {}
        end
        displayFrame:Show()
        UpdateDisplay()
        print("AscensionQuestLog: Loaded.")
    elseif event == "QUEST_ACCEPTED" then
        -- Use a timer to ensure the quest is fully in the log
        local timerFrame = CreateFrame("Frame")
        timerFrame.elapsed = 0
        timerFrame:SetScript("OnUpdate", function (self, elapsed)
            self.elapsed = self.elapsed + elapsed
            if self.elapsed > 0.2 then
                self:SetScript("OnUpdate", nil)
                ScanAndLog()
            end
        end)
    elseif event == "QUEST_TURNED_IN" then
        local questID = arg1
        local questName = "Unknown"
        local x, y = GetPlayerMapPosition("player")

        -- Try to find name in log
        for i = 1, GetNumQuestLogEntries() do
            local n, _, _, _, isHeader, _, _, id = GetQuestLogTitle(i)
            if id == questID and not isHeader then
                questName = n
                break
            end
        end
        LogQuestData(questID, questName, "TURNED_IN", x, y)
    end
end)
