--[[
    Name: LibBlzSettings
    Author: Sanluli36li (Olddruid@CN-Galakrond)

    This library is based on the Blizzard Settings API and is used to quickly serialize tables into Blizzard Vertical Settings Categories.
]]

local MAJOR, MINOR = "LibBlzSettings-1.0", 12010704

local LibBlzSettings = LibStub:NewLibrary(MAJOR, MINOR)

if not LibBlzSettings then return end

LibBlzSettings.SETTING_TYPE = {
    ADDON_VARIABLE = 1,
    PROXY = 2,
}

LibBlzSettings.CONTROL_TYPE = {
    -- Single Control                   单一控件
    CHECKBOX = 1,                       -- 选择框
    SLIDER = 2,                         -- 滑动条
    DROPDOWN = 3,                       -- 下拉菜单
    -- EDITBOX = 4,                        -- 输入框(预留)
    COLOR = 5,                          -- 颜色选择(使用暴雪 SettingsColorSwatchControlTemplate)
    -- UI Element                       界面元素
    BUTTON = 9,                         -- 按钮
    SECTION_HEADER = 10,                -- 表头文字
    -- KEY_BINDING = 11,                -- 按键绑定(预留)
    -- Compound Control                 复合控件
    CHECKBOX_AND_SLIDER = 22,           -- 选择框和滑动条
    CHECKBOX_AND_DROPDOWN = 23,         -- 选择框和下拉菜单
    -- CHECKBOX_AND_EDITBOX = 24,          -- 选择框和输入框(预留)
    -- CHECKBOX_AND_COLOR = 25,            -- 选择框和颜色选择(预留)
    CHECKBOX_AND_BUTTON = 29,           -- 选择框和按钮
    -- Custom                           自定义
    CUSTOM_SETTINGS_CONTROL = 51,       -- 自定义控件
    CUSTOM_FRAME = 52,                  -- 自定义框体 (非控制器 例如: 预览、表头等...)
    LIB_SHARED_MEDIA_DROPDOWN = 101,    -- 下拉菜单用以选择一种LibSharedMedia素材类型, 需要LibSharedMedia-3.0库(这应当在你的插件中包含), 否则不会显示
}

local SETTING_TYPE = LibBlzSettings.SETTING_TYPE
local CONTROL_TYPE = LibBlzSettings.CONTROL_TYPE
local Utils = {}

-- 行内字体只在正式服与无限可用. 怀旧/泰坦保留默认下拉行, 避免覆写行方法.
-- 这里只判断项目 ID, 不判断客户端版本号; WOW_PROJECT_CAMELOT 在非无限客户端可能是 nil.
local IS_MAINLINE_OR_FOREVER =
    WOW_PROJECT_ID == WOW_PROJECT_MAINLINE
    or (WOW_PROJECT_CAMELOT ~= nil and WOW_PROJECT_ID == WOW_PROJECT_CAMELOT)

----------------------------------------
---   LibSharedMedia 预览面板          ---
----------------------------------------

local PREVIEW_TEXT = PREVIEW or "Preview"
local PREVIEW_VERSION = 5
local PREVIEW_WIDTH, PREVIEW_HEIGHT = 180, 150
local PREVIEW_BG_SIZE = 128
local PREVIEW_BORDER_WIDTH, PREVIEW_BORDER_HEIGHT = 140, 100
local PREVIEW_STATUSBAR_WIDTH, PREVIEW_STATUSBAR_HEIGHT = 148, 24
local PREVIEW_STATUSBAR_VALUE = 0.7
local PREVIEW_FONT_SIZE = 40

-- 单例预览面板. 它不在 Settings 的控件池里, 只跟着当前打开的下拉显示/隐藏,
-- 所以不存在被设置列表回收后串味的问题.
local Preview = LibBlzSettings.SharedMediaPreview
if type(Preview) ~= "table" or type(Preview.ShowOption) ~= "function" then
    -- 库升级时旧的 SharedMediaPreview 可能是一个裸 Frame, 先把它藏起来.
    if type(Preview) == "table" and type(Preview.Hide) == "function" then
        pcall(Preview.Hide, Preview)
    end
    Preview = {}
    LibBlzSettings.SharedMediaPreview = Preview
end

-- 库升级但未 /reload 时, 旧版本可能已经建好了预览框; 让新代码重新建一个,
-- 否则新的按钮文案/鼠标行为/延迟隐藏不会生效.
if type(Preview) == "table" and Preview.version ~= PREVIEW_VERSION then
    if Preview.frame then
        pcall(Preview.frame.Hide, Preview.frame)
    end
    Preview.frame = nil
    Preview.title = nil
    Preview.placeholder = nil
    Preview.font = nil
    Preview.background = nil
    Preview.backgroundBorder = nil
    Preview.border = nil
    Preview.statusBar = nil
    Preview.statusBarBorder = nil
    Preview.soundHandle = nil
    Preview.version = PREVIEW_VERSION
end

function Preview:Ensure()
    if self.frame then
        return self.frame
    end

    local parent = SettingsPanel
    if not parent then
        return nil
    end

    local frame = CreateFrame("Frame", nil, parent, "BackdropTemplate")
    frame:SetSize(PREVIEW_WIDTH, PREVIEW_HEIGHT)
    frame:SetPoint("LEFT", parent, "RIGHT", 12, 0)
    frame:SetFrameStrata("TOOLTIP")
    frame:SetClampedToScreen(true)
    frame:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8X8",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        tile = true,
        tileSize = 8,
        edgeSize = 12,
        insets = { left = 3, right = 3, top = 3, bottom = 3 },
    })
    frame:SetBackdropColor(0.05, 0.05, 0.05, 0.92)
    frame:SetBackdropBorderColor(0.45, 0.45, 0.45, 1)
    frame:Hide()
    self.frame = frame

    local title = frame:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
    title:SetPoint("TOP", frame, "TOP", 0, -6)
    title:SetText(PREVIEW_TEXT)
    self.title = title

    local placeholder = frame:CreateFontString(nil, "ARTWORK", "GameFontDisable")
    placeholder:SetPoint("CENTER", frame, "CENTER", 0, -4)
    placeholder:SetText("—")
    placeholder:Hide()
    self.placeholder = placeholder

    local font = frame:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    font:SetPoint("CENTER", frame, "CENTER", 0, -4)
    font:SetWidth(PREVIEW_WIDTH - 20)
    font:SetHeight(84)
    font:SetJustifyH("CENTER")
    font:SetJustifyV("MIDDLE")
    font:SetWordWrap(true)
    font:Hide()
    self.font = font

    local background = frame:CreateTexture(nil, "ARTWORK")
    background:SetSize(PREVIEW_BG_SIZE, PREVIEW_BG_SIZE)
    background:SetPoint("CENTER", frame, "CENTER", 0, -4)
    background:Hide()
    self.background = background

    local backgroundBorder = CreateFrame("Frame", nil, frame, "BackdropTemplate")
    backgroundBorder:SetSize(PREVIEW_BG_SIZE + 2, PREVIEW_BG_SIZE + 2)
    backgroundBorder:SetPoint("CENTER", background, "CENTER")
    backgroundBorder:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8X8",
        edgeFile = "Interface\\Buttons\\WHITE8X8",
        edgeSize = 1,
    })
    backgroundBorder:SetBackdropColor(0, 0, 0, 0)
    backgroundBorder:SetBackdropBorderColor(1, 1, 1, 0.25)
    backgroundBorder:Hide()
    self.backgroundBorder = backgroundBorder

    local border = CreateFrame("Frame", nil, frame, "BackdropTemplate")
    border:SetSize(PREVIEW_BORDER_WIDTH, PREVIEW_BORDER_HEIGHT)
    border:SetPoint("CENTER", frame, "CENTER", 0, -4)
    border:Hide()
    self.border = border

    local statusBar = CreateFrame("StatusBar", nil, frame, "BackdropTemplate")
    statusBar:SetSize(PREVIEW_STATUSBAR_WIDTH, PREVIEW_STATUSBAR_HEIGHT)
    statusBar:SetPoint("CENTER", frame, "CENTER", 0, -4)
    statusBar:SetMinMaxValues(0, 1)
    statusBar:SetValue(PREVIEW_STATUSBAR_VALUE)
    statusBar:SetStatusBarColor(1, 1, 1, 1)
    statusBar:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8X8",
    })
    statusBar:SetBackdropColor(0.08, 0.08, 0.08, 1)
    statusBar:Hide()
    self.statusBar = statusBar

    local statusBarBorder = CreateFrame("Frame", nil, frame, "BackdropTemplate")
    statusBarBorder:SetSize(PREVIEW_STATUSBAR_WIDTH + 2, PREVIEW_STATUSBAR_HEIGHT + 2)
    statusBarBorder:SetPoint("CENTER", statusBar, "CENTER")
    statusBarBorder:SetFrameLevel(statusBar:GetFrameLevel() + 1)
    statusBarBorder:SetBackdrop({
        edgeFile = "Interface\\Buttons\\WHITE8X8",
        edgeSize = 1,
    })
    statusBarBorder:SetBackdropBorderColor(1, 1, 1, 0.4)
    statusBarBorder:Hide()
    self.statusBarBorder = statusBarBorder

    return frame
end

function Preview:StopSound()
    if self.soundHandle and StopSound then
        pcall(StopSound, self.soundHandle)
        self.soundHandle = nil
    end
end

function Preview:PlaySound(value)
    if type(value) ~= "string" or value == "" then
        return
    end

    -- OnMouseDown 和 OnClick 都会触发播放; 同一个值在很短时间内只播一次.
    local now = GetTime and GetTime() or 0
    if self.lastSoundValue == value and now - (self.lastSoundTime or 0) < 0.2 then
        return
    end
    self.lastSoundValue = value
    self.lastSoundTime = now

    self:StopSound()

    local ok, willPlay, handle = pcall(PlaySoundFile, value, "Master")
    if ok and willPlay then
        self.soundHandle = handle
    end
end

function Preview:Hide()
    if self.frame then
        self.frame:Hide()
    end
end

function Preview:ShowOption(mediaType, label, value)
    local frame = self:Ensure()
    if not frame then
        return
    end

    -- 每次显示前清空所有类型, 避免上一个素材的内容留在面板上.
    self.font:Hide()
    self.background:Hide()
    self.backgroundBorder:Hide()
    self.border:Hide()
    self.border:SetBackdrop(nil)
    self.statusBar:Hide()
    self.statusBarBorder:Hide()
    self.placeholder:Hide()
    if mediaType ~= "sound" then
        self:StopSound()
    end

    if mediaType == "font" then
        self.font:SetText(PREVIEW_TEXT)
        if type(value) == "string" and value ~= "" then
            local ok, applied = pcall(self.font.SetFont, self.font, value, PREVIEW_FONT_SIZE, "OUTLINE")
            if not ok or applied == false then
                self.font:SetFontObject(GameFontNormalLarge)
            end
        else
            self.font:SetFontObject(GameFontNormalLarge)
        end
        self.font:Show()
    elseif mediaType == "background" then
        local shown = false
        if type(value) == "string" and value ~= "" then
            local ok, applied = pcall(self.background.SetTexture, self.background, value)
            if ok and applied ~= false then
                self.background:Show()
                self.backgroundBorder:Show()
                shown = true
            end
        end
        if not shown then
            self.placeholder:Show()
        end
    elseif mediaType == "border" then
        local shown = false
        if type(value) == "string" and value ~= "" then
            local ok = pcall(self.border.SetBackdrop, self.border, {
                bgFile = "Interface\\Buttons\\WHITE8X8",
                edgeFile = value,
                edgeSize = 16,
                insets = { left = 4, right = 4, top = 4, bottom = 4 },
            })
            if ok then
                self.border:SetBackdropColor(0.08, 0.08, 0.08, 1)
                self.border:SetBackdropBorderColor(1, 1, 1, 1)
                self.border:Show()
                shown = true
            end
        end
        if not shown then
            self.placeholder:Show()
        end
    elseif mediaType == "statusbar" then
        local shown = false
        if type(value) == "string" and value ~= "" then
            local ok, applied = pcall(self.statusBar.SetStatusBarTexture, self.statusBar, value)
            local texture = self.statusBar:GetStatusBarTexture()
            if ok and applied ~= false and texture and texture:GetTexture() then
                self.statusBar:SetValue(PREVIEW_STATUSBAR_VALUE)
                self.statusBar:Show()
                self.statusBarBorder:Show()
                shown = true
            end
        end
        if not shown then
            self.placeholder:Show()
        end
    elseif mediaType == "sound" then
        -- 声音不做面板预览; 在选中声音时播放一次.
        frame:Hide()
        return
    else
        -- 其他 LSM 类型不做预览, 保持原来的空面板不出现.
        frame:Hide()
        return
    end

    frame:Show()
end

function Preview:ShowSelected(mediaType, setting, lib)
    local value = setting and setting:GetValue() or nil
    local label = value

    if lib and type(value) == "string" and value ~= "" then
        for _, name in ipairs(lib:List(mediaType)) do
            if lib:Fetch(mediaType, name) == value then
                label = name
                break
            end
        end
    end

    self:ShowOption(mediaType, label, value)
end

----------------------------------------
---   行内字体 (仅正式服/无限)         ---
----------------------------------------

local INLINE_FONT_SIZE = 14

-- Blizzard_Menu 的 compositor 会禁用 FontString:SetFont, 但允许 SetFontObject.
-- 因此这里把字体路径先应用到一个独立的 Font 对象上, 再让菜单行引用它.
local inlineFontObjects = {}

local function GetInlineFontObject(path)
    local font = inlineFontObjects[path]
    if font then
        return font
    end
    if type(CreateFont) ~= "function" then
        return nil
    end

    local serial = (LibBlzSettings.inlineFontSerial or 0) + 1
    LibBlzSettings.inlineFontSerial = serial
    local ok, created = pcall(CreateFont, "LibBlzSettingsInlineFont" .. serial)
    if not ok or not created then
        return nil
    end

    local appliedOk, applied = pcall(created.SetFont, created, path, INLINE_FONT_SIZE, "")
    if not appliedOk or applied == false then
        return nil
    end

    inlineFontObjects[path] = created
    return created
end

local function ApplyInlineFont(button, description)
    local data = description and description:GetData()
    local path = data and data.libMediaPath
    local text = button and button.Text
    if type(path) ~= "string" or path == "" or not text then
        return
    end

    local fontObject = GetInlineFontObject(path)
    if not fontObject then
        text:SetFontObject(GameFontNormal)
        return
    end

    local label = data.label
    if label then
        text:SetText(label)
    end

    local ok = pcall(text.SetFontObject, text, fontObject)
    if not ok then
        text:SetFontObject(GameFontNormal)
        return
    end

    if label and text.SetTextToFit then
        text:SetTextToFit(label)
    end

    -- 行本身的宽度已经由暴雪的 CreateDropdownButton 初始化器设好,
    -- 这里不要再加一次 padding, 否则行宽会一路变宽.
    if button.Layout then
        button:Layout()
    end
end

local function ResetInlineFont(button)
    local text = button and button.Text
    if not text then
        return
    end

    text:SetFontObject(GameFontNormal)
    if text.SetTextScale then
        text:SetTextScale(1)
    end
end

----------------------------------------
---   配置错误报告                     ---
----------------------------------------

-- 设为 true 后, 配置有误而被跳过的设置项会输出到聊天框 (默认静默跳过, 保持旧行为)
if LibBlzSettings.debug == nil then
    LibBlzSettings.debug = false
end

-- 记录所有因配置错误被跳过的设置项
-- 游戏内可以用 /dump LibBlzSettings.invalidSettings 排查 "设置项不显示" 的问题
LibBlzSettings.invalidSettings = LibBlzSettings.invalidSettings or {}

local function ReportConfigError(addOnName, dataTbl, reason)
    local isTable = type(dataTbl) == "table"
    local entry = {
        addOnName = addOnName,
        key = isTable and dataTbl.key or nil,
        controlType = isTable and dataTbl.controlType or nil,
        reason = reason,
    }
    table.insert(LibBlzSettings.invalidSettings, entry)

    if LibBlzSettings.debug then
        print(("|cffff5555LibBlzSettings|r %s 的设置项 %s (controlType=%s) 已跳过: %s"):format(
            tostring(addOnName), tostring(entry.key), tostring(entry.controlType), tostring(reason)))
    end
end

-- 前置声明: 定义在文件后半部分, 但下拉菜单的参数校验器需要在上面引用
local ValidateOption

-- 颜色值的格式转换
-- 本库存档只用 "#rrggbb"; 暴雪的 SettingsColorSwatchControlTemplate 只接受
-- 8 位十六进制的 "AARRGGBB"(CreateColorFromHexString 有长度断言), 所以中间转一层.
-- 暴雪控件不支持 alpha, 这里也不做任何 alpha 转换.
local function HexToSwatchColor(value)
    local hex = type(value) == "string" and value:match("^#?(%x+)$")
    if hex and #hex == 6 then
        return "FF"..string.upper(hex)
    end
    return "FFFFFFFF"
end

local function SwatchColorToHex(value)
    if type(value) == "string" and #value == 8 and value:match("^%x+$") then
        return "#"..string.lower(value:sub(3, 8))
    end
    return "#ffffff"
end

local SETTING_TYPE_REQUIRE = {
    [SETTING_TYPE.ADDON_VARIABLE] = {},
    [SETTING_TYPE.PROXY] = {
        getValue = "function",
        setValue = "function"
    }
}

local CONTROL_TYPE_METADATA = {
    [CONTROL_TYPE.CHECKBOX] = {                 -- 选择框
        setting = {
            varType = Settings.VarType.Boolean
        },
        requireArguments = {},
        buildFunction = function (addOnName, category, layout, dataTbl, database)
            local setting = LibBlzSettings.RegisterSetting(addOnName, category, dataTbl, database, Settings.VarType.Boolean)

            local data = {
                name = dataTbl.name,
                tooltip = dataTbl.tooltip,
                setting = setting,
                options = {}
            }

            local initializer = Settings.CreateSettingInitializer("SettingsCheckboxControlTemplate", data)

            if dataTbl.canSearch or dataTbl.canSearch == nil then
                initializer:AddSearchTags(dataTbl.name)
            end

            layout:AddInitializer(initializer)

            return setting, initializer
        end
    },
    [CONTROL_TYPE.SLIDER] = {                   -- 滑动条
        setting = {
            varType = Settings.VarType.Number
        },
        requireArguments = {
            minValue = "number",
            maxValue = "number",
            step = "number"
        },
        validate = function (dataTbl)
            -- step = 0 会让步数变成 inf, 两个步进按钮永久禁用; min > max 则是彻底错的范围
            if dataTbl.step <= 0 then
                return false, "step 必须大于 0"
            end
            if dataTbl.minValue > dataTbl.maxValue then
                return false, "minValue 不能大于 maxValue"
            end
            return true
        end,
        buildFunction = function (addOnName, category, layout, dataTbl, database)
            local setting = LibBlzSettings.RegisterSetting(addOnName, category, dataTbl, database, Settings.VarType.Number)

            local options = Settings.CreateSliderOptions(dataTbl.minValue, dataTbl.maxValue, dataTbl.step)

            if type(dataTbl.format) == "function" then
                options:SetLabelFormatter(MinimalSliderWithSteppersMixin.Label.Right, dataTbl.format)
            else
                options:SetLabelFormatter(MinimalSliderWithSteppersMixin.Label.Right, function (value)
                    return value
                end)
            end

            local data = {
                name = dataTbl.name,
                tooltip = dataTbl.tooltip,
                setting = setting,
                options = options,
            }

            local initializer = Settings.CreateSettingInitializer("SettingsSliderControlTemplate", data)

            if dataTbl.canSearch or dataTbl.canSearch == nil then
                initializer:AddSearchTags(dataTbl.name)
            end

            layout:AddInitializer(initializer)

            return setting, initializer
        end
    },
    [CONTROL_TYPE.DROPDOWN] = {                 -- 下拉菜单
        setting = {},
        requireArguments = {
            options = function (data)
                if type(data) ~= "table" or #data == 0 then
                    return false, "options 必须是非空数组"
                end
                for index = 1, #data do
                    local passed, reason = ValidateOption(data[index])
                    if not passed then
                        return false, ("options 第 %d 项无效: %s"):format(index, reason)
                    end
                end
                return true
            end
        },
        buildFunction = function (addOnName, category, layout, dataTbl, database)
            local options, varType = Utils.CreateOptions(dataTbl.options, dataTbl.isCheckboxDropdown)
            local setting = LibBlzSettings.RegisterSetting(addOnName, category, dataTbl, database, varType)

            local data = {
                name = dataTbl.name,
                tooltip = dataTbl.tooltip,
                setting = setting,
                options = options,
            }

            local initializer = Settings.CreateSettingInitializer("SettingsDropdownControlTemplate", data)
            
            if dataTbl.isCheckboxDropdown then
                initializer.getSelectionTextFunc = Utils.CreateSelectionTextFunction(UNIT_NAMEPLATES_STACK_NONE or "None")
            end

            if dataTbl.canSearch or dataTbl.canSearch == nil then
                initializer:AddSearchTags(dataTbl.name)
            end

            layout:AddInitializer(initializer)

            return setting, initializer
        end
    },
    [CONTROL_TYPE.COLOR] = {                    -- 颜色选择
        -- 使用暴雪的 SettingsColorSwatchControlTemplate: 调用方不需要提供任何 XML 模板,
        -- 颜色块的 tooltip 也由暴雪控件自己处理(SettingsColorSwatchMixin 已接好 OnEnter/OnLeave).
        -- 存档格式是 "#rrggbb", 通过 proxy 设置项与控件的 "AARRGGBB" 互转.
        -- 注意: 暴雪控件不支持 alpha, 这里也不保留 alpha
        setting = {},
        buildFunction = function (addOnName, category, layout, dataTbl, database)
            local key = dataTbl.key
            local variable = addOnName.."."..key

            local rawGet, rawSet
            if dataTbl.settingType == SETTING_TYPE.PROXY then
                rawGet, rawSet = dataTbl.getValue, dataTbl.setValue
            else
                -- 代理设置项不会把默认值写进数据库: 全新配置下 database[key] 一直是 nil,
                -- 色块会显示成白色, 读取方拿到的也是 nil. 注册时先落一份默认值进去.
                if database and database[key] == nil then
                    database[key] = SwatchColorToHex(HexToSwatchColor(dataTbl.default))
                end

                rawGet = function ()
                    return database and database[key]
                end
                rawSet = function (value)
                    if database then
                        database[key] = value
                    end
                end
            end

            local setting = Settings.RegisterProxySetting(category, variable, Settings.VarType.String,
                dataTbl.name or key, HexToSwatchColor(dataTbl.default),
                function ()
                    return HexToSwatchColor(rawGet())
                end,
                function (value)
                    rawSet(SwatchColorToHex(value))
                end)

            -- 回调仍然按存档格式交给调用方, 和旧颜色控件的语义一致
            if type(dataTbl.onValueChanged) == "function" then
                local callback = dataTbl.onValueChanged
                setting:SetValueChangedCallback(function (_, value)
                    callback(SwatchColorToHex(value))
                end)
            end

            local initializer = Settings.CreateColorSwatch(category, setting, dataTbl.tooltip)

            -- 暴雪这个控件的 SetButtonState 是空实现(TODO 注释), 被父项或修改谓词禁用时色块仍可点;
            -- 这里包一层 EvaluateState, 恢复旧颜色控件的禁用行为
            local baseInitFrame = initializer.InitFrame
            function initializer:InitFrame(frame)
                local result = baseInitFrame(self, frame)

                local baseEvaluateState = frame.EvaluateState
                if baseEvaluateState and frame.ColorSwatch then
                    frame.EvaluateState = function (control)
                        baseEvaluateState(control)
                        control.ColorSwatch:SetEnabled(control:IsEnabled())
                    end
                    frame:EvaluateState()
                end

                return result
            end

            if dataTbl.canSearch or dataTbl.canSearch == nil then
                initializer:AddSearchTags(dataTbl.name)
            end

            return setting, initializer
        end
    },
    [CONTROL_TYPE.BUTTON] = {                   -- 按钮
        requireArguments = {
            execute = "function"
        },
        buildFunction = function (addOnName, category, layout, dataTbl, database)
            -- 按钮是纯界面元素, 不需要注册设置项:
            -- 模板只读取 name/buttonText/buttonClick, 注册出来的布尔值没有任何读取方
            -- 而且旧实现要求调用方额外提供 key, 漏写时会在拼接变量名处报错
            local data = {
                name = dataTbl.name or "",
                tooltip = dataTbl.tooltip,
                buttonText = dataTbl.buttonText,
                buttonClick = dataTbl.execute,
            }
	
            local initializer = Settings.CreateElementInitializer("SettingButtonControlTemplate", data)

            if dataTbl.canSearch or dataTbl.canSearch == nil then
                if dataTbl.name then
                    initializer:AddSearchTags(dataTbl.name)
                end
                initializer:AddSearchTags(dataTbl.buttonText)
            end

            layout:AddInitializer(initializer)

            return nil, initializer
        end
    },
    [CONTROL_TYPE.SECTION_HEADER] = {           -- 表头文字
        requireArguments = {
            name = "string",
        },
        buildFunction = function (addOnName, category, layout, dataTbl, database)
            local data = {
                name = dataTbl.name,
                tooltip = dataTbl.tooltip,
            }

            local initializer = Settings.CreateElementInitializer("SettingsListSectionHeaderTemplate", data)

            layout:AddInitializer(initializer)

            return nil, initializer
        end
    },
    [CONTROL_TYPE.CHECKBOX_AND_SLIDER] = {      -- 选择框和滑动条
        setting = {
            inherits = CONTROL_TYPE.CHECKBOX
        },
        requireArguments = {
            slider = CONTROL_TYPE.SLIDER
        },
        buildFunction = function (addOnName, category, layout, dataTbl, database)
            local checkboxSetting = LibBlzSettings.RegisterSetting(addOnName, category, dataTbl, database, Settings.VarType.Boolean)
            local sliderSetting = LibBlzSettings.RegisterSetting(addOnName, category, dataTbl.slider, database, Settings.VarType.Number, dataTbl.slider.name or dataTbl.name)

            local options = Settings.CreateSliderOptions(dataTbl.slider.minValue, dataTbl.slider.maxValue, dataTbl.slider.step)

            if type(dataTbl.slider.format) == "function" then
                options:SetLabelFormatter(MinimalSliderWithSteppersMixin.Label.Right, dataTbl.slider.format)
            else
                options:SetLabelFormatter(MinimalSliderWithSteppersMixin.Label.Right, function (value)
                    return value
                end)
            end
            
            local data = {
                name = dataTbl.name,
                tooltip = dataTbl.tooltip,
                setting = checkboxSetting,  -- 把选择框的设置项单独加进去 子选项才会跟着该选项锁定
                cbSetting = checkboxSetting,
                cbLabel = dataTbl.name,
                cbTooltip = dataTbl.tooltip,
                sliderSetting = sliderSetting,
                sliderOptions = options,
                sliderLabel = dataTbl.slider.name or dataTbl.name,
                sliderTooltip = dataTbl.slider.tooltip or dataTbl.tooltip,
            }
            local initializer = Settings.CreateSettingInitializer("SettingsCheckboxSliderControlTemplate", data)

            if dataTbl.canSearch or dataTbl.canSearch == nil then
                initializer:AddSearchTags(dataTbl.name)
            end

            layout:AddInitializer(initializer)

            return checkboxSetting, initializer
        end
    },
    [CONTROL_TYPE.CHECKBOX_AND_DROPDOWN] = {    -- 选择框和下拉菜单
        setting = {
            inherits = CONTROL_TYPE.CHECKBOX,
        },
        requireArguments = {
            dropdown = CONTROL_TYPE.DROPDOWN
        },
        buildFunction = function (addOnName, category, layout, dataTbl, database)
            local dropdownOptions, dropdownVarType = Utils.CreateOptions(dataTbl.dropdown.options, dataTbl.dropdown.isCheckboxDropdown)
            local checkboxSetting = LibBlzSettings.RegisterSetting(addOnName, category, dataTbl, database, Settings.VarType.Boolean)
            local dropdownSetting = LibBlzSettings.RegisterSetting(addOnName, category, dataTbl.dropdown, database, dropdownVarType, dataTbl.dropdown.name or dataTbl.name)

            local data = {
                name = dataTbl.name,
                tooltip = dataTbl.tooltip,
                setting = checkboxSetting,  -- 把选择框的设置项单独加进去 子选项才会跟着该选项锁定
                cbSetting = checkboxSetting,
                cbLabel = dataTbl.name,
                cbTooltip = dataTbl.tooltip,
                dropdownSetting = dropdownSetting,
                dropdownOptions = dropdownOptions,
                dropDownLabel = dataTbl.dropdown.name or dataTbl.name,
                dropDownTooltip = dataTbl.dropdown.tooltip or dataTbl.tooltip,
            }
            local initializer = Settings.CreateSettingInitializer("SettingsCheckboxDropdownControlTemplate", data)

            if dataTbl.dropdown.isCheckboxDropdown then
                initializer.getSelectionTextFunc = Utils.CreateSelectionTextFunction(UNIT_NAMEPLATES_STACK_NONE or "None")
            end

            if dataTbl.canSearch or dataTbl.canSearch == nil then
                initializer:AddSearchTags(dataTbl.name)
            end

            layout:AddInitializer(initializer)

            return checkboxSetting, initializer
        end
    },
    [CONTROL_TYPE.CHECKBOX_AND_BUTTON] = {      -- 选择框和按钮
        setting = {
            inherits = CONTROL_TYPE.CHECKBOX
        },
        requireArguments = {
            button = CONTROL_TYPE.BUTTON
        },
        buildFunction = function (addOnName, category, layout, dataTbl, database)
            local checkboxSetting = LibBlzSettings.RegisterSetting(addOnName, category, dataTbl, database, Settings.VarType.Boolean)

            local data = {
                name = dataTbl.name,
                tooltip = dataTbl.tooltip,
                setting = checkboxSetting,
                options = {},
                buttonText = dataTbl.button.buttonText,
                OnButtonClick = dataTbl.button.execute,
                clickRequiresSet = dataTbl.button.requireSet,
            }

            local initializer = Settings.CreateSettingInitializer("SettingsCheckboxWithButtonControlTemplate", data)

            if dataTbl.canSearch or dataTbl.canSearch == nil then
                initializer:AddSearchTags(dataTbl.name)
            end

            layout:AddInitializer(initializer)

            return checkboxSetting, initializer
        end
    },
    [CONTROL_TYPE.CUSTOM_SETTINGS_CONTROL] = {  -- 自定义控件
        setting = {},
        requireArguments = {
            varType = function(data)
                -- Settings.VarType 是 {Boolean = "boolean", Number = "number", String = "string"}
                -- 调用方传进来的是它的值 (例如 Settings.VarType.Boolean == "boolean"),
                -- 所以这里必须比值, 不能当成双向表去查键名
                return data == Settings.VarType.Boolean
                    or data == Settings.VarType.Number
                    or data == Settings.VarType.String
            end,
            template = "string",
        },
        buildFunction = function (addOnName, category, layout, dataTbl, database)
            local setting = LibBlzSettings.RegisterSetting(addOnName, category, dataTbl, database, dataTbl.varType)

            local data = {
                name = dataTbl.name,
                tooltip = dataTbl.tooltip,
                setting = setting,
                options = {}
            }

            local initializer = Settings.CreateSettingInitializer(dataTbl.template, data)

            if dataTbl.canSearch or dataTbl.canSearch == nil then
                initializer:AddSearchTags(dataTbl.name)
            end

            layout:AddInitializer(initializer)

            return setting, initializer
        end
    },
    [CONTROL_TYPE.CUSTOM_FRAME] = {             -- 自定义框体
        requireArguments = {
            template = "string",
        },
        buildFunction = function (addOnName, category, layout, dataTbl, database)
            local initializer = Settings.CreatePanelInitializer(dataTbl.template, dataTbl)
            layout:AddInitializer(initializer)
            return nil, initializer
        end
    },
    [CONTROL_TYPE.LIB_SHARED_MEDIA_DROPDOWN] = {
        setting = {
            require = function ()
                -- 第二个参数 silent: 未安装 LibSharedMedia 时返回 nil 而不是抛错
                -- 否则这个错误会打断整个分类的注册, 而不是只跳过这一个控件
                return LibStub("LibSharedMedia-3.0", true) ~= nil
            end
        },
        requireArguments = {
            mediaType = function (data)
                local lib = LibStub("LibSharedMedia-3.0", true)
                if not lib then
                    return false
                end
                for _, mediaType in pairs(lib.MediaType) do
                    if data == mediaType then
                        return true
                    end
                end
                return false
            end
        },
        buildFunction = function (addOnName, category, layout, dataTbl, database)
            local lib = LibStub("LibSharedMedia-3.0", true)
            if not lib then
                return
            end

            local setting = LibBlzSettings.RegisterSetting(addOnName, category, dataTbl, database, Settings.VarType.String)

            -- 声音默认下拉菜单不会调用本文件里的 SetSelected, 所以播放挂在
            -- setting 的值变化回调上; 用 OnOptionEnter 标记"这次是用户在选声音",
            -- 避免设置页加载/程序化赋值时误播.
            if dataTbl.mediaType == lib.MediaType.SOUND then
                local userOnValueChanged = dataTbl.onValueChanged
                setting:SetValueChangedCallback(function (_, value)
                    if Preview.soundArmed then
                        Preview.soundArmed = false
                        if type(value) == "string" and value ~= "" then
                            Preview:PlaySound(value)
                        else
                            Preview:StopSound()
                        end
                    end
                    if userOnValueChanged then
                        userOnValueChanged(value)
                    end
                end)
            end

            local function OnOptionEnter(optionData)
                if not optionData then
                    return
                end
                Preview.soundArmed = dataTbl.mediaType == lib.MediaType.SOUND
                Preview:ShowOption(dataTbl.mediaType, optionData.label, optionData.value)
            end

            local function GetOptions()
                local container = Settings.CreateControlTextContainer()

                for _, name in ipairs(lib:List(dataTbl.mediaType)) do
                    local source = lib:Fetch(dataTbl.mediaType, name)
                    local optionData = container:Add(source, name)
                    if optionData then
                        optionData.libMediaType = dataTbl.mediaType
                        optionData.libMediaPath = source
                        optionData.onEnter = OnOptionEnter
                    end
                end

                return container:GetData()
            end

            local function IsSelected(optionData)
                return setting:GetValue() == optionData.value
            end

            local function SetSelected(optionData)
                setting:SetValue(optionData.value)
            end

            -- 正式服/无限: 字体下拉需要自定义菜单来做行内字体.
            local function GenerateFontMenu(dropdown, rootDescription)
                rootDescription:SetGridMode(MenuConstants.VerticalGridDirection)

                for _, optionData in ipairs(GetOptions()) do
                    local description = Settings.CreateDropdownButton(rootDescription, optionData, IsSelected, SetSelected)
                    description:AddInitializer(ApplyInlineFont)
                    description:AddResetter(ResetInlineFont)
                end
            end

            local function OnShow()
                Preview:ShowSelected(dataTbl.mediaType, setting, lib)
            end

            local function OnHide()
                Preview.soundArmed = false
                Preview:Hide()
            end

            local initializer = Settings.CreateDropdownInitializer(setting, GetOptions, dataTbl.tooltip)

            initializer.OnShow = OnShow
            initializer.OnHide = OnHide

            -- 字体继续用自定义菜单做行内字体; 声音走默认菜单,
            -- 播放由 setting 的值变化回调负责, 这样怀旧服也能用.
            if dataTbl.mediaType == lib.MediaType.FONT and IS_MAINLINE_OR_FOREVER
                and type(Settings.CreateDropdownButton) == "function"
                and type(MenuConstants) == "table"
                and MenuConstants.VerticalGridDirection then
                initializer.customMenuGenerator = GenerateFontMenu
            end

            -- 用 CreateDropdownInitializer + layout:AddInitializer 代替 Settings.CreateDropdown,
            -- 这样 customMenuGenerator 在控件被同步初始化之前就已经挂好.
            layout:AddInitializer(initializer)

            return setting, initializer
        end
    }
}

-- CONTROL_TYPE_METADATA 必须挂在库表上, 并在重建内置表后合并旧表:
-- LibStub 载入更高 MINOR 时会重新执行本文件, 局部的 CONTROL_TYPE_METADATA
-- 会变成一张新表; 如果不合并, 旧版本通过 RegisterControl 注册的自定义控件
-- 就会丢失, 已经注册的分类在重新构建控件时找不到 metadata.
local previousControlMetadata = LibBlzSettings.CONTROL_TYPE_METADATA
if type(previousControlMetadata) == "table" then
    for controlType, metadata in pairs(previousControlMetadata) do
        if CONTROL_TYPE_METADATA[controlType] == nil then
            CONTROL_TYPE_METADATA[controlType] = metadata
        end
    end
end
LibBlzSettings.CONTROL_TYPE_METADATA = CONTROL_TYPE_METADATA

-- 挂在库表上: LibStub 载入更高 MINOR 时会重新执行本文件, 若用局部表, 旧分类的引用就丢了,
-- 之后 OpenToCategory 再也找不到它们
if not LibBlzSettings.registeredCategories then
    LibBlzSettings.registeredCategories = {}
end
local registeredCategories = LibBlzSettings.registeredCategories

function LibBlzSettings.RegisterSetting(addOnName, category, dataTbl, database, varType, name)

    if type(dataTbl) ~= "table" then
        ReportConfigError(addOnName, dataTbl, "RegisterSetting 需要设置数据表")
        return nil
    end

    if type(dataTbl.key) ~= "string" then
        ReportConfigError(addOnName, dataTbl, "缺少字符串类型的 key, 无法注册设置项")
        return nil
    end

    local default = dataTbl.default
    if default == nil then
        -- 没写 default: 按类型给一个能用的值
        if varType == Settings.VarType.Boolean then
            default = false
        elseif varType == Settings.VarType.Number then
            default = dataTbl.minValue or 1
        elseif varType == Settings.VarType.String then
            default = ""
        end
    elseif type(default) ~= varType then
        ReportConfigError(addOnName, dataTbl, ("default 是 %s, 与设置类型 %s 不符, 已按类型转换"):format(type(default), tostring(varType)))
        if varType == Settings.VarType.Boolean then
            -- 只有显式 true 才算开启, 避免 default = 1 被静默当成 false
            default = default == true
        elseif varType == Settings.VarType.Number then
            default = tonumber(default) or dataTbl.minValue or 1
        elseif varType == Settings.VarType.String then
            default = tostring(default)
        end
    end

    -- 数值默认值必须落在范围内: 暴雪不会替我们 clamp, 越界的滑块初始位置就是错的
    if varType == Settings.VarType.Number then
        if type(dataTbl.minValue) == "number" and default < dataTbl.minValue then
            default = dataTbl.minValue
        end
        if type(dataTbl.maxValue) == "number" and default > dataTbl.maxValue then
            default = dataTbl.maxValue
        end
    end

    local setting

    local variable = addOnName.."."..dataTbl.key

    if dataTbl.settingType == SETTING_TYPE.ADDON_VARIABLE then
        setting = Settings.RegisterAddOnSetting(category, variable, dataTbl.key, database, varType, dataTbl.name or name, default)
    elseif dataTbl.settingType == SETTING_TYPE.PROXY then
        setting = Settings.RegisterProxySetting(category, variable, varType, dataTbl.name or name, default, dataTbl.getValue, dataTbl.setValue)
    else
        ReportConfigError(addOnName, dataTbl, ("无效的 settingType: %s (应为 SETTING_TYPE.ADDON_VARIABLE 或 SETTING_TYPE.PROXY)"):format(tostring(dataTbl.settingType)))
        return nil
    end

    -- 当值改变时调用回调函数
    if type(dataTbl.onValueChanged) == "function" then
        local function OnValueChanged(_, value)
            dataTbl.onValueChanged(value)
        end
        setting:SetValueChangedCallback(OnValueChanged)
    end

    return setting
end

function Utils.CreateOptions(options, isCheckboxDropdown)
    local varType = Settings.VarType.Number
    local entrys = {}
    if options then
        for i, option in ipairs(options) do
            if type(option) == "string" then
                table.insert(entrys, {i, option})
            elseif type(option) == "table" then
                local count = #option
                if count == 0 then
                    -- {name = "文本", tooltip = "提示", value = 3} 具名写法
                    -- 复选框下拉的 value 只作为位标记, 统一用下标, 避免字符串值与位运算混用
                    if isCheckboxDropdown then
                        table.insert(entrys, {i, option.name, option.tooltip})
                    else
                        local value = option.value or i
                        table.insert(entrys, {value, option.name, option.tooltip})
                        if type(value) ~= "number" then
                            varType = Settings.VarType.String
                        end
                    end
                elseif count == 1 then
                    -- {"文本"} / 值 = 下标
                    table.insert(entrys, {i, option[1]})
                elseif count == 2 then
                    -- {"文本", "提示"} / 值 = 下标
                    table.insert(entrys, {i, option[1], option[2]})
                elseif count == 3 then
                    -- {值, "文本", "提示"}
                    -- 旧实现在复选框下拉里会被上一分支抢先匹配, 导致三元素写法失效
                    local value = option[1]
                    if isCheckboxDropdown and type(value) ~= "number" then
                        value = i
                    end
                    table.insert(entrys, {value, option[2], option[3]})
                    if not isCheckboxDropdown and type(value) ~= "number" then
                        varType = Settings.VarType.String
                    end
                end
            end
        end
    end

    local function GetOptions ()
        local container = Settings.CreateControlTextContainer()

        for _, entry in ipairs(entrys) do
            if varType == Settings.VarType.String then
                container:Add(tostring(entry[1]), entry[2], entry[3])   
            else
                if isCheckboxDropdown then
                    container:AddCheckbox(entry[1], entry[2], entry[3])
                else
                    container:Add(entry[1], entry[2], entry[3])
                end
            end
        end

        return container:GetData()
    end

    return GetOptions, varType
end

-- 校验单个下拉选项的形态
-- 支持: "文本" / {"文本"} / {"文本", "提示"} / {值, "文本", "提示"} / {name = "文本", value = 值, tooltip = "提示"}
function ValidateOption(option)
    if type(option) == "string" then
        return true
    end

    if type(option) ~= "table" then
        return false, "选项必须是字符串或 table"
    end

    local count = #option
    if count == 0 then
        if type(option.name) ~= "string" then
            return false, "具名选项缺少字符串类型的 name"
        end
        if option.tooltip ~= nil and type(option.tooltip) ~= "string" then
            return false, "具名选项的 tooltip 必须是字符串"
        end
        return true
    elseif count == 1 then
        if type(option[1]) ~= "string" then
            return false, "单元素选项的文本必须是字符串"
        end
        return true
    elseif count == 2 then
        if type(option[1]) ~= "string" then
            return false, "两元素选项的第一个值必须是字符串文本"
        end
        if option[2] ~= nil and type(option[2]) ~= "string" then
            return false, "两元素选项的工具提示必须是字符串"
        end
        return true
    elseif count == 3 then
        if type(option[2]) ~= "string" then
            return false, "三元素选项的第二个值必须是字符串文本"
        end
        if option[3] ~= nil and type(option[3]) ~= "string" then
            return false, "三元素选项的工具提示必须是字符串"
        end
        return true
    end

    return false, ("选项最多只支持 3 个元素 (当前 %d 个)"):format(count)
end

-- 返回 (是否通过, 失败原因, 是否应当静默跳过)
-- 第三个返回值用于区分 "配置写错了" 和 "运行条件不满足(例如没装 LibSharedMedia)"
function Utils.CheckControl(dataTbl, controlType)
    if type(dataTbl) ~= "table" then
        return false, "配置项必须是 table"
    end

    controlType = controlType or dataTbl.controlType
    local metadata = CONTROL_TYPE_METADATA[controlType]
    if not metadata then
        return false, ("未知的 controlType: %s"):format(tostring(controlType))
    end

    if metadata.setting then
        -- 检查设置键名
        if type(dataTbl.key) ~= "string" then
            return false, "缺少字符串类型的 key"
        end

        -- 检查运行条件, 不满足时静默跳过
        if type(metadata.setting.require) == "function" and not metadata.setting.require() then
            return false, nil, true
        end

        -- 检查继承类型
        if metadata.setting.inherits then
            local inherited, reason, inheritedSkipped = Utils.CheckControl(dataTbl, metadata.setting.inherits)
            if inheritedSkipped then
                return false, nil, true
            end
            if not inherited then
                return false, reason
            end
        end

        -- 检查设置项类型
        local settingRequire = SETTING_TYPE_REQUIRE[dataTbl.settingType]
        if type(settingRequire) ~= "table" then
            return false, ("无效的 settingType: %s (应为 SETTING_TYPE.ADDON_VARIABLE 或 SETTING_TYPE.PROXY)"):format(tostring(dataTbl.settingType))
        end

        for argumentName, expected in pairs(settingRequire) do
            local value = dataTbl[argumentName]
            local ok = value ~= nil
                and ((type(expected) == "string" and type(value) == expected)
                    or (type(expected) == "function" and expected(value) == true))
            if not ok then
                return false, ("参数 %s 缺失或类型不正确"):format(argumentName)
            end
        end
    end

    -- 检查必要参数完整性
    for argumentName, expected in pairs(metadata.requireArguments or {}) do
        local value = dataTbl[argumentName]
        local ok, reason

        if value == nil then
            ok, reason = false, ("缺少必要参数 %s"):format(argumentName)
        elseif CONTROL_TYPE_METADATA[expected] then
            -- 子控件, 递归校验
            -- 子控件因为运行条件不满足被跳过时, 父控件依然有效, 只是这个子控件不会创建
            local subPassed, subReason, subSkipped = Utils.CheckControl(value, expected)
            ok = subPassed or subSkipped == true
            reason = subReason
        elseif type(expected) == "string" then
            ok = type(value) == expected
            reason = ("参数 %s 应为 %s"):format(argumentName, expected)
        elseif type(expected) == "function" then
            local passed, failureReason = expected(value)
            ok = passed == true
            reason = failureReason or ("参数 %s 未通过校验"):format(argumentName)
        else
            ok, reason = false, ("参数 %s 的校验规则无效"):format(argumentName)
        end

        if not ok then
            return false, reason
        end
    end

    -- 跨字段校验(例如滑块的范围与步长)
    if type(metadata.validate) == "function" then
        local passed, reason = metadata.validate(dataTbl)
        if not passed then
            return false, reason
        end
    end

    return true
end

 function Utils.CreateSelectionTextFunction(text)
	return function(selections)
		if #selections == 0 then
			return text;
		end

		-- Returning nil to use default behavior in DropdownSelectionTextMixin:UpdateToMenuSelections.
		return nil;
	end
end

local function SetupControl(addOnName, category, layout, dataTbl, database)
    if type(dataTbl) ~= "table" then
        ReportConfigError(addOnName, dataTbl, "配置项必须是 table")
        return
    end

    local metadata = CONTROL_TYPE_METADATA[dataTbl.controlType]
    if not metadata then
        ReportConfigError(addOnName, dataTbl, ("未知的 controlType: %s"):format(tostring(dataTbl.controlType)))
        return
    end

    local valid, reason, skipped = Utils.CheckControl(dataTbl)
    if not valid then
        if not skipped then
            ReportConfigError(addOnName, dataTbl, reason)
        end
        return
    end

    if dataTbl.require ~= nil and type(dataTbl.require) ~= "function" then
        -- 保持旧行为(当作没有条件继续注册), 但要提示写错了
        ReportConfigError(addOnName, dataTbl, "require 必须是函数")
    end

    if type(dataTbl.require) == "function" and not dataTbl.require() then
        return
    end

    if type(metadata.buildFunction) ~= "function" then
        ReportConfigError(addOnName, dataTbl, "该 controlType 没有 buildFunction (是否忘记加载 ExtraControls.lua?)")
        return
    end

    -- 指定额外的表 (而不是分类使用的表) 来储存数据
    if type(dataTbl.database) == "table" then
        database = dataTbl.database
    elseif type(dataTbl.database) == "string" then
        if type(_G[dataTbl.database]) == "table" then
            database = _G[dataTbl.database]
        else
            ReportConfigError(addOnName, dataTbl, ("database %s 不存在或不是 table, 继续使用上一级的数据库"):format(dataTbl.database))
        end
    end

    local setting, initializer = metadata.buildFunction(addOnName, category, layout, dataTbl, database)

    if not initializer then
        ReportConfigError(addOnName, dataTbl, "buildFunction 没有返回 initializer")
        return
    end

    initializer.LibBlzSettingsData = dataTbl

    if dataTbl.newFeature then
        function initializer:IsNewTagShown()
            return true
        end
    end

    if dataTbl.isVisible then
        -- AddShownPredicate 是官方扩展点: 谓词会被 AND 起来, 而不是像覆盖 ShouldShow 那样
        -- 把框架/其他库已注册的谓词全丢掉. 老客户端没有这个方法时退回覆盖.
        if initializer.AddShownPredicate then
            initializer:AddShownPredicate(dataTbl.isVisible)
        else
            initializer.ShouldShow = dataTbl.isVisible
        end
    end

    if dataTbl.canSearch == false then
        -- 忽略搜索
        initializer:SetSearchIgnoredInLayout(layout)
    end

    if metadata.setting then
        -- 添加可更改标记
        if type(dataTbl.isModifiable) == "function" then
            initializer:AddModifyPredicate(dataTbl.isModifiable)
        end

        -- 构建子配置项
        if dataTbl.subSettings then
            local isModifiable
            if type(dataTbl.subSettingsModifiable) == "function" then
                isModifiable = dataTbl.subSettingsModifiable
            elseif setting then
                isModifiable = function()
                    return setting:GetValue()
                end
            end

            for _, subDataTbl in ipairs(dataTbl.subSettings) do
                local _, subInitializer = SetupControl(addOnName, category, layout, subDataTbl, database)
                if subInitializer and isModifiable then
                    subInitializer:SetParentInitializer(initializer, isModifiable)
                end
            end
        end
    end

    return setting, initializer
end

local function BuildCategory(addOnName, dataTbl, database, parentCategory, parentKey)
    local category, layout
    local categoryKey

    if parentCategory then
        -- 子分类的注册表键名和暴雪 API 都要求 name, 漏写时不再直接拼接 nil 崩溃
        if type(dataTbl.name) ~= "string" then
            ReportConfigError(addOnName, dataTbl, "子分类缺少字符串类型的 name")
            return
        end

        -- 注册表键按完整路径拼, 支持任意层级嵌套
        categoryKey = parentKey and (parentKey.."."..dataTbl.name) or (addOnName.."."..dataTbl.name)

        if dataTbl.frame then
            -- 传统布局(使用框体)
            category, layout = Settings.RegisterCanvasLayoutSubcategory(parentCategory, dataTbl.frame, dataTbl.name)
        else
            -- 纵向布局
            category, layout = Settings.RegisterVerticalLayoutSubcategory(parentCategory, dataTbl.name)
        end
    else
        categoryKey = addOnName

        if dataTbl.frame then
            -- 传统布局(使用框体)
            category, layout = Settings.RegisterCanvasLayoutCategory(dataTbl.frame, dataTbl.name or addOnName)
        else
            -- 纵向布局
            category, layout = Settings.RegisterVerticalLayoutCategory(dataTbl.name or addOnName)
        end
    end

    registeredCategories[categoryKey] = category

    

    -- 仅纵向布局才继续初始化
    if layout:IsVerticalLayout() then

        if type(database) == "table" then
            -- 提供了表类型作为数据库, 不做额外处理
        elseif type(database) == "string" then
            if type(_G[database]) == "table" then
                -- 提供字符串类型, 且对应的全局变量为表类型: 将其作为数据库使用
                database = _G[database]
            else
                -- 名字写错或 SavedVariables 还没加载: 以前会静默换成临时表, 配置从此存不下来
                ReportConfigError(addOnName, dataTbl, ("数据库 %s 不存在或不是 table, 这些设置不会被保存"):format(database))
                database = {}
            end
        else
            -- 如果未指定数据库, 变量将储存到这个空表
            -- 实际上这个表不会被游戏储存, Reload或登出后所有储存的变量都会丢失
            database = {}
        end

        -- 如果此选项分类指定了储存数据用的数据表 将覆盖指定的数据库(此数据库也将应用至子分类以及子选项中)
        if type(dataTbl.database) == "table" then
            database = dataTbl.database
        elseif type(dataTbl.database) == "string" then
            if type(_G[dataTbl.database]) == "table" then
                database = _G[dataTbl.database]
            else
                -- 保留继承来的数据库, 至少上一级还能用
                ReportConfigError(addOnName, dataTbl, ("分类数据库 %s 不存在或不是 table, 继续使用上一级的数据库"):format(dataTbl.database))
            end
        end


        -- 注册设置项目
        if type(dataTbl.settings) == "table" then
            for _, settingDataTbl in ipairs(dataTbl.settings) do
                SetupControl(addOnName, category, layout, settingDataTbl, database)
            end
        end

        -- 注册子选项菜单(支持任意层级嵌套)
        -- 注意: 暴雪的设置搜索只覆盖到第二层, 更深的分类里的设置搜不到, 但侧边栏/跳转都正常
        -- 只有纵向布局才能继续嵌套, 框体(canvas)分类视为叶子页面
        if type(dataTbl.subCategorys) == "table" then
            for _, subDataTbl in ipairs(dataTbl.subCategorys) do
                BuildCategory(addOnName, subDataTbl, database, category, categoryKey)
            end
        end
    end

    return category, layout
end

----------------------------------------
---   Blizzard Function Secure Hook  ---
----------------------------------------



--[[
    STATIC
    - mustChooseKey boolean 若为false, 可以选择不绑定任何按键
    - altTooltip    string  ALT键鼠标提示信息
    - ctrlTooltip   string  CTRL键鼠标提示信息
    - shiftTooltip  string  SHIFT键鼠标提示信息
    - noneTooltip   string  不绑定键位的鼠标提示信息
]]
function LibBlzSettings.ModifiedClickOptions(mustChooseKey, altTooltip, ctrlTooltip, shiftTooltip, noneTooltip)
    return {
        {value = "ALT", name = ALT_KEY, tooltip = altTooltip},
        {value = "CTRL", name = CTRL_KEY, tooltip = ctrlTooltip},
        {value = "SHIFT", name = SHIFT_KEY, tooltip = shiftTooltip},
        -- mustChooseKey 为 false 时才可以不绑定按键, 因此 NONE 选项也应该在这时出现
        (not mustChooseKey) and {value = "NONE", name = NONE_KEY, tooltip = noneTooltip} or nil
    }
end


function LibBlzSettings.RegisterControl(name, buildFunction, requireArguments, settingMeta)
    if not CONTROL_TYPE_METADATA[name] then
        CONTROL_TYPE_METADATA[name] = {
            setting = settingMeta,
            requireArguments = requireArguments,
            buildFunction = buildFunction,
        }
    end
end

--[[
    - addOnName     string  插件名称, 这个名称将作为Settings中设置项内部的键名前缀
    - dataTbl       table   选项数据表
    - database      table   储存数据的表, 它必须是一个table类型, 否则选项菜单能够正常工作, 但是你所有的选项都不会被保存
    - addToOptions  boolean 如果留空或为true, LibBlzSettings将会将此分类页面直接添加到选项菜单的插件页下
]]
function LibBlzSettings:RegisterVerticalSettingsTable(addOnName, dataTbl, database, addToOptions)
    if addToOptions == nil then
        addToOptions = true
    end

    if dataTbl and type(dataTbl) == "table" then
        local category, layout = BuildCategory(addOnName, dataTbl, database)
        if addToOptions then
            Settings.RegisterAddOnCategory(category)
        end
        return category, layout
    end
end

--[[
    打开某个已注册的分类/子分类.
    - addOnName        string  注册时使用的插件名
    - subCategoryName  string  可选; 子分类名字. 多级嵌套时用 "." 连接, 例如 "物品覆盖.高级"
                               (分类名本身含 "." 时会和路径写法混淆, 注册表按拼接后的字符串匹配)
]]
function LibBlzSettings:OpenToCategory(addOnName, subCategoryName)
    local key = subCategoryName and (addOnName.."."..subCategoryName) or addOnName
    local category = registeredCategories[key]
    if not category then
        return false
    end

    -- 设置面板已经打开时(例如点击面板里的 "编辑" 按钮), 直接让面板自己切换分类.
    -- 不走 Settings.OpenToCategory: 它转给受保护的 C_SettingsUtil.OpenSettingsPanel,
    -- 内部会调用 ShowUIPanel; 面板本来就已经打开, 这一步既没必要, 又会从 addon 代码
    -- 触发 ADDON_ACTION_BLOCKED("插件导致界面行为失效")
    if SettingsPanel and SettingsPanel:IsShown() then
        if category.SetExpanded then
            category:SetExpanded(true)
        end
        SettingsPanel:SelectCategory(category)
        return true
    end

    -- 面板没打开时才需要真正打开它; 战斗中不安全调用会被拦, 直接放弃
    if InCombatLockdown() then
        return false
    end

    Settings.OpenToCategory(category:GetID())
    return true
end