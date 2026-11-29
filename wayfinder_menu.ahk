;@Ahk2Exe-SetMainIcon wayfinder_icon.ico
;@Ahk2Exe-SetName Wayfinder Menu
;@Ahk2Exe-SetDescription Wayfinder Menu
;@Ahk2Exe-SetProductName Wayfinder Menu
;@Ahk2Exe-SetCompanyName EyeTech Analytics LLC
;@Ahk2Exe-SetCopyright Copyright (c) EyeTech Analytics LLC. MIT License.
;@Ahk2Exe-SetVersion 2.3.0
#Requires AutoHotkey v2.0
#SingleInstance Force
Global DataDir := ""  ; defer resolution until install/portable is known

; === WFX embedded assets & icon (conflict-proof) ===
;------------------------------------------------------------------------------
; Function: WFX_EnsureAssets
; Params: (none)
; Returns: (see body) — behavior unchanged.
; Description: Guard: only run during install/portable when DataDir is known
; Notes: Documentation added 2025-09-13. No code changes.
;------------------------------------------------------------------------------
WFX_EnsureAssets() {
    ; Guard: only run during install/portable when DataDir is known
    if (GetDataDir() = "")
        return
; Always prefer the app's current data directory (installed or portable)
    assetsDir := DataPath("assets")
    try {
        if !DirExist(assetsDir)
            DirCreate(assetsDir)
        _WFX_WriteIcon(assetsDir "\wayfinder_icon.ico")
    } catch as _ {
        ; ignore
    }
}

;------------------------------------------------------------------------------
; Function: WFX_ResolveIconPath
; Params: (none)
; Returns: (see body) — behavior unchanged.
; Description: performs its core task the icon
; Notes: Documentation added 2025-09-13. No code changes.
;------------------------------------------------------------------------------
WFX_ResolveIconPath() {
    static cached := ""
    if (cached != "")
        return cached
    candidates := [
        A_ScriptDir "\assets\wayfinder_icon.ico",
        A_ScriptDir "\wayfinder_icon.ico",
        A_MyDocuments "\Wayfinder Menu\assets\wayfinder_icon.ico",
        A_MyDocuments "\Wayfinder Menu\wayfinder_icon.ico"
    ]
    for p in candidates {
        try {
            if (FileExist(p))
                return cached := p
        }
    }
    return ""
}

;------------------------------------------------------------------------------
; Function: WFX_AppIconInit
; Params: (none)
; Returns: (see body) — behavior unchanged.
; Description: initializes the icon – applies the tray icon
; Notes: Documentation added 2025-09-13. No code changes.
;------------------------------------------------------------------------------
WFX_AppIconInit() {
    if (A_IsCompiled) {
        try TraySetIcon(A_ScriptFullPath, 1)
    } else {
        icon := WFX_ResolveIconPath()
        if (icon != "")
            try TraySetIcon(icon)
    }
}

;------------------------------------------------------------------------------
; Function: WFX_AppIconApply
; Params: guiObj
; Returns: (see body) — behavior unchanged.
; Description: applies the icon
; Notes: Documentation added 2025-09-13. No code changes.
;------------------------------------------------------------------------------
WFX_AppIconApply(guiObj) {
    if !(IsObject(guiObj))
        return
    icon := WFX_ResolveIconPath()
    if (icon != "")
        try guiObj.SetIcon(icon)
}

;------------------------------------------------------------------------------
; Function: _WFX_WriteIcon
; Params: outPath
; Returns: (see body) — behavior unchanged.
; Description: saves the icon
; Notes: Documentation added 2025-09-13. No code changes.
;------------------------------------------------------------------------------
_WFX_WriteIcon(outPath) {
    b64 := _WFXA_ICON_B64()
    buf := WFA_B64ToBuffer(b64)
    if !(IsObject(buf)) || buf.Size = 0
        return
    f := FileOpen(outPath, "w")
    if !IsObject(f)
        return
    f.RawWrite(buf, buf.Size)
    f.Close()
}
;------------------------------------------------------------------------------
; Function: _WFXA_ICON_B64
; Params: (none)
; Returns: (see body) — behavior unchanged.
; Description: performs its core task the icon
; Notes: Documentation added 2025-09-13. No code changes.
;------------------------------------------------------------------------------
_WFXA_ICON_B64() {
    ; The icon data lives in WFA_IconB64(), split over many short lines.
    ; It used to be repeated here on one 120,000-character line. The compiler
    ; (Ahk2Exe) cuts lines at 65,535 characters, which broke the string and
    ; stopped the compiled program from starting ("Missing quote" error).
    return WFA_IconB64()
}


; Initialize tray icon (no asset creation here)
WFX_AppIconInit()
; === /WFX embedded assets & icon ===


; Initialize tray icon now (windows created later will call ApplyIconTo)
; (legacy) ApplyAppIcon() call removed
; Global variables for data storage
Global menuItems := []
Global suppressFileCreation := false
Global portableDataPath := ""
Global hotkeys := Map()
Global autostrings := Map()
Global activeHotkeys := []
Global activeAutostrings := []
Global categories := ["Main"]

; Global settings variables
Global currentLaunchHotkey := "#Space"  ; Default: Win+Space
Global enableInstructions := true       ; Default: Show instructions
Global settingsLoaded := false

; Built-in hotkey settings (defaults match current hardcoded values)
Global contextMenuHotkey := "^!m"       ; Default: Ctrl+Alt+M
Global createContextHotkey := "^!n"     ; Default: Ctrl+Alt+N  
Global addContextHotkey := "^!a"        ; Default: Ctrl+Alt+A
Global quickRefHotkey := "^!r"           ; Default: Ctrl+Alt+R
Global useMiddleMouse := true           ; Default: middle mouse button also opens the menu
Global installedExePath := ""           ; full path of the installed program, once known

; Hotkeys currently bound by this run (so a changed hotkey can be released)
Global boundLaunchHotkey := ""
Global boundBuiltinHotkeys := []

; Update settings (saved in settings.txt)
Global updateSkippedVersion := ""       ; "Skip This Version" choice
Global updateRemindAfter := ""          ; "Remind Me Later" timestamp (YYYYMMDDHH24MISS)


; === INSTALLATION GLOBALS & CONSTANTS (from Implementation Plan) ===
Global isFirstRun := false
Global isInstalled := false
Global isPortableMode := false
Global installPath := ""
Global currentExecutablePath := A_ScriptFullPath
Global documentsInstallPath := A_MyDocuments . "\Wayfinder Menu"
Global startupFolderPath := A_Startup
Global desktopPath := A_Desktop
Global isCompiledExecutable := A_IsCompiled
Global DataDir := ""  ; where data files are stored (installed folder or portable .\Wayfinder Menu)

; ----------------
; DATA DIRECTORY HELPERS
; ----------------
;------------------------------------------------------------------------------
; Function: GetDataDir
; Params: (none)
; Returns: (see body) — behavior unchanged.
; Description: retrieves
; Notes: Documentation added 2025-09-13. No code changes.
;------------------------------------------------------------------------------
GetDataDir() {
    global DataDir, isInstalled, isPortableMode, documentsInstallPath
    if (DataDir != "")
        return DataDir
    if (IsSet(isInstalled) && isInstalled && !(IsSet(isPortableMode) && isPortableMode))
        return documentsInstallPath
    if (IsSet(isPortableMode) && isPortableMode)
        return A_ScriptDir "\Wayfinder Menu"
    return ""
}

;------------------------------------------------------------------------------
; Function: DataPath
; Params: name
; Returns: (see body) — behavior unchanged.
; Description: performs its core task
; Notes: Documentation added 2025-09-13. No code changes.
;------------------------------------------------------------------------------
DataPath(name) {
    return GetDataDir() . "\" . name
}
;------------------------------------------------------------------------------
; Function: EnsurePortableDataDir
; Params: (none)
; Returns: (see body) — behavior unchanged.
; Description: performs its core task – manages directories
; Notes: Documentation added 2025-09-13. No code changes.
;------------------------------------------------------------------------------
EnsurePortableDataDir() {
    global DataDir, isPortableMode, portableDataPath
    DataDir := A_ScriptDir . "\Wayfinder Menu"
    try {
        if (!DirExist(DataDir)) {
            DirCreate(DataDir)
        }
    } catch {
        ; swallow and let caller handle failures
    }
    isPortableMode := true
    portableDataPath := A_ScriptDir
    return DirExist(DataDir)
}

; Installation status constants
Global INSTALL_STATUS_PORTABLE := 0
Global INSTALL_STATUS_INSTALLED := 1
Global INSTALL_STATUS_FIRST_RUN := 2
Global INSTALL_STATUS_UPDATE_AVAILABLE := 3

; Version tracking
Global CURRENT_VERSION := "2.3.0"
; === END INSTALLATION GLOBALS ===

; Check installation status and resolve data dir
installStatus := CheckInstallationStatus()

; Handle first-time setup / update flows
if (installStatus = INSTALL_STATUS_FIRST_RUN) {
    ShowFirstTimeSetup()
    ; Note: May restart the app from a new location.
    ; If setup was cancelled there is no data folder, so nothing could be saved.
    ; Exit instead of running in a state where every change is lost.
    if (!IsDataDirReady())
        ExitApp
} else if (installStatus = INSTALL_STATUS_INSTALLED) {
    ; Started from somewhere other than the installed copy (for example a new
    ; download): update the installed copy or hand over to it.
    WF_HandleRunFromOtherLocation()
}

; Load settings AFTER status (uses DataDir)
LoadSettings()
if !IsSet(useMiddleMouse)
    useMiddleMouse := true
ApplyMiddleMouseOption()

; Ensure required files exist in DataDir
if (IsDataDirReady())
    EnsureRequiredFiles()

; Load data after files are ensured
LoadData()
; Create the main menu
MyMenu := Menu()
BuildMenu()

; Apply stored hotkeys
ApplyStoredHotkeys()

; Apply stored autostrings
ApplyStoredAutostrings()

; Apply launch hotkey from settings
ApplyLaunchHotkey()

; Apply built-in hotkeys from settings
ApplyBuiltinHotkeys()


; === Wayfinder assets bootstrap (runtime-safe) ===
; Only set tray icon if app already has a data directory (installed or portable).
if (GetDataDir() != "") {
    WFA_SetTrayIconIfPresent(GetDataDir())
}
; ================================


; Update tooltip to reflect loaded data
UpdateTrayTooltip()

; --- Utility: Format AHK hotkey string into human-readable text ---
;------------------------------------------------------------------------------
; Function: FormatHotkeyForDisplay
; Params: hotkeyStr
; Returns: (see body) — behavior unchanged.
; Description: Replace SHIFT first to avoid clobbering '+' added by later replacements
; Notes: Documentation added 2025-09-13. No code changes.
;------------------------------------------------------------------------------
FormatHotkeyForDisplay(hotkeyStr) {
    ; Replace SHIFT first to avoid clobbering '+' added by later replacements
    s := StrReplace(hotkeyStr, "+", "Shift+")
    s := StrReplace(s, "#", "Win+")
    s := StrReplace(s, "^", "Ctrl+")
    s := StrReplace(s, "!", "Alt+")
    ; Normalize spacing for modifier combos using '&'
    s := StrReplace(s, "&", " & ")
    return s
}


; Tray menu. Build it on the real tray menu (A_TrayMenu) so these items
; actually appear when the tray icon is opened.
TroubleMenu := Menu()
TroubleMenu.Add("&Reload All Data", (*) => ReloadAllData())
TroubleMenu.Add("Show &Status", ShowSystemStatus)
TroubleMenu.Add("Show &File Contents", ShowFileContents)
TroubleMenu.Add("&Debug Info", ShowDebugInfo)
TroubleMenu.Add("Debug &Categories", ShowCategoryDebug)
TroubleMenu.Add("&Test Save", (*) => TestSave())
TroubleMenu.Add("Force Sa&ve", (*) => ForceSave())

TrayMenu := A_TrayMenu
TrayMenu.Delete()
TrayMenu.Add("Show &Menu", ShowMyMenu)
TrayMenu.Add("&Settings", ShowSettings)
TrayMenu.Add("&Quick Reference", ShowQuickReference)
TrayMenu.Add("&Help", ShowInstructions)
TrayMenu.Add()
TrayMenu.Add("Check for &Updates", (*) => WF_CheckForUpdate(true))
TrayMenu.Add("&About Wayfinder Menu", WF_ShowAbout)
TrayMenu.Add("&Troubleshooting", TroubleMenu)
TrayMenu.Add()
TrayMenu.Add("E&xit", AppExit)
TrayMenu.Default := "Show &Menu"
TrayMenu.ClickCount := 1

; Save data whenever the program closes (log off, shutdown, Exit).
OnExit(HandleExit)

; Look for a newer version shortly after startup, without delaying it.
if (WF_HasSwitch("/testupdateprompt"))
    SetTimer(WF_TestUpdatePrompt, -200)
else
    SetTimer((*) => WF_CheckForUpdate(false), -4000)
UpdateTrayTooltip()

;------------------------------------------------------------------------------
; Function: ShowMyMenu
; Params: *
; Returns: (see body) — behavior unchanged.
; Description: performs its core task the menu
; Notes: Documentation added 2025-09-13. No code changes.
;------------------------------------------------------------------------------
ShowMyMenu(*) {
    MyMenu.Show()
}

; === CONTEXT-AWARE FUNCTIONALITY ===

; Get the current context (domain if browser, otherwise process name)
;------------------------------------------------------------------------------
; Function: GetCurrentContext
; Params: (none)
; Returns: (see body) — behavior unchanged.
; Description: retrieves the contexts – does string/regex processing
; Notes: Documentation added 2025-09-13. No code changes.
;------------------------------------------------------------------------------
GetCurrentContext() {
    try {
        processName := WinGetProcessName("A")
        
        ; Try browser domain detection for major browsers
        if (RegExMatch(processName, "i)chrome|firefox|msedge|iexplore")) {
            domain := TryGetBrowserDomain()
            if (domain != "") {
                return domain
            }
        }
        
        return processName
    } catch {
        return "unknown.exe"
    }
}

; Attempt to get browser domain (simplified approach)
;------------------------------------------------------------------------------
; Function: TryGetBrowserDomain
; Params: (none)
; Returns: (see body) — behavior unchanged.
; Description: retrieves – does string/regex processing
; Notes: Documentation added 2025-09-13. No code changes.
;------------------------------------------------------------------------------
TryGetBrowserDomain() {
    try {
        ; Get window title which often contains the URL or domain
        windowTitle := WinGetTitle("A")
        
        ; Try to extract domain from common browser title patterns
        ; Chrome: "Page Title - Google Chrome"
        ; Firefox: "Page Title - Mozilla Firefox"  
        ; Edge: "Page Title - Microsoft Edge"
        
        ; Look for common URL patterns in title
        if (RegExMatch(windowTitle, "i)https?://([^/\s]+)", &match)) {
            domain := match[1]
            ; Clean up common prefixes
            domain := RegExReplace(domain, "i)^www\.", "")
            return domain
        }
        
        ; Try to detect from clipboard if user recently copied URL
        ; (This is a fallback method)
        clipContent := A_Clipboard
        if (RegExMatch(clipContent, "i)https?://([^/\s]+)", &match)) {
            domain := match[1]
            domain := RegExReplace(domain, "i)^www\.", "")
            ; Only return if clipboard content is recent-ish (basic heuristic)
            if (StrLen(clipContent) < 200) {
                return domain
            }
        }
        
        return ""
    } catch {
        return ""
    }
}

; Show context-aware menu
;------------------------------------------------------------------------------
; Function: ShowContextMenu
; Params: *
; Returns: (see body) — behavior unchanged.
; Description: performs its core task the menu
; Notes: Documentation added 2025-09-13. No code changes.
;------------------------------------------------------------------------------
ShowContextMenu(*) {
    global menuItems, categories
    
    currentContext := GetCurrentContext()
    
    ; Check if context category exists
    contextExists := HasValue(categories, currentContext)
    
    if (contextExists) {
        ; Show context-specific menu
        ShowContextSpecificMenu(currentContext)
    } else {
        ; Show regular menu with option to create context
        ShowMenuWithContextOptions(currentContext)
    }
}

; Show menu filtered to specific context
;------------------------------------------------------------------------------
; Function: ShowContextSpecificMenu
; Params: contextKey
; Returns: (see body) — behavior unchanged.
; Description: performs its core task the menu – builds or updates menus
; Notes: Documentation added 2025-09-13. No code changes.
;------------------------------------------------------------------------------
ShowContextSpecificMenu(contextKey) {
    global menuItems
    
    ; Create context menu
    ContextMenu := Menu()
    
    ; Add header
    ContextMenu.Add("📱 " . contextKey . " Context", (*) => {})
    ContextMenu.Disable("📱 " . contextKey . " Context")
    ContextMenu.Add()
    
    ; Find items for this context
    contextItems := []
    for item in menuItems {
        if (item.HasOwnProp("category") && item.category = contextKey) {
            contextItems.Push(item)
        }
    }
    
    if (contextItems.Length > 0) {
        for item in contextItems {
            ; Handle separators in context menu
            if (item.type = "separator") {
                ContextMenu.Add()
            } else {
                ContextMenu.Add(item.displayName, CreateMenuItemHandler(item.id))
            }
        }
        ContextMenu.Add()
    } else {
        ContextMenu.Add("(No items in this context)", (*) => {})
        ContextMenu.Disable("(No items in this context)")
        ContextMenu.Add()
    }
    
    ; Add management options
    ContextMenu.Add("➕ Add Item Here", (*) => AddToCurrentContext())
    ContextMenu.Add("⚙️ Manage Categories", (*) => ShowMyMenu())
    ContextMenu.Add("🌐 Show All Items", (*) => ShowMyMenu())
    
    ContextMenu.Show()
}

; Show regular menu with context creation options
;------------------------------------------------------------------------------
; Function: ShowMenuWithContextOptions
; Params: contextKey
; Returns: (see body) — behavior unchanged.
; Description: performs its core task the menu – builds or updates menus; shows message boxes
; Notes: Documentation added 2025-09-13. No code changes.
;------------------------------------------------------------------------------
ShowMenuWithContextOptions(contextKey) {
    global MyMenu
    
    ; Create enhanced menu
    EnhancedMenu := Menu()
    
    ; Add context creation options
    EnhancedMenu.Add("📱 Create '" . contextKey . "' Context", (*) => CreateContextCategory())
    EnhancedMenu.Add()
    
    ; Add regular menu items by copying from MyMenu
    ; (Since we can't easily clone menus, show regular menu with message)
    result := MsgBox("No context category found for '" . contextKey . "'`n`nOptions:`n• Create context category (Ctrl+Alt+N)`n• Add item to new context (Ctrl+Alt+A)`n• Show full menu", "Context Menu", 3)
    
    if (result = "Yes") {
        CreateContextCategory()
    } else if (result = "No") {
        AddToCurrentContext()
    } else if (result = "Cancel") {
        ShowMyMenu()
    }
}

; Create or switch to context category
;------------------------------------------------------------------------------
; Function: CreateContextCategory
; Params: *
; Returns: (see body) — behavior unchanged.
; Description: builds the categories – shows message boxes
; Notes: Documentation added 2025-09-13. No code changes.
;------------------------------------------------------------------------------
CreateContextCategory(*) {
    global categories
    
    currentContext := GetCurrentContext()
    
    ; Check if context already exists
    if (HasValue(categories, currentContext)) {
        MsgBox("Context category '" . currentContext . "' already exists!", "Context Exists", "OK Iconi")
        ShowContextSpecificMenu(currentContext)
        return
    }
    
    ; Add context to categories
    categories.Push(currentContext)
    
    if (SaveCategories()) {
        BuildMenu()
        UpdateTrayTooltip()
        
        successMsg := "✅ CONTEXT CATEGORY CREATED!`n`n"
        successMsg .= "New context: " . currentContext . "`n"
        successMsg .= "App: " . WinGetTitle("A") . "`n`n"
        successMsg .= "You can now add items to this context using Ctrl+Alt+A"
        
        MsgBox(successMsg, "Context Created")
        
        ; Offer to add first item
        result := MsgBox("Would you like to add the first item to this context?", "Add Item", "YesNo")
        if (result = "Yes") {
            AddToCurrentContext()
        }
    } else {
        categories.Pop() ; Remove if save failed
        MsgBox("❌ Failed to save context category!", "Save Failed", "OK Iconx")
    }
}

; Add item to current context
;------------------------------------------------------------------------------
; Function: AddToCurrentContext
; Params: *
; Returns: (see body) — behavior unchanged.
; Description: performs its core task the contexts – shows message boxes
; Notes: Documentation added 2025-09-13. No code changes.
;------------------------------------------------------------------------------
AddToCurrentContext(*) {
    global menuItems
    
    currentContext := GetCurrentContext()
    
    ; Ensure context category exists
    if (!HasValue(categories, currentContext)) {
        result := MsgBox("Context category '" . currentContext . "' doesn't exist.`n`nCreate it now?", "Create Context", "YesNo")
        if (result = "Yes") {
            CreateContextCategory()
            return ; CreateContextCategory will offer to add item
        } else {
            return
        }
    }
    
    ; Show item type selection
    itemType := ShowItemTypeSelector("Add Item to " . currentContext)
    if (itemType = "") {
        return
    }
    
    ; Handle different item types
    switch itemType {
        case "folder":
            AddContextFolder(currentContext)
        case "file":
            AddContextFile(currentContext)
        case "website":
            AddContextWebsite(currentContext)
        case "email":
            AddContextEmail(currentContext)
        case "note":
            AddContextNote(currentContext)
        case "keystroke":
            AddContextKeystroke(currentContext)
        case "separator":
            AddContextSeparator(currentContext)
    }
}

; Show item type selector dialog (UPDATED with separator option)
;------------------------------------------------------------------------------
; Function: ShowItemTypeSelector
; Params: title
; Returns: (see body) — behavior unchanged.
; Description: Create item type selection GUI
; Notes: Documentation added 2025-09-13. No code changes.
;------------------------------------------------------------------------------
ShowItemTypeSelector(title) {
    ; Create item type selection GUI
    typeGui := Gui("", title)
    
    WFX_AppIconApply(typeGui)
    
    ; Add instruction
    typeGui.Add("Text", "x10 y10 w300", "Select the type of item to add:")
    
    ; Add buttons for each type including separator
    folderBtn := typeGui.Add("Button", "x10 y40 w140 h30", "📁 &Folder")
    fileBtn := typeGui.Add("Button", "x160 y40 w140 h30", "📄 &File")
    websiteBtn := typeGui.Add("Button", "x10 y80 w140 h30", "🌐 &Website")
    emailBtn := typeGui.Add("Button", "x160 y80 w140 h30", "✉️ &Email")
    noteBtn := typeGui.Add("Button", "x10 y120 w140 h30", "📝 &Note")
    keystrokeBtn := typeGui.Add("Button", "x160 y120 w140 h30", "⌨️ &Keystroke")
    separatorBtn := typeGui.Add("Button", "x10 y160 w140 h30", "➖ &Separator")
    
    cancelBtn := typeGui.Add("Button", "x160 y200 w80 h30", "&Cancel")
    
    selectedType := ""
    
    ; Event handlers
    folderBtn.OnEvent("Click", (*) => (selectedType := "folder", typeGui.Destroy()))
    fileBtn.OnEvent("Click", (*) => (selectedType := "file", typeGui.Destroy()))
    websiteBtn.OnEvent("Click", (*) => (selectedType := "website", typeGui.Destroy()))
    emailBtn.OnEvent("Click", (*) => (selectedType := "email", typeGui.Destroy()))
    noteBtn.OnEvent("Click", (*) => (selectedType := "note", typeGui.Destroy()))
    keystrokeBtn.OnEvent("Click", (*) => (selectedType := "keystroke", typeGui.Destroy()))
    separatorBtn.OnEvent("Click", (*) => (selectedType := "separator", typeGui.Destroy()))
    cancelBtn.OnEvent("Click", (*) => (selectedType := "", typeGui.Destroy()))
    
    typeGui.OnEvent("Close", (*) => (selectedType := "", typeGui.Destroy()))
    typeGui.OnEvent("Escape", (*) => (selectedType := "", typeGui.Destroy()))
    
    ; Show dialog (increased height for separator button)
    typeGui.Show("w320 h250")
    WinWaitClose(typeGui.Hwnd)
    
    return selectedType
}

; Context-specific item creation functions
;------------------------------------------------------------------------------
; Function: AddContextFolder
; Params: contextKey
; Returns: (see body) — behavior unchanged.
; Description: performs its core task the contexts – shows message boxes; does string/regex processing
; Notes: Documentation added 2025-09-13. No code changes.
;------------------------------------------------------------------------------
AddContextFolder(contextKey) {
    global menuItems
    
    customName := InputBox("Enter a name for this folder item:", "Folder Name")
    if (customName.Result != "OK" || customName.Value = "")
        return
        
    folderPath := DirSelect("*", 0, "Select a folder:")
    if (folderPath = "")
        return

    newItem := {
        type: "folder", 
        name: "Open: " . folderPath,
        displayName: Trim(customName.Value),
        path: folderPath, 
        id: GetNextId(),
        category: contextKey
    }
    
    menuItems.Push(newItem)
    
    if (SaveData()) {
        BuildMenu()
        UpdateTrayTooltip()
        MsgBox("✅ Folder '" . newItem.displayName . "' added to '" . contextKey . "'!", "Success")
    } else {
        menuItems.Pop()
        MsgBox("❌ Failed to save folder item!", "Save Failed", "OK Iconx")
    }
}

;------------------------------------------------------------------------------
; Function: AddContextFile
; Params: contextKey
; Returns: (see body) — behavior unchanged.
; Description: performs its core task the contexts – shows message boxes; does string/regex processing
; Notes: Documentation added 2025-09-13. No code changes.
;------------------------------------------------------------------------------
AddContextFile(contextKey) {
    global menuItems
    
    customName := InputBox("Enter a name for this file item:", "File Name")
    if (customName.Result != "OK" || customName.Value = "")
        return
    
    filePath := FileSelect(1, "", "Select a file:", "All Files (*.*)")
    if (filePath = "")
        return

    newItem := {
        type: "file", 
        name: "File: " . filePath,
        displayName: Trim(customName.Value),
        path: filePath, 
        id: GetNextId(),
        category: contextKey
    }
    
    menuItems.Push(newItem)
    
    if (SaveData()) {
        BuildMenu()
        UpdateTrayTooltip()
        MsgBox("✅ File '" . newItem.displayName . "' added to '" . contextKey . "'!", "Success")
    } else {
        menuItems.Pop()
        MsgBox("❌ Failed to save file item!", "Save Failed", "OK Iconx")
    }
}

;------------------------------------------------------------------------------
; Function: AddContextWebsite
; Params: contextKey
; Returns: (see body) — behavior unchanged.
; Description: performs its core task the contexts – shows message boxes; does string/regex processing
; Notes: Documentation added 2025-09-13. No code changes.
;------------------------------------------------------------------------------
AddContextWebsite(contextKey) {
    global menuItems
    
    customName := InputBox("Enter a name for this website item:", "Website Name")
    if (customName.Result != "OK" || customName.Value = "")
        return
    
    websiteUrl := InputBox("Enter the website URL:", "Website URL")
    if (websiteUrl.Result != "OK" || websiteUrl.Value = "")
        return

    url := websiteUrl.Value
    if (!RegExMatch(url, "^https?://"))
        url := "http://" . url

    newItem := {
        type: "website", 
        name: "Web: " . websiteUrl.Value,
        displayName: Trim(customName.Value),
        path: url, 
        id: GetNextId(),
        category: contextKey
    }
    
    menuItems.Push(newItem)
    
    if (SaveData()) {
        BuildMenu()
        UpdateTrayTooltip()
        MsgBox("✅ Website '" . newItem.displayName . "' added to '" . contextKey . "'!", "Success")
    } else {
        menuItems.Pop()
        MsgBox("❌ Failed to save website item!", "Save Failed", "OK Iconx")
    }
}

;------------------------------------------------------------------------------
; Function: AddContextEmail
; Params: contextKey
; Returns: (see body) — behavior unchanged.
; Description: performs its core task the contexts – shows message boxes; does string/regex processing
; Notes: Documentation added 2025-09-13. No code changes.
;------------------------------------------------------------------------------
AddContextEmail(contextKey) {
    global menuItems
    
    customName := InputBox("Enter a name for this email item:", "Email Name")
    if (customName.Result != "OK" || customName.Value = "")
        return
    
    recipient := InputBox("Enter the email recipient:", "Email Recipient")
    if (recipient.Result != "OK" || recipient.Value = "")
        return
        
    subject := InputBox("Enter the email subject (optional):", "Email Subject")
    subjectText := (subject.Result = "OK") ? subject.Value : ""
    
    body := InputBox("Enter the email body (optional):", "Email Body")
    bodyText := (body.Result = "OK") ? body.Value : ""

    newItem := {
        type: "email", 
        name: "Email: " . recipient.Value,
        displayName: Trim(customName.Value),
        path: "mailto:" . recipient.Value . "?subject=" . UrlEncode(subjectText) . "&body=" . UrlEncode(bodyText),
        id: GetNextId(),
        category: contextKey
    }
    
    menuItems.Push(newItem)
    
    if (SaveData()) {
        BuildMenu()
        UpdateTrayTooltip()
        MsgBox("✅ Email '" . newItem.displayName . "' added to '" . contextKey . "'!", "Success")
    } else {
        menuItems.Pop()
        MsgBox("❌ Failed to save email item!", "Save Failed", "OK Iconx")
    }
}

;------------------------------------------------------------------------------
; Function: AddContextNote
; Params: contextKey
; Returns: (see body) — behavior unchanged.
; Description: performs its core task the contexts – shows message boxes; does string/regex processing
; Notes: Documentation added 2025-09-13. No code changes.
;------------------------------------------------------------------------------
AddContextNote(contextKey) {
    global menuItems
    
    customName := InputBox("Enter a name for this note:", "Note Name")
    if (customName.Result != "OK" || customName.Value = "")
        return
        
    noteContent := ShowNoteEditor("Create New Note", "")
    if (noteContent = "")
        return

    newItem := {
        type: "note", 
        name: "Note: " . Trim(customName.Value),
        displayName: Trim(customName.Value),
        path: noteContent, 
        id: GetNextId(),
        category: contextKey
    }
    
    menuItems.Push(newItem)
    
    if (SaveData()) {
        BuildMenu()
        UpdateTrayTooltip()
        MsgBox("✅ Note '" . newItem.displayName . "' added to '" . contextKey . "'!", "Success")
    } else {
        menuItems.Pop()
        MsgBox("❌ Failed to save note item!", "Save Failed", "OK Iconx")
    }
}

;------------------------------------------------------------------------------
; Function: AddContextKeystroke
; Params: contextKey
; Returns: (see body) — behavior unchanged.
; Description: performs its core task the contexts – shows message boxes; does string/regex processing
; Notes: Documentation added 2025-09-13. No code changes.
;------------------------------------------------------------------------------
AddContextKeystroke(contextKey) {
    global menuItems
    
    customName := InputBox("Enter a name for this keystroke sequence:", "Keystroke Name")
    if (customName.Result != "OK" || customName.Value = "")
        return
    
    ; Show keystroke builder dialog
    keystrokeSequence := ShowKeystrokeBuilder("Create Keystroke Sequence")
    if (keystrokeSequence = "")
        return

    newItem := {
        type: "keystroke", 
        name: "Keys: " . keystrokeSequence,
        displayName: Trim(customName.Value),
        path: keystrokeSequence, 
        id: GetNextId(),
        category: contextKey
    }
    
    menuItems.Push(newItem)
    
    if (SaveData()) {
        BuildMenu()
        UpdateTrayTooltip()
        MsgBox("✅ Keystroke '" . newItem.displayName . "' added to '" . contextKey . "'!", "Success")
    } else {
        menuItems.Pop()
        MsgBox("❌ Failed to save keystroke item!", "Save Failed", "OK Iconx")
    }
}

; Add separator to context (Fix B: position-aware insertion)
;------------------------------------------------------------------------------
; Function: AddContextSeparator
; Params: contextKey
; Returns: (none)
; Description: Inserts a separator into contextKey's items at a user-chosen
;   position rather than always appending to the end of the global array.
; Notes: Fix B applied 2025 — replaced Push() with InsertSeparatorAtPosition().
;------------------------------------------------------------------------------
AddContextSeparator(contextKey) {
    global menuItems

    insertIndex := ChooseSeparatorInsertPosition(contextKey)
    if (insertIndex = -1)
        return   ; User cancelled

    newItem := {
        type: "separator",
        name: "Separator",
        displayName: "--- Separator ---",
        path: "",
        id: GetNextId(),
        category: contextKey
    }

    menuItems.InsertAt(insertIndex, newItem)

    if (SaveData()) {
        BuildMenu()
        UpdateTrayTooltip()
        MsgBox("✅ Separator added to '" . contextKey . "'!", "Success")
    } else {
        menuItems.RemoveAt(insertIndex)
        MsgBox("❌ Failed to save separator!", "Save Failed", "OK Iconx")
    }
}

; Keystroke sequence builder dialog
;------------------------------------------------------------------------------
; Function: ShowKeystrokeBuilder
; Params: title
; Returns: (see body) — behavior unchanged.
; Description: Create keystroke builder GUI
; Notes: Documentation added 2025-09-13. No code changes.
;------------------------------------------------------------------------------
ShowKeystrokeBuilder(title) {
    ; Create keystroke builder GUI
    keystrokeGui := Gui("+Resize -MaximizeBox", title)
    
    WFX_AppIconApply(keystrokeGui)
    
    ; Add instructions
    keystrokeGui.Add("Text", "x10 y10 w480", "Build a keystroke sequence. Use AutoHotkey syntax:")
    keystrokeGui.Add("Text", "x10 y30 w480", "Examples: ^s (Ctrl+S), {F5} (F5 key), ^{Home} (Ctrl+Home), Hello World (text)")
    
    ; Add common modifiers section
    keystrokeGui.Add("Text", "x10 y60 w200", "Common Modifiers:")
    ctrlCheck := keystrokeGui.Add("CheckBox", "x10 y80 w80 h20", "Ctrl (^)")
    altCheck := keystrokeGui.Add("CheckBox", "x100 y80 w80 h20", "Alt (!)")
    shiftCheck := keystrokeGui.Add("CheckBox", "x190 y80 w80 h20", "Shift (+)")
    winCheck := keystrokeGui.Add("CheckBox", "x280 y80 w100 h20", "Win (#)")
    
    ; Add key selection
    keystrokeGui.Add("Text", "x10 y110 w100", "Key or Text:")
    keyEdit := keystrokeGui.Add("Edit", "x10 y130 w200 h25")
    
    ; Add common keys dropdown
    keystrokeGui.Add("Text", "x220 y110 w150", "Or select common key:")
    commonKeys := [
        "", "s", "c", "v", "x", "z", "y", "a", "Home", "End", "PageUp", "PageDown",
        "Up", "Down", "Left", "Right", "Enter", "Tab", "Escape", "Backspace", "Delete",
        "F1", "F2", "F3", "F4", "F5", "F6", "F7", "F8", "F9", "F10", "F11", "F12"
    ]
    keyDropdown := keystrokeGui.Add("DropDownList", "x220 y130 w150 h200", commonKeys)
    
    ; Add preview
    keystrokeGui.Add("Text", "x10 y170 w100", "Preview:")
    previewEdit := keystrokeGui.Add("Edit", "x10 y190 w460 h25 ReadOnly +Border")
    
    ; Add examples
    keystrokeGui.Add("Text", "x10 y230 w460", "Examples: ^s = Ctrl+S, !{F4} = Alt+F4, {F5} = F5, Hello = types 'Hello'")
    
    ; Add buttons
    okBtn := keystrokeGui.Add("Button", "x320 y260 w70 h30 Default", "&OK")
    cancelBtn := keystrokeGui.Add("Button", "x400 y260 w70 h30", "&Cancel")
    
    dialogResult := ""
    
    ; Function to update preview
    UpdateKeystrokePreview() {
        modifiers := ""
        if (ctrlCheck.Value) modifiers .= "^"
        if (altCheck.Value) modifiers .= "!"
        if (shiftCheck.Value) modifiers .= "+"
        if (winCheck.Value) modifiers .= "#"
        
        key := Trim(keyEdit.Text)
        if (key = "" && keyDropdown.Value > 1) {
            key := commonKeys[keyDropdown.Value]
        }
        
        ; Format key if it's a special key
        if (key != "" && StrLen(key) > 1 && !RegExMatch(key, "^[a-zA-Z0-9]$")) {
            if (!InStr(key, "{") && !InStr(key, "}")) {
                key := "{" . key . "}"
            }
        }
        
        preview := modifiers . key
        previewEdit.Text := preview
    }
    
    ; Event handlers
    ctrlCheck.OnEvent("Click", (*) => UpdateKeystrokePreview())
    altCheck.OnEvent("Click", (*) => UpdateKeystrokePreview())
    shiftCheck.OnEvent("Click", (*) => UpdateKeystrokePreview())
    winCheck.OnEvent("Click", (*) => UpdateKeystrokePreview())
    keyEdit.OnEvent("Change", (*) => UpdateKeystrokePreview())
    keyDropdown.OnEvent("Change", (*) => UpdateKeystrokePreview())
    
    okBtn.OnEvent("Click", OKKeystrokeHandler)
    cancelBtn.OnEvent("Click", (*) => (dialogResult := "", keystrokeGui.Destroy()))
    keystrokeGui.OnEvent("Close", (*) => (dialogResult := "", keystrokeGui.Destroy()))
    keystrokeGui.OnEvent("Escape", (*) => (dialogResult := "", keystrokeGui.Destroy()))
    
    OKKeystrokeHandler(*) {
        sequence := Trim(previewEdit.Text)
        if (sequence = "") {
            MsgBox("Please enter or build a keystroke sequence.", "Empty Sequence", "OK Icon!")
            return
        }
        dialogResult := sequence
        keystrokeGui.Destroy()
    }
    
    ; Show dialog
    keystrokeGui.Show("w490 h310")
    
    ; Initial preview update
    UpdateKeystrokePreview()
    
    ; Wait for dialog to close
    WinWaitClose(keystrokeGui.Hwnd)
    
    return dialogResult
}

; Enhanced Hotkey Builder Dialog with checkboxes and special key support
;------------------------------------------------------------------------------
; Function: ShowHotkeyBuilder
; Params: title, initialHotkey := ""
; Returns: (see body) — behavior unchanged.
; Description: builds – creates or updates a GUI dialog; shows message boxes; does string/regex processing
; Notes: Documentation added 2025-09-13. No code changes.
;------------------------------------------------------------------------------
ShowHotkeyBuilder(title, initialHotkey := "") {
    builderGui := Gui("", title)
    
    WFX_AppIconApply(builderGui)
    
    ; Add instruction
    builderGui.Add("Text", "x10 y10 w480", "Select modifier keys and choose the main key:")
    
    ; Add modifier selection method
    builderGui.Add("Text", "x10 y30 w150", "Modifier Keys - Choose method:")
    
    ; Radio buttons for modifier selection method
    checkModsRadio := builderGui.Add("Radio", "x10 y50 w120 h20 Checked Group", "Check individual keys:")
    selectModsRadio := builderGui.Add("Radio", "x140 y50 w150 h20", "Select combination:")
    
    ; Individual modifier checkboxes
    winCheck := builderGui.Add("CheckBox", "x10 y75 w100 h20", "Windows Key (#)")
    ctrlCheck := builderGui.Add("CheckBox", "x120 y75 w100 h20", "Ctrl Key (^)")
    altCheck := builderGui.Add("CheckBox", "x230 y75 w100 h20", "Alt Key (!)")
    shiftCheck := builderGui.Add("CheckBox", "x340 y75 w100 h20", "Shift Key (+)")
    appsCheck := builderGui.Add("CheckBox", "x10 y95 w150 h20", "Applications Key (Menu)")
    
    ; Dropdown for modifier combinations
    modifierCombos := [
        "None",
        "Ctrl (^)",
        "Alt (!)",
        "Shift (+)",
        "Windows (#)",
        "Applications Key",
        "Ctrl+Alt (^!)",
        "Ctrl+Shift (^+)",
        "Ctrl+Windows (^#)",
        "Alt+Shift (!+)",
        "Alt+Windows (!#)",
        "Shift+Windows (+#)",
        "Ctrl+Alt+Shift (^!+)",
        "Ctrl+Alt+Windows (^!#)",
        "Ctrl+Shift+Windows (^+#)",
        "Alt+Shift+Windows (!+#)",
        "Ctrl+Alt+Shift+Windows (^!+#)"
    ]
    
    modifierDropdown := builderGui.Add("DropDownList", "x300 y50 w180 h200 Disabled", modifierCombos)
    
    ; Initialize all checkboxes as unchecked first
    winCheck.Value := 0
    ctrlCheck.Value := 0
    altCheck.Value := 0
    shiftCheck.Value := 0
    appsCheck.Value := 0
    
    ; Parse initial hotkey if provided and set checkbox states
    mainKey := ""
    if (initialHotkey != "") {
        ; Check if it's an Applications key combination
        if (InStr(initialHotkey, "AppsKey") > 0) {
            appsCheck.Value := 1
            ; Disable other modifiers when Apps key is selected
            winCheck.Enabled := false
            ctrlCheck.Enabled := false
            altCheck.Enabled := false
            shiftCheck.Enabled := false
        } else {
            ; Parse regular modifiers
            if (InStr(initialHotkey, "#") > 0) {
                winCheck.Value := 1
            }
            if (InStr(initialHotkey, "^") > 0) {
                ctrlCheck.Value := 1
            }
            if (InStr(initialHotkey, "!") > 0) {
                altCheck.Value := 1
            }
            if (InStr(initialHotkey, "+") > 0) {
                shiftCheck.Value := 1
            }
            
            ; If any regular modifier is set, disable Apps key
            if (winCheck.Value || ctrlCheck.Value || altCheck.Value || shiftCheck.Value) {
                appsCheck.Enabled := false
            }
        }
        
        ; Extract main key by removing all modifiers
        mainKey := initialHotkey
        mainKey := StrReplace(mainKey, "#", "")
        mainKey := StrReplace(mainKey, "^", "")
        mainKey := StrReplace(mainKey, "!", "")
        mainKey := StrReplace(mainKey, "+", "")
        mainKey := StrReplace(mainKey, "AppsKey & ", "")
    }
    
    ; Add main key selection options
    builderGui.Add("Text", "x10 y125 w150", "Main Key - Choose method:")
    
    ; Radio buttons for input method (moved down further)
    typeRadio := builderGui.Add("Radio", "x10 y145 w100 h20 Checked Group", "Type key:")
    selectRadio := builderGui.Add("Radio", "x120 y145 w100 h20", "Select from list:")
    
    ; Text input for manual entry (moved down)
    mainKeyEdit := builderGui.Add("Edit", "x10 y170 w100 h25", mainKey)
    
    ; Dropdown for special keys (moved down)
    specialKeys := [
        "a", "b", "c", "d", "e", "f", "g", "h", "i", "j", "k", "l", "m", 
        "n", "o", "p", "q", "r", "s", "t", "u", "v", "w", "x", "y", "z",
        "1", "2", "3", "4", "5", "6", "7", "8", "9", "0",
        "F1", "F2", "F3", "F4", "F5", "F6", "F7", "F8", "F9", "F10", "F11", "F12",
        "Space", "Tab", "Enter", "Escape", "Backspace", "Delete",
        "Home", "End", "PageUp", "PageDown", "Up", "Down", "Left", "Right",
        "Insert", "PrintScreen", "Pause", "ScrollLock", "NumLock", "CapsLock",
        "NumpadAdd", "NumpadSub", "NumpadMult", "NumpadDiv", "NumpadEnter",
        "Numpad0", "Numpad1", "Numpad2", "Numpad3", "Numpad4", 
        "Numpad5", "Numpad6", "Numpad7", "Numpad8", "Numpad9"
    ]
    
    keyDropdown := builderGui.Add("DropDownList", "x120 y170 w150 h200 Disabled", specialKeys)
    
    ; Check if main key is in the special keys list and set up initial state
    foundInList := false
    if (mainKey != "") {
        for i, key in specialKeys {
            if (key = mainKey) {
                selectRadio.Value := 1
                typeRadio.Value := 0
                keyDropdown.Choose(i)
                keyDropdown.Enabled := true
                mainKeyEdit.Enabled := false
                foundInList := true
                break
            }
        }
    }
    
    ; Add help text (moved down and updated)
    builderGui.Add("Text", "x280 y145 w200", "Common keys: Space, Tab, Enter, F1-F12, Home, End, etc.")
    
    ; Add preview (moved down)
    builderGui.Add("Text", "x10 y205 w100", "Preview:")
    previewLabel := builderGui.Add("Edit", "x10 y225 w460 h25 ReadOnly +Border")
    
    ; Add buttons (moved down)
    okBtn := builderGui.Add("Button", "x350 y260 w60 h30 Default", "&OK")
    cancelBtn := builderGui.Add("Button", "x420 y260 w60 h30", "&Cancel")
    
    dialogResult := ""
    
    ; Function to get current modifiers based on selection method
    GetCurrentModifiers() {
        if (checkModsRadio.Value) {
            ; Use individual checkboxes
            modifiers := ""
            if (winCheck.Value) {
                modifiers .= "#"
            }
            if (ctrlCheck.Value) {
                modifiers .= "^"
            }
            if (altCheck.Value) {
                modifiers .= "!"
            }
            if (shiftCheck.Value) {
                modifiers .= "+"
            }
            return {modifiers: modifiers, isAppsKey: appsCheck.Value}
        } else {
            ; Use dropdown selection
            selectedIndex := modifierDropdown.Value
            if (selectedIndex <= 0 || selectedIndex > modifierCombos.Length) {
                return {modifiers: "", isAppsKey: false}
            }
            
            selectedCombo := modifierCombos[selectedIndex]
            
            if (selectedCombo = "None") {
                return {modifiers: "", isAppsKey: false}
            } else if (selectedCombo = "Applications Key") {
                return {modifiers: "", isAppsKey: true}
            } else if (selectedCombo = "Ctrl (^)") {
                return {modifiers: "^", isAppsKey: false}
            } else if (selectedCombo = "Alt (!)") {
                return {modifiers: "!", isAppsKey: false}
            } else if (selectedCombo = "Shift (+)") {
                return {modifiers: "+", isAppsKey: false}
            } else if (selectedCombo = "Windows (#)") {
                return {modifiers: "#", isAppsKey: false}
            } else if (selectedCombo = "Ctrl+Alt (^!)") {
                return {modifiers: "^!", isAppsKey: false}
            } else if (selectedCombo = "Ctrl+Shift (^+)") {
                return {modifiers: "^+", isAppsKey: false}
            } else if (selectedCombo = "Ctrl+Windows (^#)") {
                return {modifiers: "^#", isAppsKey: false}
            } else if (selectedCombo = "Alt+Shift (!+)") {
                return {modifiers: "!+", isAppsKey: false}
            } else if (selectedCombo = "Alt+Windows (!#)") {
                return {modifiers: "!#", isAppsKey: false}
            } else if (selectedCombo = "Shift+Windows (+#)") {
                return {modifiers: "+#", isAppsKey: false}
            } else if (selectedCombo = "Ctrl+Alt+Shift (^!+)") {
                return {modifiers: "^!+", isAppsKey: false}
            } else if (selectedCombo = "Ctrl+Alt+Windows (^!#)") {
                return {modifiers: "^!#", isAppsKey: false}
            } else if (selectedCombo = "Ctrl+Shift+Windows (^+#)") {
                return {modifiers: "^+#", isAppsKey: false}
            } else if (selectedCombo = "Alt+Shift+Windows (!+#)") {
                return {modifiers: "!+#", isAppsKey: false}
            } else if (selectedCombo = "Ctrl+Alt+Shift+Windows (^!+#)") {
                return {modifiers: "^!+#", isAppsKey: false}
            }
            
            return {modifiers: "", isAppsKey: false}
        }
    }
    
    ; Function to get current main key based on selection method
    GetCurrentMainKey() {
        if (typeRadio.Value) {
            return Trim(mainKeyEdit.Text)
        } else {
            selectedIndex := keyDropdown.Value
            if (selectedIndex > 0 && selectedIndex <= specialKeys.Length) {
                return specialKeys[selectedIndex]
            }
            return ""
        }
    }
    
    ; Function to update preview
    UpdatePreview() {
        modInfo := GetCurrentModifiers()
        currentKey := GetCurrentMainKey()
        
        ; Handle Applications key specially
        if (modInfo.isAppsKey) {
            if (modInfo.modifiers != "" || currentKey != "") {
                fullHotkey := "AppsKey & " . modInfo.modifiers . currentKey
            } else {
                fullHotkey := "AppsKey"
            }
        } else {
            fullHotkey := modInfo.modifiers . currentKey
        }
        
        previewLabel.Text := fullHotkey
    }
    
    ; Define event handler functions
    UpdatePreviewHandler(*) {
        UpdatePreview()
    }
    
    ; Modifier selection method handlers
    CheckModsRadioHandler(*) {
        ; Enable checkboxes, disable dropdown
        winCheck.Enabled := !appsCheck.Value
        ctrlCheck.Enabled := !appsCheck.Value
        altCheck.Enabled := !appsCheck.Value
        shiftCheck.Enabled := !appsCheck.Value
        appsCheck.Enabled := !(winCheck.Value || ctrlCheck.Value || altCheck.Value || shiftCheck.Value)
        modifierDropdown.Enabled := false
        UpdatePreview()
    }
    
    SelectModsRadioHandler(*) {
        ; Disable checkboxes, enable dropdown
        winCheck.Enabled := false
        ctrlCheck.Enabled := false
        altCheck.Enabled := false
        shiftCheck.Enabled := false
        appsCheck.Enabled := false
        modifierDropdown.Enabled := true
        modifierDropdown.Focus()
        UpdatePreview()
    }
    
    ; Applications key mutual exclusivity handlers
    AppsCheckHandler(*) {
        if (appsCheck.Value) {
            ; Apps key checked - disable and uncheck other modifiers
            winCheck.Value := 0
            ctrlCheck.Value := 0
            altCheck.Value := 0
            shiftCheck.Value := 0
            winCheck.Enabled := false
            ctrlCheck.Enabled := false
            altCheck.Enabled := false
            shiftCheck.Enabled := false
        } else {
            ; Apps key unchecked - enable other modifiers
            winCheck.Enabled := true
            ctrlCheck.Enabled := true
            altCheck.Enabled := true
            shiftCheck.Enabled := true
        }
        UpdatePreview()
    }
    
    RegularModifierHandler(*) {
        ; Check if any regular modifier is now checked
        if (winCheck.Value || ctrlCheck.Value || altCheck.Value || shiftCheck.Value) {
            ; Disable and uncheck Apps key
            appsCheck.Value := 0
            appsCheck.Enabled := false
        } else {
            ; No regular modifiers checked - enable Apps key
            appsCheck.Enabled := true
        }
        UpdatePreview()
    }
    
    TypeRadioHandler(*) {
        mainKeyEdit.Enabled := true
        keyDropdown.Enabled := false
        mainKeyEdit.Focus()
        UpdatePreview()
    }
    
    SelectRadioHandler(*) {
        mainKeyEdit.Enabled := false
        keyDropdown.Enabled := true
        keyDropdown.Focus()
        UpdatePreview()
    }
    
    OKBuilderHandler(*) {
        currentKey := GetCurrentMainKey()
        if (currentKey = "") {
            MsgBox("Please enter or select a main key.", "Missing Main Key", "OK Icon!")
            if (typeRadio.Value) {
                mainKeyEdit.Focus()
            } else {
                keyDropdown.Focus()
            }
            return
        }
        
        ; Build the hotkey string using the same logic as UpdatePreview
        modInfo := GetCurrentModifiers()
        
        ; Handle Applications key specially
        if (modInfo.isAppsKey) {
            if (modInfo.modifiers != "" || currentKey != "") {
                dialogResult := "AppsKey & " . modInfo.modifiers . currentKey
            } else {
                dialogResult := "AppsKey"
            }
        } else {
            dialogResult := modInfo.modifiers . currentKey
        }
        
        builderGui.Destroy()
    }
    
    CancelBuilderHandler(*) {
        dialogResult := ""
        builderGui.Destroy()
    }
    
    CloseBuilderHandler(*) {
        dialogResult := ""
        builderGui.Destroy()
    }
    
    ; Set up event handlers
    ; Modifier selection method handlers
    checkModsRadio.OnEvent("Click", CheckModsRadioHandler)
    selectModsRadio.OnEvent("Click", SelectModsRadioHandler)
    modifierDropdown.OnEvent("Change", UpdatePreviewHandler)
    
    ; Individual modifier checkbox handlers (with mutual exclusivity)
    winCheck.OnEvent("Click", RegularModifierHandler)
    ctrlCheck.OnEvent("Click", RegularModifierHandler)
    altCheck.OnEvent("Click", RegularModifierHandler)
    shiftCheck.OnEvent("Click", RegularModifierHandler)
    appsCheck.OnEvent("Click", AppsCheckHandler)
    
    ; Main key selection handlers
    mainKeyEdit.OnEvent("Change", UpdatePreviewHandler)
    keyDropdown.OnEvent("Change", UpdatePreviewHandler)
    
    ; Radio button handlers for main key selection
    typeRadio.OnEvent("Click", TypeRadioHandler)
    selectRadio.OnEvent("Click", SelectRadioHandler)
    
    ; Button handlers
    okBtn.OnEvent("Click", OKBuilderHandler)
    cancelBtn.OnEvent("Click", CancelBuilderHandler)
    
    ; Window close handlers
    builderGui.OnEvent("Close", CloseBuilderHandler)
    builderGui.OnEvent("Escape", CloseBuilderHandler)
    
    ; Show dialog (increased height for additional controls)
    builderGui.Show("w500 h310")
    
    ; Set initial focus and update preview
    if (typeRadio.Value) {
        mainKeyEdit.Focus()
    } else {
        keyDropdown.Focus()
    }
    
    ; Force initial preview update
    UpdatePreview()
    
    ; Wait for dialog to close
    WinWaitClose(builderGui.Hwnd)
    
    return dialogResult
}

; Quick Reference Display Function
;------------------------------------------------------------------------------
; Function: ShowQuickReference
; Params: *
; Returns: (see body) — behavior unchanged.
; Description: performs its core task – creates or updates a GUI dialog
; Notes: Documentation added 2025-09-13. No code changes.
;------------------------------------------------------------------------------
ShowQuickReference(*) {
    global hotkeys, autostrings, menuItems, currentLaunchHotkey, contextMenuHotkey, createContextHotkey, addContextHotkey, quickRefHotkey
    
    ; Create the quick reference GUI
    refGui := Gui("+AlwaysOnTop", "Quick Reference - Press Esc to Close")
    
    WFX_AppIconApply(refGui)
    
    ; Build reference text
    refText := "HOTKEY ASSIGNMENTS:`n"
    refText .= "─────────────────────────────────────────`n"
    
    if (hotkeys.Count > 0) {
        for hotkeyStr, appPath in hotkeys {
            ; Format hotkey for display
            displayHotkey := FormatHotkeyForDisplay(hotkeyStr)
            
            ; Get just filename for cleaner display
            SplitPath(appPath, &fileName)
            refText .= displayHotkey . " → " . fileName . "`n"
        }
    } else {
        refText .= "(No hotkeys configured)`n"
    }
    
    refText .= "`nAUTO STRINGS:`n"
    refText .= "─────────────────────────────────────────`n"
    
    if (autostrings.Count > 0) {
        for trigger, replacement in autostrings {
            ; Shorten long replacements
            displayReplacement := (StrLen(replacement) > 40) ? SubStr(replacement, 1, 37) . "" : replacement
            displayReplacement := StrReplace(displayReplacement, "`n", " | ")
            
            refText .= trigger . " → " . displayReplacement . "`n"
        }
    } else {
        refText .= "(No auto strings configured)`n"
    }
    
    ; Find keystroke menu items
    keystrokeCount := 0
    for item in menuItems {
        if (item.HasOwnProp("type") && item.type = "keystroke") {
            keystrokeCount++
        }
    }
    
    refText .= "`nKEYSTROKE MENU ITEMS:`n"
    refText .= "─────────────────────────────────────────`n"
    
    if (keystrokeCount > 0) {
        for item in menuItems {
            if (item.HasOwnProp("type") && item.type = "keystroke") {
                refText .= item.displayName . " → " . item.path . "`n"
            }
        }
    } else {
        refText .= "(No keystroke items configured)`n"
    }
    
    refText .= "`nBUILT-IN HOTKEYS:`n"
    refText .= "─────────────────────────────────────────`n"
    
	; Use the existing FormatHotkeyForDisplay function for consistent formatting
	displayLaunchHotkey := FormatHotkeyForDisplay(currentLaunchHotkey)
	displayContextMenu := FormatHotkeyForDisplay(contextMenuHotkey)
	displayCreateContext := FormatHotkeyForDisplay(createContextHotkey)
	displayAddContext := FormatHotkeyForDisplay(addContextHotkey)
	displayQuickRef := FormatHotkeyForDisplay(quickRefHotkey)

    refText .= displayLaunchHotkey . " → Show main menu`n"
    refText .= displayContextMenu . " → Context menu`n"
    refText .= displayCreateContext . " → Create context category`n"
    refText .= displayAddContext . " → Add to context`n"
    refText .= displayQuickRef . " → This reference window`n"
    
    ; Add the text display
    textControl := refGui.Add("Edit", "x10 y10 w500 h400 ReadOnly VScroll Multi")
    textControl.Text := StrReplace(refText, "`n", "`r`n")
    
    ; Add close button
    closeBtn := refGui.Add("Button", "x430 y420 w80 h30 Default", "&Close")
    
    ; Event handlers
    closeBtn.OnEvent("Click", (*) => refGui.Destroy())
    refGui.OnEvent("Close", (*) => refGui.Destroy())
    refGui.OnEvent("Escape", (*) => refGui.Destroy())
    
    ; Show the dialog
    refGui.Show("w520 h470")
    
    ; Focus the close button for easy dismissal
    closeBtn.Focus()
}

; FIXED AUTO STRINGS MANAGEMENT FUNCTION
;------------------------------------------------------------------------------
; Function: AutoStringsManagement
; Params: *
; Returns: (see body) — behavior unchanged.
; Description: performs its core task – creates or updates a GUI dialog; shows message boxes; does string/regex processing
; Notes: Documentation added 2025-09-13. No code changes.
;------------------------------------------------------------------------------
AutoStringsManagement(*) {
    global autostrings
    
    ; Create the auto strings management GUI
    autostringsGui := Gui("+Resize -MaximizeBox", "Auto Strings Management")
    
    WFX_AppIconApply(autostringsGui)
    
    ; Add instruction label
    instructionLabel := autostringsGui.Add("Text", "x10 y10 w580", "Manage your text replacement shortcuts. Select an auto string to modify or delete, or add a new one.")
    
    ; Add auto strings list (ListView control)
    autostringsList := autostringsGui.Add("ListView", "x10 y35 w580 h200 Grid Lines", ["Type", "Trigger", "Replacement"])
    
    ; Add management section
    autostringsGui.Add("Text", "x10 y250 w200", "Create/Edit Auto String:")
    
    ; Add hotstring type selection with more options
    autostringsGui.Add("Text", "x10 y275 w200", "Auto String Type & Modifiers:")
    
    ; Basic type checkboxes - Fixed initialization
    normalTypeCheck := autostringsGui.Add("CheckBox", "x10 y295 w120 h20", "Normal (::trigger)")
    immediateTypeCheck := autostringsGui.Add("CheckBox", "x140 y295 w130 h20", "Immediate (:*:trigger)")
    
    ; Additional modifier checkboxes
    caseSensitiveCheck := autostringsGui.Add("CheckBox", "x10 y320 w120 h20", "Case Sensitive (:C:)")
    insideWordsCheck := autostringsGui.Add("CheckBox", "x140 y320 w130 h20", "Inside Words (:?:)")
    rawTextCheck := autostringsGui.Add("CheckBox", "x280 y320 w100 h20", "Raw Text (:R:)")
    noBackspaceCheck := autostringsGui.Add("CheckBox", "x10 y345 w120 h20", "No Backspace (:B0:)")
    omitEndCharCheck := autostringsGui.Add("CheckBox", "x140 y345 w130 h20", "Omit End Char (:O:)")
    
    ; Add trigger input
    autostringsGui.Add("Text", "x10 y375 w100", "Trigger Word:")
    triggerEdit := autostringsGui.Add("Edit", "x10 y395 w200 h25")
    
    ; Add preview of full trigger
    autostringsGui.Add("Text", "x220 y375 w200", "Full Trigger Preview:")
    triggerPreviewEdit := autostringsGui.Add("Edit", "x220 y395 w200 h25 ReadOnly +Border")
    
    ; Add replacement text area
    autostringsGui.Add("Text", "x430 y275 w150", "Replacement Text:")
    replacementEdit := autostringsGui.Add("Edit", "x430 y295 w150 h150 VScroll Multi WantReturn")
    
    ; Add management buttons
    addBtn := autostringsGui.Add("Button", "x10 y455 w80 h30", "&Add")
    updateBtn := autostringsGui.Add("Button", "x100 y455 w80 h30", "&Update")
    deleteBtn := autostringsGui.Add("Button", "x190 y455 w80 h30", "&Delete")
    clearBtn := autostringsGui.Add("Button", "x280 y455 w80 h30", "&Clear Form")
    clearAllBtn := autostringsGui.Add("Button", "x370 y455 w80 h30", "Clear &All")
    
    ; Add status label
    statusLabel := autostringsGui.Add("Text", "x10 y495 w580", "Ready - " . autostrings.Count . " auto strings configured")
    
    ; Add action buttons
    refreshBtn := autostringsGui.Add("Button", "x460 y495 w60 h25", "&Refresh")
    closeBtn := autostringsGui.Add("Button", "x530 y495 w60 h25 Default", "&Close")
    
    ; Variables to track selected item
    selectedTrigger := ""
    
    ; FIXED: Set initial checkbox values AFTER all controls are created
    normalTypeCheck.Value := 1
    immediateTypeCheck.Value := 0
    caseSensitiveCheck.Value := 0
    insideWordsCheck.Value := 0
    rawTextCheck.Value := 0
    noBackspaceCheck.Value := 0
    omitEndCharCheck.Value := 0
    
    ; Function to update trigger preview
    UpdateTriggerPreview() {
        triggerWord := Trim(triggerEdit.Text)
        if (triggerWord = "") {
            triggerPreviewEdit.Text := "::"
            return
        }
        
        ; Build the full trigger string with careful value checking
        prefix := ":"
        
        ; Only add modifiers if explicitly checked (value = 1)
        try {
            if (immediateTypeCheck.Value && immediateTypeCheck.Value = 1) {
                prefix .= "*"
            }
            if (caseSensitiveCheck.Value && caseSensitiveCheck.Value = 1) {
                prefix .= "C"
            }
            if (insideWordsCheck.Value && insideWordsCheck.Value = 1) {
                prefix .= "?"
            }
            if (rawTextCheck.Value && rawTextCheck.Value = 1) {
                prefix .= "R"
            }
            if (noBackspaceCheck.Value && noBackspaceCheck.Value = 1) {
                prefix .= "B0"
            }
            if (omitEndCharCheck.Value && omitEndCharCheck.Value = 1) {
                prefix .= "O"
            }
        } catch Error as e {
            ; Fallback to basic format if there's an error
            prefix := ":"
            if (immediateTypeCheck.Value) {
                prefix .= "*"
            }
        }
        
        prefix .= ":"
        
        fullTrigger := prefix . triggerWord
        triggerPreviewEdit.Text := fullTrigger
    }
    
    ; Function to refresh the auto strings list
    RefreshAutostringsList() {
        autostringsList.Delete()
        rowCount := 0
        for trigger, replacement in autostrings {
            rowCount++
            ; Determine type and modifiers by properly parsing the trigger
            triggerType := "Normal"
            
            ; Extract the modifier section between the first and second colon
            if (SubStr(trigger, 1, 1) = ":") {
                secondColonPos := InStr(trigger, ":", , 2)
                if (secondColonPos > 2) {
                    modifierSection := SubStr(trigger, 2, secondColonPos - 2)
                    
                    ; Check for immediate type
                    if (InStr(modifierSection, "*") > 0) {
                        triggerType := "Immediate"
                    }
                    
                    ; Check for additional modifiers
                    modifiers := []
                    if (InStr(modifierSection, "C") > 0) modifiers.Push("Case")
                    if (InStr(modifierSection, "?") > 0) modifiers.Push("Inside")
                    if (InStr(modifierSection, "R") > 0) modifiers.Push("Raw")
                    if (InStr(modifierSection, "B0") > 0) modifiers.Push("NoBS")
                    if (InStr(modifierSection, "O") > 0) modifiers.Push("NoEnd")
                    
                    ; Build display type string
                    if (modifiers.Length > 0) {
                        for i, mod in modifiers {
                            triggerType .= "+" . mod
                        }
                    }
                }
            }
            
            ; Truncate long replacement text for display
            displayReplacement := (StrLen(replacement) > 50) ? SubStr(replacement, 1, 47) . "" : replacement
            ; Replace newlines with spaces for list display
            displayReplacement := StrReplace(displayReplacement, "`n", " ")
            displayReplacement := StrReplace(displayReplacement, "`r", "")
            
            autostringsList.Add(, triggerType, trigger, displayReplacement)
        }
        statusLabel.Text := "Ready - " . autostrings.Count . " auto strings configured"
        
        ; Enable/disable buttons based on selection
        updateBtn.Enabled := false
        deleteBtn.Enabled := false
        selectedTrigger := ""
    }
    
    ; Function to get selected auto string
    GetSelectedAutostring() {
        selectedRow := autostringsList.GetNext()
        if (selectedRow = 0) {
            return ""
        }
        return autostringsList.GetText(selectedRow, 2)  ; Get trigger from second column
    }
    
    ; Function to clear input fields
    ClearInputs() {
        ; Force explicit reset of all checkbox values with error handling
        try {
            normalTypeCheck.Value := 1
            immediateTypeCheck.Value := 0
            caseSensitiveCheck.Value := 0
            insideWordsCheck.Value := 0
            rawTextCheck.Value := 0
            noBackspaceCheck.Value := 0
            omitEndCharCheck.Value := 0
            
            triggerEdit.Text := ""
            replacementEdit.Text := ""
            selectedTrigger := ""
            updateBtn.Text := "&Update"
            
            ; Force update preview after clearing
            UpdateTriggerPreview()
            statusLabel.Text := "Input fields cleared"
            
        } catch Error as e {
            MsgBox("Error clearing inputs: " . e.Message, "Clear Error")
        }
    }
    
    ; Function to validate input
    ValidateInput() {
        if (normalTypeCheck.Value != 1 && immediateTypeCheck.Value != 1) {
            MsgBox("Please select an auto string type (Normal or Immediate).", "No Type Selected", "OK Icon!")
            return false
        }
        
        if (Trim(triggerEdit.Text) = "") {
            MsgBox("Please enter a trigger word.", "Missing Trigger", "OK Icon!")
            triggerEdit.Focus()
            return false
        }
        
        if (Trim(replacementEdit.Text) = "") {
            MsgBox("Please enter replacement text.", "Missing Replacement", "OK Icon!")
            replacementEdit.Focus()
            return false
        }
        
        return true
    }
    
    ; Function to build full trigger string with all modifiers
    BuildTriggerString(triggerWord) {
        prefix := ":"
        
        ; Add modifiers based on checkbox states with reliable checking
        try {
            ; Only add modifiers if explicitly checked (value = 1)
            if (immediateTypeCheck.Value && immediateTypeCheck.Value = 1) {
                prefix .= "*"
            }
            if (caseSensitiveCheck.Value && caseSensitiveCheck.Value = 1) {
                prefix .= "C"
            }
            if (insideWordsCheck.Value && insideWordsCheck.Value = 1) {
                prefix .= "?"
            }
            if (rawTextCheck.Value && rawTextCheck.Value = 1) {
                prefix .= "R"
            }
            if (noBackspaceCheck.Value && noBackspaceCheck.Value = 1) {
                prefix .= "B0"
            }
            if (omitEndCharCheck.Value && omitEndCharCheck.Value = 1) {
                prefix .= "O"
            }
        } catch Error as e {
            ; Fallback - just use basic trigger
            MsgBox("Error reading checkbox values: " . e.Message . "`nUsing basic trigger format.", "Checkbox Error")
            prefix := ":"
            if (immediateTypeCheck.Value) {
                prefix .= "*"
            }
        }
        
        prefix .= ":"
        
        return prefix . triggerWord
    }
    
    ; Function to parse existing trigger and set checkboxes
    ParseTriggerString(fullTrigger) {
        ; Reset all checkboxes to unchecked first
        normalTypeCheck.Value := 0
        immediateTypeCheck.Value := 0
        caseSensitiveCheck.Value := 0
        insideWordsCheck.Value := 0
        rawTextCheck.Value := 0
        noBackspaceCheck.Value := 0
        omitEndCharCheck.Value := 0
        
        ; Extract the modifier section between the first and second colon
        ; Format: :modifiers:triggerword
        if (SubStr(fullTrigger, 1, 1) = ":") {
            ; Find the second colon
            secondColonPos := InStr(fullTrigger, ":", , 2)
            if (secondColonPos > 2) {
                ; Extract modifiers (everything between position 2 and secondColonPos-1)
                modifierSection := SubStr(fullTrigger, 2, secondColonPos - 2)
                
                ; Check for each modifier in the modifier section
                if (InStr(modifierSection, "*") > 0) {
                    immediateTypeCheck.Value := 1
                } else {
                    normalTypeCheck.Value := 1
                }
                
                if (InStr(modifierSection, "C") > 0) {
                    caseSensitiveCheck.Value := 1
                }
                if (InStr(modifierSection, "?") > 0) {
                    insideWordsCheck.Value := 1
                }
                if (InStr(modifierSection, "R") > 0) {
                    rawTextCheck.Value := 1
                }
                if (InStr(modifierSection, "B0") > 0) {
                    noBackspaceCheck.Value := 1
                }
                if (InStr(modifierSection, "O") > 0) {
                    omitEndCharCheck.Value := 1
                }
                
                ; Extract trigger word (everything after the second colon)
                return SubStr(fullTrigger, secondColonPos + 1)
            }
        }
        
        ; Fallback - if parsing fails, assume normal type
        normalTypeCheck.Value := 1
        return fullTrigger
    }
    
    ; Event handlers for type checkboxes (mutual exclusivity for basic types)
    normalTypeCheck.OnEvent("Click", NormalTypeHandler)
    immediateTypeCheck.OnEvent("Click", ImmediateTypeHandler)
    
    ; Event handlers for trigger preview updates
    caseSensitiveCheck.OnEvent("Click", (*) => UpdateTriggerPreview())
    insideWordsCheck.OnEvent("Click", (*) => UpdateTriggerPreview())
    rawTextCheck.OnEvent("Click", (*) => UpdateTriggerPreview())
    noBackspaceCheck.OnEvent("Click", (*) => UpdateTriggerPreview())
    omitEndCharCheck.OnEvent("Click", (*) => UpdateTriggerPreview())
    triggerEdit.OnEvent("Change", (*) => UpdateTriggerPreview())
    
    NormalTypeHandler(*) {
        if (normalTypeCheck.Value = 1) {
            immediateTypeCheck.Value := 0
        } else if (immediateTypeCheck.Value != 1) {
            ; At least one must be selected
            normalTypeCheck.Value := 1
        }
        UpdateTriggerPreview()
    }
    
    ImmediateTypeHandler(*) {
        if (immediateTypeCheck.Value = 1) {
            normalTypeCheck.Value := 0
        } else if (normalTypeCheck.Value != 1) {
            ; At least one must be selected
            immediateTypeCheck.Value := 1
        }
        UpdateTriggerPreview()
    }
    
    ; Event handlers for buttons
    addBtn.OnEvent("Click", AddAutostringHandler)
    updateBtn.OnEvent("Click", UpdateAutostringHandler)
    deleteBtn.OnEvent("Click", DeleteAutostringHandler)
    clearBtn.OnEvent("Click", (*) => ClearInputs())
    clearAllBtn.OnEvent("Click", ClearAllAutostringsHandler)
    refreshBtn.OnEvent("Click", RefreshHandler)
    closeBtn.OnEvent("Click", CloseHandler)
    
    ; Event handler for list selection changes
    autostringsList.OnEvent("ItemSelect", ListSelectionHandler)
    
    ; Define button handler functions
    AddAutostringHandler(*) {
        if (!ValidateInput()) {
            return
        }
        
        triggerWord := Trim(triggerEdit.Text)
        fullTrigger := BuildTriggerString(triggerWord)
        replacementText := replacementEdit.Text
        
        if (autostrings.Has(fullTrigger)) {
            result := MsgBox("Auto string '" . fullTrigger . "' already exists. Replace it?", "Auto String Exists", "YesNo")
            if (result = "No")
                return
                
            ; If replacing, disable the old one first
            try {
                Hotstring(fullTrigger, , "Off")
            } catch {
                ; Ignore errors
            }
        }
        
        autostrings[fullTrigger] := replacementText
        
        if (SaveData()) {
            ; Apply the new hotstring immediately
            try {
                Hotstring(fullTrigger, replacementText, "On")
                if (IsSet(activeAutostrings)) {
                    if (!HasValue(activeAutostrings, fullTrigger)) {
                        activeAutostrings.Push(fullTrigger)
                    }
                }
            } catch Error as e {
                MsgBox("Error applying hotstring: " . e.Message, "Hotstring Error", "OK Iconx")
            }
            
            RefreshAutostringsList()
            UpdateTrayTooltip()
            ClearInputs()
            statusLabel.Text := "✅ Auto string '" . fullTrigger . "' added successfully!"
        } else {
            autostrings.Delete(fullTrigger)
            statusLabel.Text := "❌ Failed to save auto string!"
        }
    }
    
    UpdateAutostringHandler(*) {
        if (selectedTrigger = "") {
            MsgBox("Please select an auto string to update.", "No Selection", "OK Icon!")
            return
        }
        
        if (!ValidateInput()) {
            return
        }
        
        triggerWord := Trim(triggerEdit.Text)
        newTrigger := BuildTriggerString(triggerWord)
        replacementText := replacementEdit.Text
        
        ; Check if trigger changed and new one already exists
        if (newTrigger != selectedTrigger && autostrings.Has(newTrigger)) {
            MsgBox("Auto string '" . newTrigger . "' already exists!", "Duplicate Trigger", "OK Icon!")
            return
        }
        
        ; Disable the old hotstring if it's changing
        if (newTrigger != selectedTrigger) {
            try {
                Hotstring(selectedTrigger, , "Off")
            } catch {
                ; Ignore errors for hotstrings that couldn't be disabled
            }
            autostrings.Delete(selectedTrigger)
        }
        
        ; Add/update the auto string
        autostrings[newTrigger] := replacementText
        
        if (SaveData()) {
            ; Apply the new/updated hotstring
            try {
                Hotstring(newTrigger, replacementText, "On")
            } catch Error as e {
                MsgBox("Error applying hotstring: " . e.Message, "Hotstring Error", "OK Iconx")
            }
            
            RefreshAutostringsList()
            UpdateTrayTooltip()
            ClearInputs()
            statusLabel.Text := "✅ Auto string updated successfully!"
        } else {
            statusLabel.Text := "❌ Failed to save auto string changes!"
        }
    }
    
    DeleteAutostringHandler(*) {
        selectedAutostring := GetSelectedAutostring()
        if (selectedAutostring = "") {
            MsgBox("Please select an auto string to delete.", "No Selection", "OK Icon!")
            return
        }
        
        if (!autostrings.Has(selectedAutostring)) {
            MsgBox("Selected auto string not found in configuration.", "Error", "OK Iconx")
            RefreshAutostringsList()
            return
        }
        
        replacementText := autostrings[selectedAutostring]
        displayReplacement := (StrLen(replacementText) > 50) ? SubStr(replacementText, 1, 47) . "" : replacementText
        
        result := MsgBox("Delete auto string: " . selectedAutostring . "`nReplacement: " . displayReplacement . "`n`nAre you sure?", "Confirm Delete", "YesNo")
        
        if (result = "Yes") {
            ; First, disable the hotstring in memory
            try {
                Hotstring(selectedAutostring, , "Off")
            } catch {
                ; Ignore errors for hotstrings that couldn't be disabled
            }
            
            autostrings.Delete(selectedAutostring)
            
            if (SaveData()) {
                RefreshAutostringsList()
                UpdateTrayTooltip()
                ClearInputs()
                statusLabel.Text := "✅ Auto string '" . selectedAutostring . "' deleted successfully!"
            } else {
                statusLabel.Text := "❌ Failed to save after deleting auto string!"
            }
        }
    }
    
    ClearAllAutostringsHandler(*) {
        if (autostrings.Count = 0) {
            MsgBox("No auto strings to clear.", "No Auto Strings", "OK Iconi")
            return
        }
        
        result := MsgBox("This will delete ALL " . autostrings.Count . " configured auto strings.`n`nAre you sure you want to continue?", "Clear All Auto Strings", "YesNo")
        
        if (result = "Yes") {
            ; First, disable all existing hotstrings
            for trigger, replacement in autostrings {
                try {
                    Hotstring(trigger, , "Off")
                } catch {
                    ; Ignore errors for hotstrings that couldn't be disabled
                }
            }
            
            autostrings.Clear()
            
            if (SaveData()) {
                RefreshAutostringsList()
                UpdateTrayTooltip()
                ClearInputs()
                statusLabel.Text := "✅ All auto strings cleared successfully!"
            } else {
                statusLabel.Text := "❌ Failed to save after clearing auto strings!"
            }
        }
    }
    
    RefreshHandler(*) {
        RefreshAutostringsList()
        statusLabel.Text := "✅ Auto strings list refreshed"
    }
    
    CloseHandler(*) {
        autostringsGui.Destroy()
    }
    
    ListSelectionHandler(ctrl, item, selected) {
        ; Enable/disable buttons based on selection
        hasSelection := (autostringsList.GetNext() > 0)
        updateBtn.Enabled := hasSelection
        deleteBtn.Enabled := hasSelection
        
        if (selected && item > 0) {
            selectedAutostring := autostringsList.GetText(item, 2)  ; Get trigger
            selectedReplacement := autostrings[selectedAutostring]
            
            ; Populate input fields with selected item
            selectedTrigger := selectedAutostring
            
            ; Parse trigger and set checkboxes
            triggerWord := ParseTriggerString(selectedAutostring)
            triggerEdit.Text := triggerWord
            
            replacementEdit.Text := selectedReplacement
            updateBtn.Text := "&Update Selected"
            
            UpdateTriggerPreview()
            statusLabel.Text := "Selected: " . selectedAutostring . " → editing"
        }
    }
    
    ; Handle window close
    autostringsGui.OnEvent("Close", CloseHandler)
    autostringsGui.OnEvent("Escape", CloseHandler)
    
    ; Handle window resize
    autostringsGui.OnEvent("Size", ResizeAutostringsGui)
    
    ResizeAutostringsGui(guiObj, MinMax, Width, Height) {
        if (MinMax = -1)  ; Minimized
            return
            
        ; Resize auto strings list
        autostringsList.Move(, , Width - 30, Height - 330)
        
        ; Move replacement text area
        replacementEdit.Move(Width - 170, , , Height - 380)
        
        ; Move management buttons row
        addBtn.Move(, Height - 75)
        updateBtn.Move(, Height - 75)
        deleteBtn.Move(, Height - 75)
        clearBtn.Move(, Height - 75)
        clearAllBtn.Move(, Height - 75)
        
        ; Move status and action controls
        statusLabel.Move(, Height - 35, Width - 150)
        refreshBtn.Move(Width - 140, Height - 35)
        closeBtn.Move(Width - 70, Height - 35)
    }
    
    ; Show the dialog
    autostringsGui.Show("w600 h530")
    
    ; Initial list population
    RefreshAutostringsList()
    
    ; Initial trigger preview update
    UpdateTriggerPreview()
    
    ; Wait for the dialog to close
    WinWaitClose(autostringsGui.Hwnd)
}

; Settings Dialog Function
;------------------------------------------------------------------------------
; Function: ShowSettings
; Params: *
; Returns: (see body) — behavior unchanged.
; Description: performs its core task – creates or updates a GUI dialog; shows message boxes; launches external programs/files
; Notes: Documentation added 2025-09-13. No code changes.
;------------------------------------------------------------------------------
ShowSettings(*) {
    global currentLaunchHotkey, enableInstructions, contextMenuHotkey, createContextHotkey, addContextHotkey, quickRefHotkey, useMiddleMouse

    ; Create the settings GUI
    settingsGui := Gui("", "Settings - Wayfinder Menu")
    
    WFX_AppIconApply(settingsGui)
    
    ; Add main title
    settingsGui.Add("Text", "x10 y10 w480 h25 +Center", "Wayfinder Menu Settings")
    
    ; === LAUNCH HOTKEY SECTION ===
    settingsGui.Add("GroupBox", "x10 y45 w480 h100", "Launch Hotkey")
    settingsGui.Add("Text", "x20 y70 w200", "Hotkey to show main menu:")
    
    currentHotkeyEdit := settingsGui.Add("Edit", "x20 y90 w200 h25 ReadOnly +Border")
    currentHotkeyEdit.Text := FormatHotkeyForDisplay(currentLaunchHotkey)
    
    changeHotkeyBtn := settingsGui.Add("Button", "x230 y90 w120 h25", "C&hange Launch Key")
    resetHotkeyBtn := settingsGui.Add("Button", "x360 y90 w120 h25", "&Reset Default")
    
    ; === BUILT-IN HOTKEYS SECTION ===
    settingsGui.Add("GroupBox", "x10 y155 w480 h150", "Built-in Hotkeys")
    
    ; Context Menu Hotkey
    settingsGui.Add("Text", "x20 y180 w150", "Context Menu:")
    contextMenuEdit := settingsGui.Add("Edit", "x170 y177 w150 h23 ReadOnly +Border")
    contextMenuEdit.Text := FormatHotkeyForDisplay(contextMenuHotkey)
    changeContextMenuBtn := settingsGui.Add("Button", "x330 y177 w150 h23", "Change Context Menu")
    
    ; Create Context Hotkey  
    settingsGui.Add("Text", "x20 y205 w150", "Create Context:")
    createContextEdit := settingsGui.Add("Edit", "x170 y202 w150 h23 ReadOnly +Border")
    createContextEdit.Text := FormatHotkeyForDisplay(createContextHotkey)
    changeCreateContextBtn := settingsGui.Add("Button", "x330 y202 w150 h23", "Change Create Context")
    
    ; Add Context Hotkey
    settingsGui.Add("Text", "x20 y230 w150", "Add to Context:")
    addContextEdit := settingsGui.Add("Edit", "x170 y227 w150 h23 ReadOnly +Border")
    addContextEdit.Text := FormatHotkeyForDisplay(addContextHotkey)
    changeAddContextBtn := settingsGui.Add("Button", "x330 y227 w150 h23", "Change Add to Context")
    
    ; Quick Reference Hotkey
    settingsGui.Add("Text", "x20 y255 w150", "Quick Reference:")
    quickRefEdit := settingsGui.Add("Edit", "x170 y252 w150 h23 ReadOnly +Border")
    quickRefEdit.Text := FormatHotkeyForDisplay(quickRefHotkey)
    changeQuickRefBtn := settingsGui.Add("Button", "x330 y252 w150 h23", "Change Quick Reference")
    
    ; Reset all built-in hotkeys button
    resetAllBuiltinBtn := settingsGui.Add("Button", "x330 y277 w150 h23", "Reset All Four")

    ; === INTERFACE OPTIONS SECTION ===
    settingsGui.Add("GroupBox", "x10 y310 w480 h75", "Interface Options")
    
    showInstructionsCheck := settingsGui.Add("CheckBox", "x20 y330 w300 h20", "Show 'Instructions' in main menu")
    showInstructionsCheck.Value := enableInstructions ? 1 : 0

    middleMouseCheck := settingsGui.Add("CheckBox", "x20 y355 w300 h20", "Also open with middle mouse button")
    middleMouseCheck.Value := useMiddleMouse ? 1 : 0

    ; === INSTALLATION SECTION ===
    settingsGui.Add("GroupBox", "x10 y390 w480 h130", "Installation")

    statusText := settingsGui.Add("Text", "x20 y408 w460", "Status: " . (isInstalled ? "Installed at: " . documentsInstallPath : (isPortableMode ? "Portable mode (Data: " . GetDataDir() . ")" : "Not installed")))

    startupCheck := settingsGui.Add("CheckBox", "x20 y430 w220", "Run at Windows startup")
    startupCheck.Value := StartupShortcutExists()

    startupToggle := settingsGui.Add("Button", "x330 y428 w150 h23", "Toggle Startup Now")

    desktopCheck := settingsGui.Add("CheckBox", "x20 y455 w220", "Desktop shortcut")
    desktopCheck.Value := DesktopShortcutExists()

    desktopToggle := settingsGui.Add("Button", "x330 y453 w150 h23", "Toggle Shortcut Now")

    installBtn   := settingsGui.Add("Button", "x20 y485 w150 h25", "Install/Move to Documents")
    portableBtn  := settingsGui.Add("Button", "x175 y485 w150 h25", "Switch to Portable")
    uninstallBtn := settingsGui.Add("Button", "x330 y485 w150 h25", "Uninstall Helpers")


    ; === CONTACT INFORMATION SECTION ===
    settingsGui.Add("GroupBox", "x10 y530 w480 h110", "Contact Information")
    
    contactLinks := "Wayfinder Menu`n"
    q := Chr(34)
    contactLinks .= "Developer: <a href=" . q . "https://eyetechanalytics.com" . q . ">EyeTech Analytics</a>`n"
    contactLinks .= "Support: <a href=" . q . "mailto:wayfinder@eyetechanalytics.com" . q . ">wayfinder@eyetechanalytics.com</a>`n"
    contactLinks .= "Phone: <a href=" . q . "tel:+18593572940" . q . ">(859) 357-2940</a>"
    
    settingsGui.Add("Link", "x20 y550 w450 h80", contactLinks)
    
    
    ; === ACTION BUTTONS ===
    saveBtn := settingsGui.Add("Button", "x310 y650 w85 h30 Default", "&Save")
    cancelBtn := settingsGui.Add("Button", "x405 y650 w85 h30", "Cancel")
    
    ; Variables to track changes
    newHotkey := currentLaunchHotkey
    newContextMenu := contextMenuHotkey
    newCreateContext := createContextHotkey  
    newAddContext := addContextHotkey
    newQuickRef := quickRefHotkey
    originalInstructions := enableInstructions
    
    
    ToggleStartupHandler(*) {
        if StartupShortcutExists()
            RemoveStartupShortcut("Wayfinder Menu")
        else
            CreateStartupShortcut("Wayfinder Menu")
        startupCheck.Value := StartupShortcutExists()
    }

    ToggleDesktopHandler(*) {
        if DesktopShortcutExists()
            RemoveDesktopShortcut("Wayfinder Menu")
        else
            CreateDesktopShortcut("Wayfinder Menu")
        desktopCheck.Value := DesktopShortcutExists()
    }

    InstallNowHandler(*) {
        global isInstalled, isPortableMode, installPath, DataDir, suppressFileCreation
        if (InstallToDocuments()) {
            suppressFileCreation := false
            isInstalled := true
            isPortableMode := false
            installPath := documentsInstallPath
            statusText.Text := "Status: Installed at: " installPath
            ; Move the menu data too, unless Documents already holds menu data.
            existing := documentsInstallPath "\menu_items.txt"
            hasData := false
            try hasData := (FileExist(existing) && FileGetSize(existing) > 0)
            if (hasData && DataDir != documentsInstallPath) {
                MsgBox("Installed in Documents. Menu data already in that folder was kept, and this copy keeps using its own data until you start the installed copy.", "Install", "OK")
            } else {
                DataDir := documentsInstallPath
                SaveData()
                MsgBox("Installed in Documents, with your menu items, hotkeys and auto strings.", "Install", "OK")
            }
        } else {
            MsgBox("Install failed. Check write permissions to " . documentsInstallPath, "Install Error", "OK IconX")
        }
    }

    SwitchToPortableHandler(*) {
        global isInstalled, isPortableMode, DataDir
        isInstalled := false
        isPortableMode := true
        DataDir := A_ScriptDir "\Wayfinder Menu"
        EnsurePortableDataDir()
        SaveSettings()
        statusText.Text := "Status: Portable mode (Data: " . GetDataDir() . ")"
        MsgBox("Switched to portable mode for this instance.", "Portable", "OK")
    }

    UninstallHelpersHandler(*) {
        RemoveStartupShortcut("Wayfinder Menu")
        RemoveDesktopShortcut("Wayfinder Menu")
        MsgBox("Removed startup and desktop shortcuts.", "Uninstall Helpers", "OK")
        startupCheck.Value := StartupShortcutExists()
        desktopCheck.Value := DesktopShortcutExists()
    }

    ; Wire up buttons
    startupToggle.OnEvent("Click", ToggleStartupHandler)
    desktopToggle.OnEvent("Click", ToggleDesktopHandler)
    installBtn.OnEvent("Click", InstallNowHandler)
    portableBtn.OnEvent("Click", SwitchToPortableHandler)
    uninstallBtn.OnEvent("Click", UninstallHelpersHandler)
; Event handlers
    changeHotkeyBtn.OnEvent("Click", ChangeHotkeyHandler)
    resetHotkeyBtn.OnEvent("Click", ResetHotkeyHandler)
    changeContextMenuBtn.OnEvent("Click", ChangeContextMenuHandler)
    changeCreateContextBtn.OnEvent("Click", ChangeCreateContextHandler)
    changeAddContextBtn.OnEvent("Click", ChangeAddContextHandler)
    changeQuickRefBtn.OnEvent("Click", ChangeQuickRefHandler)
    resetAllBuiltinBtn.OnEvent("Click", ResetAllBuiltinHandler)
    saveBtn.OnEvent("Click", SaveSettingsHandler)
    cancelBtn.OnEvent("Click", CancelSettingsHandler)
    ; Define event handler functions
    ChangeHotkeyHandler(*) {
        tempHotkey := ShowHotkeyBuilder("Change Launch Hotkey", newHotkey)
        if (tempHotkey != "") {
            newHotkey := tempHotkey
            currentHotkeyEdit.Text := FormatHotkeyForDisplay(newHotkey)
        }
    }
    
    ResetHotkeyHandler(*) {
        newHotkey := "#Space"
        currentHotkeyEdit.Text := FormatHotkeyForDisplay(newHotkey)
    }
    
    ChangeContextMenuHandler(*) {
        tempHotkey := ShowHotkeyBuilder("Change Context Menu Hotkey", newContextMenu)
        if (tempHotkey != "") {
            newContextMenu := tempHotkey
            contextMenuEdit.Text := FormatHotkeyForDisplay(newContextMenu)
        }
    }
    
    ChangeCreateContextHandler(*) {
        tempHotkey := ShowHotkeyBuilder("Change Create Context Hotkey", newCreateContext)
        if (tempHotkey != "") {
            newCreateContext := tempHotkey
            createContextEdit.Text := FormatHotkeyForDisplay(newCreateContext)
        }
    }
    
    ChangeAddContextHandler(*) {
        tempHotkey := ShowHotkeyBuilder("Change Add Context Hotkey", newAddContext)
        if (tempHotkey != "") {
            newAddContext := tempHotkey
            addContextEdit.Text := FormatHotkeyForDisplay(newAddContext)
        }
    }
    
    ChangeQuickRefHandler(*) {
        tempHotkey := ShowHotkeyBuilder("Change Quick Reference Hotkey", newQuickRef)
        if (tempHotkey != "") {
            newQuickRef := tempHotkey
            quickRefEdit.Text := FormatHotkeyForDisplay(newQuickRef)
        }
    }
    
    ResetAllBuiltinHandler(*) {
        newContextMenu := "^!m"
        newCreateContext := "^!n"
        newAddContext := "^!a"
        newQuickRef := "^!r"
        
        contextMenuEdit.Text := FormatHotkeyForDisplay(newContextMenu)
        createContextEdit.Text := FormatHotkeyForDisplay(newCreateContext)
        addContextEdit.Text := FormatHotkeyForDisplay(newAddContext)
        quickRefEdit.Text := FormatHotkeyForDisplay(newQuickRef)
    }
    
    ApplySettingsHandler(*) {
        useMiddleMouse := (middleMouseCheck.Value = 1)
        ApplyMiddleMouseOption()
        ; Apply settings without closing dialog
        currentLaunchHotkey := newHotkey
        enableInstructions := (showInstructionsCheck.Value = 1)
        contextMenuHotkey := newContextMenu
        createContextHotkey := newCreateContext
        addContextHotkey := newAddContext
        quickRefHotkey := newQuickRef
        useMiddleMouse := (middleMouseCheck.Value = 1)
        ApplyMiddleMouseOption()
        
        if (SaveSettings()) {
            ApplyLaunchHotkey()
            ApplyBuiltinHotkeys()
            BuildMenu()  ; Rebuild menu to show/hide instructions
            UpdateTrayTooltip()
            
            ; Show success message and reload
            result := MsgBox("Settings applied successfully!`n`nThe script will now reload to ensure all changes take effect.", "Settings Applied - Reloading", "OK T5")
            if (result = "OK" || result = "Timeout") {
                Reload
            }
        } else {
            MsgBox("Failed to save settings!", "Settings Error", "OK Iconx")
        }
    }
    
    SaveSettingsHandler(*) {
        ; Apply and close
        currentLaunchHotkey := newHotkey
        enableInstructions := (showInstructionsCheck.Value = 1)
        contextMenuHotkey := newContextMenu
        createContextHotkey := newCreateContext
        addContextHotkey := newAddContext
        quickRefHotkey := newQuickRef
        useMiddleMouse := (middleMouseCheck.Value = 1)
        ApplyMiddleMouseOption()
        
            ; Apply shortcut choices
    if (startupCheck.Value)
        CreateStartupShortcut("Wayfinder Menu")
    else
        RemoveStartupShortcut("Wayfinder Menu")
    if (desktopCheck.Value)
        CreateDesktopShortcut("Wayfinder Menu")
    else
        RemoveDesktopShortcut("Wayfinder Menu")

if (SaveSettings()) {
            ApplyLaunchHotkey()
            ApplyBuiltinHotkeys()
            BuildMenu()  ; Rebuild menu to show/hide instructions
            UpdateTrayTooltip()
            settingsGui.Destroy()
            
            ; Show success message and reload
            result := MsgBox("Settings saved successfully!`n`nThe script will now reload to ensure all changes take effect.", "Settings Saved - Reloading", "OK T5")
            if (result = "OK" || result = "Timeout") {
                Reload
            }
        } else {
            MsgBox("Failed to save settings!", "Settings Error", "OK Iconx")
        }
    }
    
    CancelSettingsHandler(*) {
        settingsGui.Destroy()
    }
    
    CloseSettingsHandler(*) {
        settingsGui.Destroy()
    }
    
    ; Window close handlers
    settingsGui.OnEvent("Close", CloseSettingsHandler)
    settingsGui.OnEvent("Escape", CloseSettingsHandler)
    
    ; Show the dialog
    settingsGui.Show("w500 h690")
    
    ; Wait for the dialog to close
    WinWaitClose(settingsGui.Hwnd)
}

;------------------------------------------------------------------------------
; Function: CreateMenuItemHandler
; Params: id
; Returns: (see body) — behavior unchanged.
; Description: builds the menu
; Notes: Documentation added 2025-09-13. No code changes.
;------------------------------------------------------------------------------
CreateMenuItemHandler(id) {
    return (*) => RunMenuItem(id)
}

;------------------------------------------------------------------------------
; Function: GetNextId
; Params: (none)
; Returns: (see body) — behavior unchanged.
; Description: retrieves
; Notes: Documentation added 2025-09-13. No code changes.
;------------------------------------------------------------------------------
GetNextId() {
    global menuItems
    maxId := 0
    for item in menuItems {
        if (item.HasOwnProp("id") && item.id > maxId)
            maxId := item.id
    }
    return maxId + 1
}

;------------------------------------------------------------------------------
; Function: FindItemById
; Params: id — the numeric item ID to search for
; Returns: The matching item object, or the empty string "" if not found.
; Description: Fix 10 helper. Centralises the "find item by ID" loop that was
;   previously inlined in RunMenuItem and several other functions.  Using this
;   helper means the search logic only needs to be maintained in one place.
; Notes: Added 2025 as part of Fix 10.
;------------------------------------------------------------------------------
FindItemById(id) {
    global menuItems
    for item in menuItems {
        if (item.HasOwnProp("id") && item.id = id)
            return item
    }
    return ""
}

;------------------------------------------------------------------------------
; Function: UrlEncode
; Params: str
; Returns: (see body) — behavior unchanged.
; Description: performs its core task
; Notes: Documentation added 2025-09-13. No code changes.
;------------------------------------------------------------------------------
UrlEncode(str) {
    ; Fix 6: Encode % first (before any other substitution) so that literal
    ; percent signs in subject/body text (e.g. "50% done") don't turn into
    ; invalid percent-sequences in the resulting mailto: URL.
    str := StrReplace(str, "%", "%25")
    str := StrReplace(str, " ", "%20")
    str := StrReplace(str, "&", "%26")
    str := StrReplace(str, "=", "%3D")
    str := StrReplace(str, "#", "%23")
    return str
}

;------------------------------------------------------------------------------
; Function: RunMenuItem
; Params: id
; Returns: (see body) — behavior unchanged.
; Description: performs its core task the menu – manages directories; shows message boxes; launches external programs/files
; Notes: Documentation added 2025-09-13. No code changes.
;------------------------------------------------------------------------------
RunMenuItem(id) {
    ; Fix 10: Use the shared helper instead of an inline loop.
    item := FindItemById(id)
    if (item = "")
        return
        
    try {
        ; Don't try to run separators
        if (item.type = "separator") {
            return
        }

        if (item.type = "folder") {
            if (DirExist(item.path))
                Run('explorer.exe "' . item.path . '"')
            else
                MsgBox("Folder not found: " . item.path, "Error", "OK Iconx")
        } else if (item.type = "email") {
            Run(item.path)
        } else if (item.type = "file") {
            ; Fix 11: Escape any embedded double-quotes in the path before wrapping
            ; it, so paths like  C:\My "App"\file.txt  don't break the Run() call.
            safePath := StrReplace(item.path, '"', '""')
            if (FileExist(item.path))
                Run('"' . safePath . '"')
            else
                MsgBox("File not found: " . item.path, "Error", "OK Iconx")
        } else if (item.type = "website") {
            ; Fix 7: Validate that the path looks like a URL before running it.
            ; An empty or obviously non-URL value (no protocol or dot) is blocked.
            urlPath := Trim(item.path)
            if (urlPath = "") {
                MsgBox("No URL is stored for '" . item.displayName . "'. Edit the item to set a URL.", "Missing URL", "OK Iconx")
            } else if (!InStr(urlPath, "://") && !InStr(urlPath, "www.") && !InStr(urlPath, ".")) {
                MsgBox("'" . urlPath . "' does not look like a valid URL.`nExpected format: https://example.com", "Invalid URL", "OK Iconx")
            } else {
                if (!InStr(urlPath, "://") && !RegExMatch(urlPath, "i)^(mailto|tel|file|ms-[a-z\-]+):"))
                    urlPath := "https://" . urlPath
                Run(urlPath)
            }
        } else if (item.type = "note") {
            ; Show note content in a dialog
            ShowTextDialog("Note: " . item.displayName, item.path)
        } else if (item.type = "keystroke") {
            ; Fix 3: Wrap Send() in its own try-catch so we can give a targeted,
            ; actionable error message if the key sequence is malformed, rather than
            ; a generic "Error running menu item" that gives no hint about what went wrong.
            try {
                Send(item.path)
            } catch Error as ks_err {
                MsgBox("The keystroke sequence for '" . item.displayName . "' could not be sent.`n`n"
                    . "Stored sequence: " . item.path . "`n`n"
                    . "Error: " . ks_err.Message . "`n`n"
                    . "Edit the item and correct the AHK key syntax (e.g. {F5}, ^s, +{Tab}).",
                    "Keystroke Error", "OK Iconx")
            }
        }
    } catch Error as e {
        MsgBox("Error running menu item: " . e.Message, "Error", "OK Iconx")
    }
}

;------------------------------------------------------------------------------
; Function: BuildMenuItemDisplayList
; Params: (none)
; Returns: A formatted string — one line per item in menuItems — suitable for
;   use in InputBox dialogs.  Each line is:  "<index>: <label> [<category>]"
; Description: Fix 5 + 9 helper. Centralises the item-list display logic that
;   was previously copy-pasted into RemoveMenuItem and ManageMenuOrder.
;   Separator labels include their within-category ordinal and their nearest
;   same-category neighbours so multiple separators in one category are
;   distinguishable.  Neighbour search walks the array to skip items from
;   other categories, fixing the earlier bug where cross-category items could
;   appear in the "between X and Y" label.
; Notes: Added 2025 as part of Fix 5 + Fix 9.
;------------------------------------------------------------------------------
BuildMenuItemDisplayList() {
    global menuItems

    ; First pass: count total separators per category.
    sepTotal := Map()
    for item in menuItems {
        if (item.HasOwnProp("type") && item.type = "separator" && item.HasOwnProp("category")) {
            cat := item.category
            sepTotal[cat] := sepTotal.Has(cat) ? sepTotal[cat] + 1 : 1
        }
    }

    ; Second pass: build the display string.
    sepRun := Map()
    result := ""
    for index, item in menuItems {
        cat := item.HasOwnProp("category") ? item.category : "?"

        if (item.HasOwnProp("type") && item.type = "separator") {
            sepRun[cat] := sepRun.Has(cat) ? sepRun[cat] + 1 : 1
            run   := sepRun[cat]
            total := sepTotal.Has(cat) ? sepTotal[cat] : 1

            ; Walk backwards for nearest same-category predecessor.
            prevLabel := "top"
            i := index - 1
            while (i >= 1) {
                if (menuItems[i].HasOwnProp("category") && menuItems[i].category = cat) {
                    prevLabel := (menuItems[i].HasOwnProp("type") && menuItems[i].type = "separator")
                        ? "--- Separator ---"
                        : (menuItems[i].HasOwnProp("displayName") ? menuItems[i].displayName : "?")
                    break
                }
                i--
            }

            ; Walk forwards for nearest same-category successor.
            nextLabel := "end"
            i := index + 1
            while (i <= menuItems.Length) {
                if (menuItems[i].HasOwnProp("category") && menuItems[i].category = cat) {
                    nextLabel := (menuItems[i].HasOwnProp("type") && menuItems[i].type = "separator")
                        ? "--- Separator ---"
                        : (menuItems[i].HasOwnProp("displayName") ? menuItems[i].displayName : "?")
                    break
                }
                i++
            }

            displayText := "--- Separator " . run . "/" . total
                . " (between '" . prevLabel . "' and '" . nextLabel . "') ---"
        } else {
            displayText := item.HasOwnProp("displayName") ? item.displayName : "(unknown)"
        }

        result .= index . ": " . displayText . " [" . cat . "]`n"
    }
    return result
}

;------------------------------------------------------------------------------
; Function: RemoveMenuItem
; Params: *
; Returns: (see body) — behavior unchanged.
; Description: removes the menu – shows message boxes
; Notes: Documentation added 2025-09-13. No code changes.
;------------------------------------------------------------------------------
RemoveMenuItem(*) {
    global menuItems
    if (menuItems.Length = 0) {
        MsgBox("No custom menu items to remove.", "No Items", "OK Iconi")
        return
    }

    ; Fix 5+9: Delegate list building to the shared helper so the separator
    ; labeling logic lives in one place and cross-category adjacency is handled
    ; correctly (the old inline code only looked one slot left/right).
    menuList := BuildMenuItemDisplayList()

    itemIndexStr := InputBox("Enter the number of the menu item to remove:`n`n" . menuList, "Remove Menu Item")
    if (itemIndexStr.Result != "OK" || itemIndexStr.Value = "")
        return

    try {
        itemIndex := Integer(itemIndexStr.Value)
        if (itemIndex > 0 && itemIndex <= menuItems.Length) {
            removedItem := menuItems[itemIndex]
            menuItems.RemoveAt(itemIndex)

            if (SaveData()) {
                BuildMenu()
                UpdateTrayTooltip()
                displayText := (removedItem.HasOwnProp("type") && removedItem.type = "separator")
                    ? "--- Separator ---"
                    : (removedItem.HasOwnProp("displayName") ? removedItem.displayName : "(unknown)")
                MsgBox("✅ Menu item '" . displayText . "' removed and SAVED successfully!", "Success")
            } else {
                menuItems.InsertAt(itemIndex, removedItem)
                MsgBox("❌ FAILED to save after removing item! Item was restored.", "Save Failed", "OK Iconx")
            }
        } else {
            MsgBox("Invalid item number.", "Error")
        }
    } catch {
        MsgBox("Invalid input. Please enter a number.", "Error")
    }
}

;------------------------------------------------------------------------------
; Function: ManageMenuOrder
; Params: *
; Returns: (see body) — behavior unchanged.
; Description: performs its core task the menu – shows message boxes; does string/regex processing; works with JSON/objects
; Notes: Documentation added 2025-09-13. No code changes.
;------------------------------------------------------------------------------
ManageMenuOrder(*) {
    global menuItems
    if (menuItems.Length = 0) {
        MsgBox("No custom menu items to reorder.", "No Items", "OK Iconi")
        return
    }

    ; Fix 5+9: Use the shared helper — same logic as RemoveMenuItem.
    menuList := BuildMenuItemDisplayList()

    newOrderStr := InputBox("Enter the new order of menu items by their numbers, separated by commas (e.g., 3,1,2):`n`n" . menuList, "Manage Menu Order")
    if (newOrderStr.Result != "OK" || newOrderStr.Value = "")
        return

    try {
        newOrderIndices := []
        orderParts := StrSplit(newOrderStr.Value, ",")
        
        for numStr in orderParts {
            numStr := Trim(numStr)
            if (numStr = "")
                continue
            num := Integer(numStr)
            if (num > 0 && num <= menuItems.Length) {
                newOrderIndices.Push(num)
            } else {
                MsgBox("Invalid item number in new order: " . numStr, "Error")
                return
            }
        }

        if (newOrderIndices.Length != menuItems.Length) {
            MsgBox("The number of items in the new order (" . newOrderIndices.Length . ") does not match the total number of items (" . menuItems.Length . ").", "Error")
            return
        }
        
        tempMap := Map()
        for itemNum in newOrderIndices {
            if (tempMap.Has(itemNum)) {
                MsgBox("Duplicate item number in new order: " . itemNum, "Error")
                return
            }
            tempMap[itemNum] := true
        }

        newMenuItems := []
        for itemNum in newOrderIndices {
            newMenuItems.Push(menuItems[itemNum])
        }
        menuItems := newMenuItems

        SaveData()
        BuildMenu()
        UpdateTrayTooltip()
        MsgBox("Menu order updated successfully.", "Success")
    } catch Error as e {
        MsgBox("Invalid input: " . e.Message, "Error")
    }
}

;------------------------------------------------------------------------------
; Function: MoveItemToCategory
; Params: *
; Returns: (see body) — behavior unchanged.
; Description: performs its core task the categories – shows message boxes; does string/regex processing
; Notes: Documentation added 2025-09-13. No code changes.
;------------------------------------------------------------------------------
MoveItemToCategory(*) {
    global menuItems, categories
    
    if (menuItems.Length = 0) {
        MsgBox("No menu items to move.", "No Items", "OK Iconi")
        return
    }
    
    LoadCategories()
    
    if (categories.Length <= 1) {
        debugMsg := "Categories available: " . categories.Length . "`n"
        for i, cat in categories {
            debugMsg .= i . ": '" . cat . "'`n"
        }
        
        result := MsgBox("Only " . categories.Length . " category available.`n`nCreate additional categories first using 'Category Management → Add New Category'.`n`nDEBUG INFO:`n" . debugMsg, "Need More Categories", "OKCancel")
        if (result = "Cancel") {
            LoadCategories()
            if (categories.Length > 1) {
                MsgBox("Categories reloaded! Found " . categories.Length . " categories. Please try again.", "Reload Success")
            }
        }
        return
    }

    menuList := "Select an item to move:`n`n"
    for index, item in menuItems {
        ; Show separator differently in the list
        displayText := (item.type = "separator") ? "--- Separator ---" : item.displayName
        menuList .= index . ": " . displayText . " [Currently in: " . item.category . "]`n"
    }

    itemIndexStr := InputBox(menuList, "Move Item to Category - Step 1: Select Item")
    if (itemIndexStr.Result != "OK" || itemIndexStr.Value = "")
        return

    try {
        itemIndex := Integer(itemIndexStr.Value)
        if (itemIndex <= 0 || itemIndex > menuItems.Length) {
            MsgBox("Invalid item number.", "Error")
            return
        }
        
        selectedItem := menuItems[itemIndex]
        displayText := (selectedItem.type = "separator") ? "--- Separator ---" : selectedItem.displayName
        
        categoryList := "Select destination category for '" . displayText . "':`n`n"
        categoryList .= "Current category: " . selectedItem.category . "`n`n"
        categoryList .= "Available categories (Total: " . categories.Length . "):`n"
        
        categoryCount := 0
        for i, category in categories {
            categoryCount++
            cleanCategory := Trim(category)
            
            if (cleanCategory = "") {
                categoryList .= i . ": (EMPTY CATEGORY)`n"
            } else if (cleanCategory = selectedItem.category) {
                categoryList .= i . ": " . cleanCategory . " (CURRENT)`n"
            } else {
                categoryList .= i . ": " . cleanCategory . "`n"
            }
        }
        
        ; Fix 4: Removed leftover [DEBUG] file-path line that was leaking an
        ; internal path into the end-user dialog. The [WARNING] count mismatch
        ; message is also removed — it was a development artefact and the
        ; situation it describes (count != Length) cannot actually happen.

        categoryIndexStr := InputBox(categoryList, "Move Item to Category - Step 2: Select Destination")
        if (categoryIndexStr.Result != "OK" || categoryIndexStr.Value = "")
            return
            
        try {
            categoryIndex := Integer(categoryIndexStr.Value)
            if (categoryIndex <= 0 || categoryIndex > categories.Length) {
                MsgBox("Invalid category number. Please enter a number between 1 and " . categories.Length . ".", "Error")
                return
            }
            
            newCategory := Trim(categories[categoryIndex])
            oldCategory := selectedItem.category
            
            if (newCategory = oldCategory) {
                MsgBox("Item is already in the '" . newCategory . "' category.", "No Change", "OK Iconi")
                return
            }
            
            if (newCategory = "") {
                MsgBox("Selected category is empty. Please choose a valid category.", "Error")
                return
            }
            
            selectedItem.category := newCategory
            
            if (SaveData()) {
                BuildMenu()
                UpdateTrayTooltip()
                MsgBox("✅ ITEM MOVED SUCCESSFULLY!`n`n" . "Item: " . displayText . "`n" . "From: " . oldCategory . "`n" . "To: " . newCategory, "Move Complete")
            } else {
                selectedItem.category := oldCategory
                MsgBox("❌ FAILED to save changes! Item category restored.", "Save Failed", "OK Iconx")
            }
            
        } catch {
            MsgBox("Invalid category number. Please enter a number between 1 and " . categories.Length . ".", "Error")
        }
        
    } catch {
        MsgBox("Invalid item number. Please enter a number between 1 and " . menuItems.Length . ".", "Error")
    }
}

;------------------------------------------------------------------------------
; Function: ShowSystemStatus
; Params: *
; Returns: (see body) — behavior unchanged.
; Description: performs its core task – shows message boxes
; Notes: Documentation added 2025-09-13. No code changes.
;------------------------------------------------------------------------------
ShowSystemStatus(*) {
    global menuItems, categories, hotkeys, autostrings, currentLaunchHotkey, enableInstructions
    
    statusInfo := "=== SYSTEM STATUS ===`n`n"
    statusInfo .= "✅ Wayfinder Menu - Running`n`n"
    
    statusInfo .= "📊 LOADED DATA:`n"
    statusInfo .= "• " . menuItems.Length . " menu items`n"
    statusInfo .= "• " . hotkeys.Count . " hotkeys`n"
    statusInfo .= "• " . autostrings.Count . " autostrings`n"
    statusInfo .= "• " . categories.Length . " categories`n`n"
    
    statusInfo .= "⚙️ CURRENT SETTINGS:`n"
    ; Convert hotkey format for display
    displayHotkey := StrReplace(currentLaunchHotkey, "#", "Win+")
    displayHotkey := StrReplace(displayHotkey, "^", "Ctrl+")
    displayHotkey := StrReplace(displayHotkey, "!", "Alt+")
    displayHotkey := StrReplace(displayHotkey, "+", "Shift+")
    statusInfo .= "• Launch Hotkey: " . displayHotkey . "`n"
    statusInfo .= "• Show Instructions: " . (enableInstructions ? "Enabled" : "Disabled") . "`n`n"
    
    if (categories.Length > 0) {
        statusInfo .= "📂 CATEGORIES:`n"
        for i, category in categories {
            itemCount := 0
            separatorCount := 0
            for item in menuItems {
                if (item.HasOwnProp("category") && item.category = category) {
                    if (item.type = "separator") {
                        separatorCount++
                    } else {
                        itemCount++
                    }
                }
            }
            totalCount := itemCount + separatorCount
            categoryText := "• " . category . " (" . totalCount . " items"
            if (separatorCount > 0) {
                categoryText .= ", " . separatorCount . " separators"
            }
            categoryText .= ")`n"
            statusInfo .= categoryText
        }
        statusInfo .= "`n"
    }
    
    statusInfo .= "💾 DATA FILES:`n"
    statusInfo .= "• menu_items.txt: " . (FileExist(DataPath("menu_items.txt")) ? "✅ EXISTS" : "❌ MISSING") . "`n"
    statusInfo .= "• categories.txt: " . (FileExist(DataPath("categories.txt")) ? "✅ EXISTS" : "❌ MISSING") . "`n"
    statusInfo .= "• hotkeys.txt: " . (FileExist(DataPath("hotkeys.txt")) ? "✅ EXISTS" : "❌ MISSING") . "`n"
    statusInfo .= "• autostrings.txt: " . (FileExist(DataPath("autostrings.txt")) ? "✅ EXISTS" : "❌ MISSING") . "`n"
    statusInfo .= "• settings.txt: " . (FileExist(DataPath("settings.txt")) ? "✅ EXISTS" : "❌ MISSING") . "`n`n"
    
    statusInfo .= "📂 LOCATION: " . A_ScriptDir . "`n"
    statusInfo .= "⌨️ HOTKEY: " . displayHotkey . " to show menu"
    
    MsgBox(statusInfo, "System Status")
}

;------------------------------------------------------------------------------
; Function: ShowCategoryDebug
; Params: *
; Returns: (see body) — behavior unchanged.
; Description: performs its core task the categories – shows message boxes; does string/regex processing
; Notes: Documentation added 2025-09-13. No code changes.
;------------------------------------------------------------------------------
ShowCategoryDebug(*) {
    global categories, A_ScriptDir
    
    debugInfo := "=== CATEGORY DEBUG ===`n`n"
    debugInfo .= "📂 CATEGORIES IN MEMORY:`n"
    debugInfo .= "Total: " . categories.Length . "`n"
    
    for i, category in categories {
        debugInfo .= i . ": '" . category . "'`n"
    }
    
    debugInfo .= "`n💾 CATEGORIES FILE:`n"
    filePath := DataPath("categories.txt")
    debugInfo .= "Path: " . filePath . "`n"
    debugInfo .= "Exists: " . (FileExist(filePath) ? "YES" : "NO") . "`n"
    
    if (FileExist(filePath)) {
        try {
            fileContent := FileRead(filePath, "UTF-8")
            debugInfo .= "Size: " . StrLen(fileContent) . " characters`n"
            debugInfo .= "Content:`n"
            if (Trim(fileContent) = "") {
                debugInfo .= "  (EMPTY FILE)`n"
            } else {
                lines := StrSplit(fileContent, "`n", "`r")
                for i, line in lines {
                    line := Trim(line)
                    if (line != "") {
                        debugInfo .= "  Line " . i . ": '" . line . "'`n"
                    }
                }
            }
        } catch Error as e {
            debugInfo .= "ERROR READING: " . e.Message . "`n"
        }
    }
    
    debugInfo .= "`n📄 ACTIONS:`nClick OK to reload categories from file"
    
    result := MsgBox(debugInfo, "Category Debug", "OKCancel")
    
    if (result = "OK") {
        oldCount := categories.Length
        LoadCategories()
        newCount := categories.Length
        
        MsgBox("Categories reloaded!`n`nBefore: " . oldCount . " categories`nAfter: " . newCount . " categories", "Reload Complete")
    }
}

;------------------------------------------------------------------------------
; Function: ShowDebugInfo
; Params: *
; Returns: (see body) — behavior unchanged.
; Description: performs its core task – shows message boxes
; Notes: Documentation added 2025-09-13. No code changes.
;------------------------------------------------------------------------------
ShowDebugInfo(*) {
    global menuItems, categories, hotkeys, autostrings
    
    debugInfo := "=== DEBUG INFORMATION ===`n`n"
    debugInfo .= "Script Directory: " . A_ScriptDir . "`n`n"
    
    debugInfo .= "Categories: " . categories.Length . "`n"
    for i, cat in categories {
        debugInfo .= "  " . i . ": " . cat . "`n"
    }
    
    debugInfo .= "`nMenu Items: " . menuItems.Length . "`n"
    for i, item in menuItems {
        if (item.HasOwnProp("displayName") && item.HasOwnProp("category") && item.HasOwnProp("type")) {
            displayText := (item.type = "separator") ? "--- Separator ---" : item.displayName
            debugInfo .= "  " . i . ": " . displayText . " [" . item.category . "] (" . item.type . ")`n"
        } else {
            debugInfo .= "  " . i . ": INVALID ITEM (missing properties)`n"
        }
    }
    
    debugInfo .= "`nHotkeys: " . hotkeys.Count . "`n"
    for hotkey, path in hotkeys {
        debugInfo .= "  " . hotkey . " -> " . path . "`n"
    }
    
    debugInfo .= "`nAutoStrings: " . autostrings.Count . "`n"
    for trigger, replacement in autostrings {
        debugInfo .= "  " . trigger . " -> " . replacement . "`n"
    }
    
    debugInfo .= "`nFiles:`n"
    debugInfo .= "  menu_items.txt: " . (FileExist(DataPath("menu_items.txt")) ? "EXISTS" : "MISSING")
    if (FileExist(DataPath("menu_items.txt"))) {
        try {
            fileContent := FileRead(DataPath("menu_items.txt"), "UTF-8")
            debugInfo .= " (" . StrLen(fileContent) . " chars)"
        } catch {
            debugInfo .= " (READ ERROR)"
        }
    }
    debugInfo .= "`n"
    
    debugInfo .= "  categories.txt: " . (FileExist(DataPath("categories.txt")) ? "EXISTS" : "MISSING") . "`n"
    debugInfo .= "  hotkeys.txt: " . (FileExist(DataPath("hotkeys.txt")) ? "EXISTS" : "MISSING") . "`n"
    debugInfo .= "  autostrings.txt: " . (FileExist(DataPath("autostrings.txt")) ? "EXISTS" : "MISSING") . "`n"
    
    MsgBox(debugInfo, "Debug Information")
}

;------------------------------------------------------------------------------
; Function: ShowFileContents
; Params: *
; Returns: (see body) — behavior unchanged.
; Description: performs its core task – shows message boxes; does string/regex processing
; Notes: Documentation added 2025-09-13. No code changes.
;------------------------------------------------------------------------------
ShowFileContents(*) {
    content := "=== FILE CONTENTS ===`n`n"
    
    content .= "menu_items.txt:`n"
    if (FileExist(DataPath("menu_items.txt"))) {
        try {
            fileContent := FileRead(DataPath("menu_items.txt"), "UTF-8")
            if (Trim(fileContent) = "") {
                content .= "  (EMPTY FILE)`n"
            } else {
                content .= "  " . StrReplace(fileContent, "`n", "`n  ") . "`n"
            }
        } catch Error as e {
            content .= "  ERROR READING: " . e.Message . "`n"
        }
    } else {
        content .= "  (FILE DOES NOT EXIST)`n"
    }
    
    content .= "`ncategories.txt:`n"
    if (FileExist(DataPath("categories.txt"))) {
        try {
            fileContent := FileRead(DataPath("categories.txt"), "UTF-8")
            if (Trim(fileContent) = "") {
                content .= "  (EMPTY FILE)`n"
            } else {
                content .= "  " . StrReplace(fileContent, "`n", "`n  ") . "`n"
            }
        } catch Error as e {
            content .= "  ERROR READING: " . e.Message . "`n"
        }
    } else {
        content .= "  (FILE DOES NOT EXIST)`n"
    }
    
    MsgBox(content, "File Contents")
}

;------------------------------------------------------------------------------
; Function: TestSave
; Params: *
; Returns: (see body) — behavior unchanged.
; Description: saves – shows message boxes
; Notes: Documentation added 2025-09-13. No code changes.
;------------------------------------------------------------------------------
TestSave(*) {
    global A_ScriptDir
    
    testFile := A_ScriptDir . "\test_write.tmp"
    testContent := "Test write at " . A_Now
    
    try {
        FileAppend(testContent, testFile, "UTF-8")
        readContent := FileRead(testFile, "UTF-8")
        FileDelete(testFile)
        
        if (readContent = testContent) {
            MsgBox("✅ WRITE TEST SUCCESSFUL!", "Write Test Passed")
        } else {
            MsgBox("❌ WRITE TEST FAILED! Content mismatch.", "Write Test Failed", "OK Iconx")
        }
    } catch Error as e {
        MsgBox("❌ WRITE TEST FAILED! Error: " . e.Message, "Write Test Failed", "OK Iconx")
    }
}

;------------------------------------------------------------------------------
; Function: ForceSave
; Params: *
; Returns: (see body) — behavior unchanged.
; Description: saves – shows message boxes
; Notes: Documentation added 2025-09-13. No code changes.
;------------------------------------------------------------------------------
ForceSave(*) {
    global menuItems, hotkeys, autostrings
    
    previewMsg := "FORCE SAVE ATTEMPT:`n`n"
    previewMsg .= "Current data in memory:`n"
    previewMsg .= "• " . menuItems.Length . " menu items`n"
    previewMsg .= "• " . hotkeys.Count . " hotkeys`n"  
    previewMsg .= "• " . autostrings.Count . " autostrings`n"
    previewMsg .= "• " . categories.Length . " categories`n`n"
    
    if (menuItems.Length > 0) {
        previewMsg .= "Menu items to save:`n"
        for i, item in menuItems {
            if (i <= 5) {
                displayText := (item.type = "separator") ? "--- Separator ---" : item.displayName
                previewMsg .= "  " . i . ": " . displayText . " [" . item.category . "]`n"
            } else if (i = 6) {
                previewMsg .= "   and " . (menuItems.Length - 5) . " more`n"
                break
            }
        }
        previewMsg .= "`n"
    }
    
    previewMsg .= "Location: " . GetDataDir() . "`n`nProceed with save?"
    
    result := MsgBox(previewMsg, "Force Save Preview", "YesNo")
    if (result = "No") {
        return
    }
    
    if (SaveData()) {
        MsgBox("✅ FORCE SAVE SUCCESSFUL!", "Force Save Complete")
    } else {
        MsgBox("❌ FORCE SAVE FAILED! Check file permissions.", "Force Save Failed", "OK Iconx")
    }
}

;------------------------------------------------------------------------------
; Function: LoadSettings
; Params: (none)
; Returns: (see body) — behavior unchanged.
; Description: loads – shows message boxes; does string/regex processing
; Notes: Documentation added 2025-09-13. No code changes.
;------------------------------------------------------------------------------
LoadSettings() {
    global currentLaunchHotkey, enableInstructions, settingsLoaded, contextMenuHotkey, createContextHotkey, addContextHotkey, quickRefHotkey, useMiddleMouse
    global updateSkippedVersion, updateRemindAfter
    
    ; Set defaults
    currentLaunchHotkey := "#Space"
    enableInstructions := true
    contextMenuHotkey := "^!m"
    createContextHotkey := "^!n"
    addContextHotkey := "^!a"
    quickRefHotkey := "^!r"
    useMiddleMouse := true
    updateSkippedVersion := ""
    updateRemindAfter := ""
    
    try {
        filePath := DataPath("settings.txt")
        if (FileExist(filePath)) {
            fileContent := FileRead(filePath, "UTF-8")
            if (Trim(fileContent) != "") {
                lines := StrSplit(fileContent, "`n", "`r")
                for line in lines {
                    line := Trim(line)
                    if (line != "" && InStr(line, "=")) {
                        parts := StrSplit(line, "=", , 2)
                        if (parts.Length >= 2) {
                            key := Trim(parts[1])
                            value := Trim(parts[2])
                            
                            if (key = "LaunchHotkey") {
                                currentLaunchHotkey := UnescapeData(value)
                            } else if (key = "ShowInstructions") {
                                enableInstructions := (value = "true")
                            } else if (key = "ContextMenuHotkey") {
                                contextMenuHotkey := UnescapeData(value)
                            } else if (key = "CreateContextHotkey") {
                                createContextHotkey := UnescapeData(value)
                            } else if (key = "AddContextHotkey") {
                                addContextHotkey := UnescapeData(value)
                            } else if (key = "QuickRefHotkey") {
                                quickRefHotkey := UnescapeData(value)
                            } else if (key = "UseMiddleMouse") {
                                useMiddleMouse := (value = "true")
                            } else if (key = "UpdateSkippedVersion") {
                                updateSkippedVersion := value
                            } else if (key = "UpdateRemindAfter") {
                                updateRemindAfter := value
                            }
                }
            }
        }
        settingsLoaded := true
        }
    }
    }
    catch Error as e {
        MsgBox("Error loading settings: " . e.Message, "Settings Load Error", "OK Iconx")
        ; Use defaults on error
        currentLaunchHotkey := "#Space"
        enableInstructions := true
        contextMenuHotkey := "^!m"
        createContextHotkey := "^!n"
        addContextHotkey := "^!a"
        quickRefHotkey := "^!r"
    useMiddleMouse := true
        settingsLoaded := true
    }
}

; Function to get installed applications from multiple sources
;------------------------------------------------------------------------------
; Function: GetInstalledApplications
; Params: (none)
; Returns: (see body) — behavior unchanged.
; Description: retrieves the installation
; Notes: Documentation added 2025-09-13. No code changes.
;------------------------------------------------------------------------------
GetInstalledApplications() {
    installedApps := []
    
    ; Method 1: Try registry approach
    try {
        registryApps := GetAppsFromRegistry()
        for app in registryApps {
            if (IsValidApplication(app.name, app.path)) {
                installedApps.Push(app)
            }
        }
    } catch Error as e {
        ; Registry method failed, continue with other methods
    }
    
    ; Method 2: Scan common application directories
    try {
        directoryApps := GetAppsFromDirectories()
        for app in directoryApps {
            if (IsValidApplication(app.name, app.path)) {
                ; Check for duplicates
                isDuplicate := false
                for existingApp in installedApps {
                    if (existingApp.path = app.path) {
                        isDuplicate := true
                        break
                    }
                }
                if (!isDuplicate) {
                    installedApps.Push(app)
                }
            }
        }
    } catch {
        ; Directory scanning failed
    }
    
    ; Method 3: Get Start Menu shortcuts as fallback
    try {
        startMenuApps := GetAppsFromStartMenu()
        for app in startMenuApps {
            if (IsValidApplication(app.name, app.path)) {
                ; Check for duplicates
                isDuplicate := false
                for existingApp in installedApps {
                    if (existingApp.path = app.path || existingApp.name = app.name) {
                        isDuplicate := true
                        break
                    }
                }
                if (!isDuplicate) {
                    installedApps.Push(app)
                }
            }
        }
    } catch {
        ; Start menu scanning failed
    }
    
    ; Method 4: Add Windows built-in applications
    try {
        builtinApps := GetWindowsBuiltinApps()
        for app in builtinApps {
            ; Check for duplicates
            isDuplicate := false
            for existingApp in installedApps {
                if (existingApp.path = app.path || existingApp.name = app.name) {
                    isDuplicate := true
                    break
                }
            }
            if (!isDuplicate) {
                installedApps.Push(app)
            }
        }
    } catch {
        ; Built-in apps scanning failed
    }
    
    ; Sort applications alphabetically by name
    if (installedApps.Length > 0) {
        installedApps := SortApplications(installedApps)
    }
    
    return installedApps
}

; Function to validate if an application should be included
;------------------------------------------------------------------------------
; Function: IsValidApplication
; Params: appName, appPath
; Returns: (see body) — behavior unchanged.
; Description: Convert to lowercase for case-insensitive checking
; Notes: Documentation added 2025-09-13. No code changes.
;------------------------------------------------------------------------------
IsValidApplication(appName, appPath) {
    ; Convert to lowercase for case-insensitive checking
    nameLower := StrLower(appName)
    pathLower := StrLower(appPath)
    
    ; Skip if name is too short
    if (StrLen(appName) < 3) {
        return false
    }
    
    ; Always allow Windows built-in applications (in System32 or Windows directory)
    if (InStr(pathLower, "\system32\") > 0 || InStr(pathLower, "\windows\") > 0) {
        ; Still filter out obvious system junk even in system directories
        systemJunk := ["unins", "setup", "install", "update", "crash", "dump", "log"]
        for junk in systemJunk {
            if (InStr(nameLower, junk) > 0) {
                return false
            }
        }
        return true  ; Allow all other System32/Windows apps
    }
    
    ; For non-system apps, apply stricter filtering
    
    ; Skip uninstallers and setup programs
    unwantedNames := [
        "unins", "uninstall", "uninst", "remove", "setup", "install", 
        "updater", "update", "launcher", "helper", "service", "driver",
        "redistributable", "runtime", "framework", "hotfix", "patch",
        "maintenance", "repair", "diagnostic", "troubleshoot", "crash",
        "error", "debug", "log", "temp", "cache", "backup"
    ]
    
    for unwanted in unwantedNames {
        if (InStr(nameLower, unwanted) > 0) {
            return false
        }
    }
    
    ; Skip if path contains unwanted directories
    unwantedPaths := [
        "unins", "uninstall", "setup", "install", "temp", "cache", 
        "backup", "log", "debug", "crash", "update", "patch"
    ]
    
    for unwanted in unwantedPaths {
        if (InStr(pathLower, unwanted) > 0) {
            return false
        }
    }
    
    ; Skip Windows system files and updates
    systemExclusions := [
        "kb", "hotfix", "security update", "update for", "microsoft visual c++",
        "vcredist", ".net framework", "directx", "windows sdk", "windows driver"
    ]
    
    for exclusion in systemExclusions {
        if (InStr(nameLower, exclusion) > 0) {
            return false
        }
    }
    
    ; Must be a valid executable file OR script file
    if (!FileExist(appPath)) {
        return false
    }
    
    ; Define valid file extensions for applications and scripts
    validExtensions := [".exe", ".ahk", ".bat", ".cmd", ".ps1", ".vbs", ".js", ".py", ".lnk"]
    
    isValidFile := false
    for ext in validExtensions {
        if (InStr(pathLower, ext) > 0) {
            isValidFile := true
            break
        }
    }
    
    if (!isValidFile) {
        return false
    }
    
    return true
}

; Method 4: Get Windows built-in applications
;------------------------------------------------------------------------------
; Function: GetWindowsBuiltinApps
; Params: (none)
; Returns: (see body) — behavior unchanged.
; Description: retrieves the GUI
; Notes: Documentation added 2025-09-13. No code changes.
;------------------------------------------------------------------------------
GetWindowsBuiltinApps() {
    builtinApps := []
    
    ; Common Windows applications with their typical paths
    windowsApps := [
        {name: "Notepad", paths: [A_WinDir . "\System32\notepad.exe", A_WinDir . "\notepad.exe"]},
        {name: "Calculator", paths: [A_WinDir . "\System32\calc.exe"]},
        {name: "Paint", paths: [A_WinDir . "\System32\mspaint.exe"]},
        {name: "Command Prompt", paths: [A_WinDir . "\System32\cmd.exe"]},
        {name: "PowerShell", paths: [A_WinDir . "\System32\WindowsPowerShell\v1.0\powershell.exe"]},
        {name: "Registry Editor", paths: [A_WinDir . "\regedit.exe"]},
        {name: "Task Manager", paths: [A_WinDir . "\System32\taskmgr.exe"]},
        {name: "Control Panel", paths: [A_WinDir . "\System32\control.exe"]},
        {name: "File Explorer", paths: [A_WinDir . "\explorer.exe"]},
        {name: "Character Map", paths: [A_WinDir . "\System32\charmap.exe"]},
        {name: "Magnifier", paths: [A_WinDir . "\System32\magnify.exe"]},
        {name: "On-Screen Keyboard", paths: [A_WinDir . "\System32\osk.exe"]},
        {name: "System Information", paths: [A_WinDir . "\System32\msinfo32.exe"]},
        {name: "Disk Cleanup", paths: [A_WinDir . "\System32\cleanmgr.exe"]},
        {name: "Event Viewer", paths: [A_WinDir . "\System32\eventvwr.exe"]},
        {name: "System Configuration", paths: [A_WinDir . "\System32\msconfig.exe"]},
        {name: "Windows Media Player", paths: [A_ProgramFiles . "\Windows Media Player\wmplayer.exe"]},
        {name: "Internet Explorer", paths: [A_ProgramFiles . "\Internet Explorer\iexplore.exe"]},
        {name: "WordPad", paths: [A_ProgramFiles . "\Windows NT\Accessories\wordpad.exe", A_WinDir . "\System32\write.exe"]}
    ]
    
    ; Check for newer Windows 10/11 apps (these might not exist on older systems)
    win10Apps := [
        {name: "Windows Terminal", paths: [A_AppData . "\..\Local\Microsoft\WindowsApps\wt.exe"]},
        {name: "Snip & Sketch", paths: [A_WinDir . "\System32\ScreenSketch.exe"]},
        {name: "Windows Security", paths: [A_WinDir . "\System32\SecHealthUI.exe"]},
        {name: "Snipping Tool", paths: [A_WinDir . "\System32\SnippingTool.exe"]}
    ]
    
    ; Combine all Windows apps
    allWindowsApps := []
    for app in windowsApps {
        allWindowsApps.Push(app)
    }
    for app in win10Apps {
        allWindowsApps.Push(app)
    }
    
    ; Check which ones exist
    for app in allWindowsApps {
        for appPath in app.paths {
            if (FileExist(appPath)) {
                builtinApps.Push({
                    name: app.name,
                    path: appPath
                })
                break  ; Use first valid path found
            }
        }
    }
    
    return builtinApps
}

; Method 1: Get applications from Windows registry
;------------------------------------------------------------------------------
; Function: GetAppsFromRegistry
; Params: (none)
; Returns: (see body) — behavior unchanged.
; Description: retrieves – manages directories; reads/writes registry keys
; Notes: Documentation added 2025-09-13. No code changes.
;------------------------------------------------------------------------------
GetAppsFromRegistry() {
    installedApps := []
    
    ; Registry keys where installed applications are listed
    registryKeys := [
        "HKEY_LOCAL_MACHINE\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall",
        "HKEY_LOCAL_MACHINE\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall",
        "HKEY_CURRENT_USER\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall"
    ]
    
    for regKey in registryKeys {
        try {
            ; Use Loop Reg to enumerate subkeys
            Loop Reg, regKey, "K" {  ; K = Keys only
                subKeyPath := regKey . "\" . A_LoopRegName
                
                try {
                    ; Read application information
                    displayName := RegRead(subKeyPath, "DisplayName")
                    
                    ; Skip if no display name
                    if (displayName = "" || StrLen(displayName) < 3) {
                        continue
                    }
                    
                    ; Try to get executable path
                    executablePath := ""
                    
                    ; Try DisplayIcon first
                    try {
                        displayIcon := RegRead(subKeyPath, "DisplayIcon")
                        if (displayIcon != "") {
                            cleanIconPath := StrSplit(displayIcon, ",")[1]
                            cleanIconPath := StrReplace(cleanIconPath, '"', '')  ; Remove quotes
                            if (FileExist(cleanIconPath) && InStr(cleanIconPath, ".exe")) {
                                executablePath := cleanIconPath
                            }
                        }
                    } catch {
                    }
                    
                    ; Try InstallLocation if no exe found yet
                    if (executablePath = "") {
                        try {
                            installLocation := RegRead(subKeyPath, "InstallLocation")
                            if (installLocation != "" && DirExist(installLocation)) {
                                ; Look for main executable
                                Loop Files, installLocation . "\*.exe", "F" {
                                    ; Prefer exe that matches app name
                                    if (InStr(A_LoopFileName, StrReplace(displayName, " ", "")) > 0) {
                                        executablePath := A_LoopFileFullPath
                                        break
                                    } else if (executablePath = "") {
                                        executablePath := A_LoopFileFullPath  ; Use first exe as fallback
                                    }
                                }
                            }
                        } catch {
                        }
                    }
                    
                    ; Add to list if we found a valid executable (validation done in main function)
                    if (executablePath != "" && FileExist(executablePath)) {
                        installedApps.Push({
                            name: displayName,
                            path: executablePath
                        })
                    }
                    
                } catch {
                    continue  ; Skip problematic entries
                }
            }
        } catch {
            continue  ; Skip problematic registry keys
        }
    }
    
    return installedApps
}

; Method 2: Scan common application directories
;------------------------------------------------------------------------------
; Function: GetAppsFromDirectories
; Params: (none)
; Returns: (see body) — behavior unchanged.
; Description: retrieves – manages directories
; Notes: Documentation added 2025-09-13. No code changes.
;------------------------------------------------------------------------------
GetAppsFromDirectories() {
    installedApps := []
    
    ; Common directories where applications are installed
    searchDirs := [
        A_ProgramFiles,
        A_ProgramFiles . " (x86)",
        A_AppData . "\Local\Programs"
    ]
    
    for searchDir in searchDirs {
        if (!DirExist(searchDir)) {
            continue
        }
        
        try {
            ; Look for exe files in subdirectories (limit depth to avoid performance issues)
            Loop Files, searchDir . "\*\*.exe", "F" {
                ; Skip system directories
                if (InStr(A_LoopFileDir, "Windows") || InStr(A_LoopFileDir, "System32") || 
                    InStr(A_LoopFileDir, "SysWOW64")) {
                    continue
                }
                
                ; Get application name from folder or filename
                folderName := StrSplit(A_LoopFileDir, "\")[-1]  ; Last folder name
                fileName := StrReplace(A_LoopFileName, ".exe", "")
                
                ; Use folder name if it looks like an app name, otherwise use filename
                appName := (StrLen(folderName) > 2 && !InStr(folderName, "bin")) ? folderName : fileName
                
                installedApps.Push({
                    name: appName,
                    path: A_LoopFileFullPath
                })
                
                ; Limit to prevent too many entries from directory scanning
                if (installedApps.Length > 100) {
                    break
                }
            }
        } catch {
            continue
        }
        
        ; Break if we have enough apps already
        if (installedApps.Length > 100) {
            break
        }
    }
    
    return installedApps
}

; Method 3: Get applications from Start Menu shortcuts
;------------------------------------------------------------------------------
; Function: GetAppsFromStartMenu
; Params: (none)
; Returns: (see body) — behavior unchanged.
; Description: retrieves the menu – manages directories
; Notes: Documentation added 2025-09-13. No code changes.
;------------------------------------------------------------------------------
GetAppsFromStartMenu() {
    installedApps := []
    
    ; Start menu directories
    startMenuDirs := [
        A_AppData . "\Microsoft\Windows\Start Menu\Programs"
    ]
    
    ; Add system-wide start menu if exists
    try {
        programDataPath := EnvGet("PROGRAMDATA")
        if (programDataPath != "") {
            startMenuDirs.Push(programDataPath . "\Microsoft\Windows\Start Menu\Programs")
        }
    } catch {
    }
    
    for startMenuDir in startMenuDirs {
        if (!DirExist(startMenuDir)) {
            continue
        }
        
        try {
            ; Look for .lnk files
            Loop Files, startMenuDir . "\*.lnk", "F R" {
                ; Get shortcut target
                try {
                    shortcut := ComObject("WScript.Shell").CreateShortcut(A_LoopFileFullPath)
                    targetPath := shortcut.TargetPath
                    
                    if (targetPath != "" && FileExist(targetPath) && InStr(targetPath, ".exe")) {
                        appName := StrReplace(A_LoopFileName, ".lnk", "")
                        
                        installedApps.Push({
                            name: appName,
                            path: targetPath
                        })
                    }
                } catch {
                    continue
                }
            }
        } catch {
            continue
        }
    }
    
    return installedApps
}

; Helper function to sort applications alphabetically
;------------------------------------------------------------------------------
; Function: SortApplications
; Params: apps
; Returns: (see body) — behavior unchanged.
; Description: Simple bubble sort for the applications array
; Notes: Documentation added 2025-09-13. No code changes.
;------------------------------------------------------------------------------
SortApplications(apps) {
    ; Simple bubble sort for the applications array
    n := apps.Length
    if (n <= 1) {
        return apps
    }
    
    ; Bubble sort implementation
    Loop n - 1 {
        i := A_Index
        Loop n - i {
            j := A_Index
            if (StrCompare(apps[j].name, apps[j+1].name, false) > 0) {
                ; Swap applications
                temp := apps[j]
                apps[j] := apps[j+1] 
                apps[j+1] := temp
            }
        }
    }
    return apps
}

; Application Selector Dialog
;------------------------------------------------------------------------------
; Function: ShowApplicationSelector
; Params: title := "Select Application"
; Returns: (see body) — behavior unchanged.
; Description: Create the application selector GUI
; Notes: Documentation added 2025-09-13. No code changes.
;------------------------------------------------------------------------------
ShowApplicationSelector(title := "Select Application") {
    ; Create the application selector GUI
    appGui := Gui("+Resize -MaximizeBox", title)
    
    WFX_AppIconApply(appGui)
    
    ; Add instruction label
    instructionLabel := appGui.Add("Text", "x10 y10 w580", "Select an application from the list below, or click 'Browse' to choose manually:")
    
    ; Add application list (ListView control)
    appList := appGui.Add("ListView", "x10 y35 w580 h280 Grid Lines", ["Application Name", "Path"])
    
    ; Add debug button and status label
    debugBtn := appGui.Add("Button", "x10 y325 w80 h25", "&Debug")
    forceWinAppsBtn := appGui.Add("Button", "x100 y325 w120 h25", "Force Win Apps")
    statusLabel := appGui.Add("Text", "x10 y355 w350", "Loading installed applications")
    
    ; Add management buttons
    selectBtn := appGui.Add("Button", "x420 y355 w80 h30 Default Disabled", "&Select")
    browseBtn := appGui.Add("Button", "x510 y355 w80 h30", "&Browse")
    
    ; Variables to track selection
    selectedAppPath := ""
    loadedApps := []
    
    ; Load applications in background
    try {
        statusLabel.Text := "Scanning registry and directories"
        installedApps := GetInstalledApplications()
        loadedApps := installedApps.Clone()  ; Store for debugging
        
        ; Populate the list
        appList.Delete()
        for app in installedApps {
            appList.Add(, app.name, app.path)
        }
        
        if (installedApps.Length > 0) {
            statusLabel.Text := "Found " . installedApps.Length . " installed applications"
            selectBtn.Enabled := false
        } else {
            statusLabel.Text := "No applications found. Click Debug for details or use Browse."
            selectBtn.Enabled := false
        }
        
    } catch Error as e {
        statusLabel.Text := "Error loading applications: " . e.Message
        selectBtn.Enabled := false
    }
    
    ; Event handlers
    selectBtn.OnEvent("Click", SelectAppHandler)
    browseBtn.OnEvent("Click", BrowseAppHandler)
    debugBtn.OnEvent("Click", DebugAppHandler)
    forceWinAppsBtn.OnEvent("Click", ForceWinAppsHandler)
    appList.OnEvent("ItemSelect", AppListHandler)
    appList.OnEvent("DoubleClick", SelectAppHandler)  ; Double-click to select
    
    ; Define event handler functions
    SelectAppHandler(*) {
        selectedRow := appList.GetNext()
        if (selectedRow > 0) {
            selectedAppPath := appList.GetText(selectedRow, 2)  ; Get path from second column
            appGui.Destroy()
        } else {
            MsgBox("Please select an application from the list.", "No Selection", "OK Icon!")
        }
    }
    
    BrowseAppHandler(*) {
        startMenuPath := GetStartMenuPath()
        
        ; Updated filter to include script files along with applications
        fileFilter := "All Supported Files (*.exe; *.lnk; *.ahk; *.bat; *.cmd; *.ps1; *.vbs; *.js; *.py)|*.exe;*.lnk;*.ahk;*.bat;*.cmd;*.ps1;*.vbs;*.js;*.py|" .
                     "Applications (*.exe; *.lnk)|*.exe;*.lnk|" .
                     "Script Files (*.ahk; *.bat; *.cmd; *.ps1; *.vbs; *.js; *.py)|*.ahk;*.bat;*.cmd;*.ps1;*.vbs;*.js;*.py|" .
                     "AutoHotkey Scripts (*.ahk)|*.ahk|" .
                     "Batch Files (*.bat; *.cmd)|*.bat;*.cmd|" .
                     "PowerShell Scripts (*.ps1)|*.ps1|" .
                     "All Files (*.*)|*.*"
        
        browsedPath := FileSelect(1, startMenuPath, "Select application or script manually:", fileFilter)
        if (browsedPath != "") {
            selectedAppPath := browsedPath
            appGui.Destroy()
        }
    }
    
    ForceWinAppsHandler(*) {
        ; Force add common Windows applications by trying multiple paths
        forcePaths := [
            {name: "Notepad", paths: [
                A_WinDir . "\System32\notepad.exe",
                A_WinDir . "\notepad.exe",
                "C:\Windows\System32\notepad.exe",
                "C:\Windows\notepad.exe"
            ]},
            {name: "Calculator", paths: [
                A_WinDir . "\System32\calc.exe",
                "C:\Windows\System32\calc.exe"
            ]},
            {name: "Paint", paths: [
                A_WinDir . "\System32\mspaint.exe",
                "C:\Windows\System32\mspaint.exe"
            ]},
            {name: "Command Prompt", paths: [
                A_WinDir . "\System32\cmd.exe",
                "C:\Windows\System32\cmd.exe"
            ]},
            {name: "Task Manager", paths: [
                A_WinDir . "\System32\taskmgr.exe",
                "C:\Windows\System32\taskmgr.exe"
            ]}
        ]
        
        addedCount := 0
        addedApps := ""
        
        for app in forcePaths {
            for tryPath in app.paths {
                if (FileExist(tryPath)) {
                    ; Check if already in list
                    alreadyExists := false
                    Loop appList.GetCount() {
                        existingPath := appList.GetText(A_Index, 2)
                        if (existingPath = tryPath) {
                            alreadyExists := true
                            break
                        }
                    }
                    
                    if (!alreadyExists) {
                        appList.Add(, app.name, tryPath)
                        addedCount++
                        addedApps .= app.name . ", "
                    }
                    break  ; Use first working path
                }
            }
        }
        
        if (addedCount > 0) {
            addedApps := RTrim(addedApps, ", ")
            statusLabel.Text := "Force-added " . addedCount . " Windows apps: " . addedApps
        } else {
            statusLabel.Text := "No additional Windows apps found to add"
        }
    }
    
    DebugAppHandler(*) {
        ; Show debug information
        debugInfo := "=== APPLICATION DISCOVERY COMPREHENSIVE DEBUG ===`n`n"
        
        debugInfo .= "Total applications found: " . loadedApps.Length . "`n`n"
        
        ; Test Windows directory and system paths
        debugInfo .= "WINDOWS SYSTEM PATHS TEST:`n"
        debugInfo .= "A_WinDir = " . A_WinDir . "`n"
        debugInfo .= "Windows exists: " . (DirExist(A_WinDir) ? "✅ YES" : "❌ NO") . "`n"
        debugInfo .= "System32 exists: " . (DirExist(A_WinDir . "\System32") ? "✅ YES" : "❌ NO") . "`n`n"
        
        ; Test specific executable paths with multiple variations
        debugInfo .= "SPECIFIC EXECUTABLE TESTS:`n"
        
        ; Test Notepad paths
        notepadPaths := [
            A_WinDir . "\System32\notepad.exe",
            A_WinDir . "\notepad.exe",
            "C:\Windows\System32\notepad.exe",
            "C:\Windows\notepad.exe"
        ]
        debugInfo .= "Notepad paths tested:`n"
        notepadFound := false
        for path in notepadPaths {
            exists := FileExist(path)
            debugInfo .= "  " . path . " → " . (exists ? "✅ EXISTS" : "❌ MISSING") . "`n"
            if (exists && !notepadFound) {
                notepadFound := true
                isValid := IsValidApplication("Notepad", path)
                debugInfo .= "    Validation: " . (isValid ? "✅ PASSED" : "❌ FAILED") . "`n"
            }
        }
        
        ; Test Paint paths
        paintPaths := [
            A_WinDir . "\System32\mspaint.exe",
            "C:\Windows\System32\mspaint.exe"
        ]
        debugInfo .= "Paint paths tested:`n"
        paintFound := false
        for path in paintPaths {
            exists := FileExist(path)
            debugInfo .= "  " . path . " → " . (exists ? "✅ EXISTS" : "❌ MISSING") . "`n"
            if (exists && !paintFound) {
                paintFound := true
                isValid := IsValidApplication("Paint", path)
                debugInfo .= "    Validation: " . (isValid ? "✅ PASSED" : "❌ FAILED") . "`n"
            }
        }
        
        ; Test Calculator paths
        calcPaths := [
            A_WinDir . "\System32\calc.exe",
            "C:\Windows\System32\calc.exe"
        ]
        debugInfo .= "Calculator paths tested:`n"
        calcFound := false
        for path in calcPaths {
            exists := FileExist(path)
            debugInfo .= "  " . path . " → " . (exists ? "✅ EXISTS" : "❌ MISSING") . "`n"
            if (exists && !calcFound) {
                calcFound := true
                isValid := IsValidApplication("Calculator", path)
                debugInfo .= "    Validation: " . (isValid ? "✅ PASSED" : "❌ FAILED") . "`n"
            }
        }
        
        ; Test built-in apps function directly
        debugInfo .= "`nBUILT-IN APPS FUNCTION TEST:`n"
        try {
            builtinAppsTest := GetWindowsBuiltinApps()
            debugInfo .= "GetWindowsBuiltinApps() returned: " . builtinAppsTest.Length . " apps`n"
            
            if (builtinAppsTest.Length > 0) {
                debugInfo .= "Built-in apps discovered:`n"
                for app in builtinAppsTest {
                    isValid := IsValidApplication(app.name, app.path)
                    debugInfo .= "  • " . app.name . " → " . app.path . " [" . (isValid ? "VALID" : "INVALID") . "]`n"
                }
            } else {
                debugInfo .= "No built-in apps were discovered by the function!`n"
            }
            
        } catch Error as e {
            debugInfo .= "❌ Error in GetWindowsBuiltinApps(): " . e.Message . "`n"
        }
        
        ; Test registry access
        debugInfo .= "`nREGISTRY ACCESS TEST:`n"
        try {
            Loop Reg, "HKEY_LOCAL_MACHINE\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall", "K" {
                debugInfo .= "✅ Can read HKLM Uninstall registry`n"
                break
            }
        } catch Error as e {
            debugInfo .= "❌ Cannot read HKLM registry: " . e.Message . "`n"
            debugInfo .= "  (This is normal for non-administrator accounts)`n"
        }
        
        debugInfo .= "`nADMINISTRATIVE RIGHTS IMPACT:`n"
        debugInfo .= "• Built-in Windows apps should ALWAYS be visible regardless of admin rights`n"
        debugInfo .= "• If Notepad/Paint are missing, this suggests a Windows installation issue`n"
        debugInfo .= "• Registry-based apps require admin rights for HKLM access`n"
        debugInfo .= "• User apps (HKCU) and Start Menu should work without admin rights`n"
        
        ; Show current applications in the list
        if (loadedApps.Length > 0) {
            debugInfo .= "`nCURRENT APPLICATION LIST (first 10):`n"
            sampleCount := Min(10, loadedApps.Length)
            Loop sampleCount {
                app := loadedApps[A_Index]
                debugInfo .= A_Index . ": " . app.name . "`n   → " . app.path . "`n"
            }
            if (loadedApps.Length > 10) {
                debugInfo .= " and " . (loadedApps.Length - 10) . " more`n"
            }
        }
        
        debugInfo .= "`nRECOMMENDATIONS:`n"
        debugInfo .= "• Use 'Force Win Apps' button to manually add missing Windows apps`n"
        debugInfo .= "• If paths exist but apps don't appear, validation might be too strict`n"
        debugInfo .= "• Use Browse button for manual selection`n"
        debugInfo .= "• Check Windows installation if basic apps like Notepad are missing`n"
        
        ; Create a scrollable text dialog for the debug info
        ShowTextDialog("Comprehensive Application Debug", debugInfo)
    }
    
    AppListHandler(ctrl, item, selected) {
        ; Enable/disable select button based on selection
        hasSelection := (appList.GetNext() > 0)
        selectBtn.Enabled := hasSelection
        
        if (selected && item > 0) {
            appName := appList.GetText(item, 1)
            appPath := appList.GetText(item, 2)
            statusLabel.Text := "Selected: " . appName
        }
    }
    
    CloseAppHandler(*) {
        selectedAppPath := ""
        appGui.Destroy()
    }
    
    ; Window close handlers
    appGui.OnEvent("Close", CloseAppHandler)
    appGui.OnEvent("Escape", CloseAppHandler)
    
    ; Handle window resize
    appGui.OnEvent("Size", ResizeAppGui)
    
    ResizeAppGui(guiObj, MinMax, Width, Height) {
        if (MinMax = -1)  ; Minimized
            return
            
        ; Resize application list
        appList.Move(, , Width - 30, Height - 120)
        
        ; Move status and buttons
        debugBtn.Move(, Height - 85)
        forceWinAppsBtn.Move(, Height - 85)
        statusLabel.Move(, Height - 55, Width - 200)
        selectBtn.Move(Width - 180, Height - 55)
        browseBtn.Move(Width - 90, Height - 55)
    }
    
    ; Show the dialog
    appGui.Show("w620 h410")
    
    ; Wait for the dialog to close
    WinWaitClose(appGui.Hwnd)
    
    return selectedAppPath
}

; Function to get the appropriate Start Menu path based on Windows version
;------------------------------------------------------------------------------
; Function: GetStartMenuPath
; Params: (none)
; Returns: (see body) — behavior unchanged.
; Description: retrieves the menu – manages directories; shows message boxes
; Notes: Documentation added 2025-09-13. No code changes.
;------------------------------------------------------------------------------
GetStartMenuPath() {
    try {
        ; These are the paths where Start Menu shortcuts (.lnk files) are stored
        ; User-specific Start Menu shortcuts
        userStartMenu := A_AppData . "\Microsoft\Windows\Start Menu\Programs"
        
        ; Get ProgramData path for system-wide Start Menu shortcuts
        programDataPath := EnvGet("PROGRAMDATA")
        if (programDataPath = "") {
            programDataPath := EnvGet("ALLUSERSPROFILE")  ; Fallback for older systems
        }
        if (programDataPath = "") {
            programDataPath := "C:\ProgramData"  ; Hard fallback
        }
        
        ; System-wide Start Menu shortcuts  
        allUsersStartMenu := programDataPath . "\Microsoft\Windows\Start Menu\Programs"
        
        ; Debug: Check which paths exist (remove this after testing)
        debugMsg := "Start Menu Path Detection:`n"
        debugMsg .= "User Start Menu: " . userStartMenu . " - " . (DirExist(userStartMenu) ? "EXISTS" : "NOT FOUND") . "`n"
        debugMsg .= "All Users Start Menu: " . allUsersStartMenu . " - " . (DirExist(allUsersStartMenu) ? "EXISTS" : "NOT FOUND") . "`n"
        
        ; Prioritize user start menu first (contains user-installed apps)
        if (DirExist(userStartMenu)) {
            ; MsgBox(debugMsg . "`nUsing: " . userStartMenu, "Start Menu Debug", "OK")  ; Uncomment for debugging
            return userStartMenu
        } else if (DirExist(allUsersStartMenu)) {
            ; MsgBox(debugMsg . "`nUsing: " . allUsersStartMenu, "Start Menu Debug", "OK")  ; Uncomment for debugging
            return allUsersStartMenu
        } else {
            ; Only fallback to Program Files if Start Menu paths completely fail
            ; MsgBox(debugMsg . "`nFALLBACK: Using Program Files", "Start Menu Debug", "OK")  ; Uncomment for debugging
            return A_ProgramFiles
        }
        
    } catch Error as e {
        ; If anything fails, default to Program Files
        return A_ProgramFiles
    }
}
;------------------------------------------------------------------------------
; Function: SaveSettings
; Params: (none)
; Returns: (see body) — behavior unchanged.
; Description: saves – shows message boxes
; Notes: Documentation added 2025-09-13. No code changes.
;------------------------------------------------------------------------------
SaveSettings() {
    if (!IsDataDirReady())
        return false
    global currentLaunchHotkey, enableInstructions, contextMenuHotkey, createContextHotkey, addContextHotkey, quickRefHotkey, useMiddleMouse
    global updateSkippedVersion, updateRemindAfter

    content := ""
    content .= "LaunchHotkey=" . EscapeData(currentLaunchHotkey) . "`n"
    content .= "ShowInstructions=" . (enableInstructions ? "true" : "false") . "`n"
    content .= "ContextMenuHotkey=" . EscapeData(contextMenuHotkey) . "`n"
    content .= "CreateContextHotkey=" . EscapeData(createContextHotkey) . "`n"
    content .= "AddContextHotkey=" . EscapeData(addContextHotkey) . "`n"
    content .= "QuickRefHotkey=" . EscapeData(quickRefHotkey) . "`n"
    content .= "UseMiddleMouse=" . (useMiddleMouse ? "true" : "false") . "`n"
    content .= "UpdateSkippedVersion=" . updateSkippedVersion . "`n"
    content .= "UpdateRemindAfter=" . updateRemindAfter . "`n"
    
    try {
        filePath := DataPath("settings.txt")
        WF_WriteFile(filePath, content)
        return true
    } catch Error as e {
        MsgBox("ERROR saving settings: " . e.Message, "Settings Save Error", "OK Iconx")
        return false
    }
}

;------------------------------------------------------------------------------
; Function: ApplyLaunchHotkey
; Params: (none)
; Returns: (see body) — behavior unchanged.
; Description: applies – registers or alters hotkeys; shows message boxes
; Notes: Documentation added 2025-09-13. No code changes.
;------------------------------------------------------------------------------
ApplyLaunchHotkey() {
    global currentLaunchHotkey, boundLaunchHotkey

    ; Release the hotkey bound earlier in this run, if it is changing.
    if (boundLaunchHotkey != "" && boundLaunchHotkey != currentLaunchHotkey) {
        try Hotkey(boundLaunchHotkey, "Off")
    }

    ; "On" matters: a hotkey that was switched off stays off when it is only
    ; given a new function.
    try {
        Hotkey(currentLaunchHotkey, ShowMyMenu, "On")
        boundLaunchHotkey := currentLaunchHotkey
    } catch Error as e {
        MsgBox("Error setting launch hotkey " . currentLaunchHotkey . ": " . e.Message . "`nReverting to Win+Space", "Hotkey Error", "OK Iconx")
        currentLaunchHotkey := "#Space"
        try {
            Hotkey("#Space", ShowMyMenu, "On")
            boundLaunchHotkey := "#Space"
        } catch {
        }
    }
}
    
;------------------------------------------------------------------------------
; Function: ApplyMiddleMouseOption
; Params: (none)
; Returns: (see body) — behavior unchanged.
; Description: applies – registers or alters hotkeys
; Notes: Documentation added 2025-09-13. No code changes.
;------------------------------------------------------------------------------
ApplyMiddleMouseOption() {
    global useMiddleMouse
    if (useMiddleMouse) {
        try Hotkey("MButton", ShowMyMenu, "On")
    } else {
        ; Ignore the error raised when the hotkey was never bound.
        try Hotkey("MButton", "Off")
    }
}
;------------------------------------------------------------------------------
; Function: TrayTooltipSafe
; Params: text
; Returns: (see body) — behavior unchanged.
; Description: Resolve the built-in safely without tripping #Warn or older builds.
; Notes: Documentation added 2025-09-13. No code changes.
;------------------------------------------------------------------------------
TrayTooltipSafe(text) {
    ; Windows limits tray tooltips to 127 characters.
    try A_IconTip := SubStr(text, 1, 127)
}



;------------------------------------------------------------------------------
; Function: ApplyBuiltinHotkeys
; Params: (none)
; Returns: (see body) — behavior unchanged.
; Description: applies – registers or alters hotkeys; shows message boxes
; Notes: Documentation added 2025-09-13. No code changes.
;------------------------------------------------------------------------------
ApplyBuiltinHotkeys() {
    global contextMenuHotkey, createContextHotkey, addContextHotkey, quickRefHotkey, boundBuiltinHotkeys

    ; Release every built-in hotkey bound earlier in this run, one at a time,
    ; so a missing one cannot stop the others from being released.
    for oldKey in boundBuiltinHotkeys {
        try Hotkey(oldKey, "Off")
    }
    boundBuiltinHotkeys := []

    contextMenuHotkey   := WF_BindBuiltinHotkey(contextMenuHotkey,   "^!m", ShowContextMenu,       "context menu")
    createContextHotkey := WF_BindBuiltinHotkey(createContextHotkey, "^!n", CreateContextCategory, "create context")
    addContextHotkey    := WF_BindBuiltinHotkey(addContextHotkey,    "^!a", AddToCurrentContext,   "add context")
    quickRefHotkey      := WF_BindBuiltinHotkey(quickRefHotkey,      "^!r", ShowQuickReference,    "quick reference")
}

; Binds one built-in hotkey and returns the key that ended up bound.
; Falls back to the default key when the stored one is not valid.
WF_BindBuiltinHotkey(key, defaultKey, callback, label) {
    global boundBuiltinHotkeys
    if (key = "")
        return key
    try {
        Hotkey(key, callback, "On")
        boundBuiltinHotkeys.Push(key)
        return key
    } catch Error as e {
        MsgBox("Error setting " . label . " hotkey " . key . ": " . e.Message, "Hotkey Error", "OK Iconx")
    }
    try {
        Hotkey(defaultKey, callback, "On")
        boundBuiltinHotkeys.Push(defaultKey)
    } catch {
    }
    return defaultKey
}

;------------------------------------------------------------------------------
; Function: AppExit
; Params: *
; Returns: (see body) — behavior unchanged.
; Description: performs its core task
; Notes: Documentation added 2025-09-13. No code changes.
;------------------------------------------------------------------------------
AppExit(*) {
    global activeHotkeys
    SaveData()
    SaveSettings()
    CleanupHotkeys()
    ExitApp
}
;------------------------------------------------------------------------------
; Function: HandleExit
; Params: ExitReason, ExitCode
; Returns: (see body) — behavior unchanged.
; Description: performs its core task
; Notes: Documentation added 2025-09-13. No code changes.
;------------------------------------------------------------------------------
HandleExit(ExitReason, ExitCode) {
    global activeHotkeys, suppressFileCreation
    ; During install migration or when not in an active data directory,
    ; do NOT create/save files in the current folder.
    if (suppressFileCreation || !IsDataDirReady()) {
        CleanupHotkeys()
        return
    }
    ; Every change is saved when it is made, so this is a safety net for log off
    ; and shutdown. Skip it when another copy is taking over ("Single") or on a
    ; reload, so data files edited by hand are not overwritten with old contents.
    if (ExitReason != "Single" && ExitReason != "Reload" && ExitReason != "Exit") {
        SaveData()
        SaveSettings()
    }
    CleanupHotkeys()
}

; Writes a data file safely: the new contents go to a temporary file that then
; replaces the real one, so a crash or shutdown part-way through cannot leave an
; empty or missing data file. The previous contents are kept as <name>.bak.
WF_WriteFile(filePath, content) {
    if (FileExist(filePath)) {
        old := ""
        try old := FileRead(filePath, "UTF-8")
        if (old == content)
            return
        if (Trim(old, " `t`r`n") != "")
            try FileCopy(filePath, filePath . ".bak", true)
    }
    tmpPath := filePath . ".tmp"
    if (FileExist(tmpPath))
        FileDelete(tmpPath)
    FileAppend(content, tmpPath, "UTF-8")
    FileMove(tmpPath, filePath, true)
}

;------------------------------------------------------------------------------
; Function: LoadData
; Params: (none)
; Returns: (see body) — behavior unchanged.
; Description: loads – shows message boxes; does string/regex processing; works with JSON/objects
; Notes: Documentation added 2025-09-13. No code changes.
;------------------------------------------------------------------------------
LoadData() {
    global menuItems, hotkeys, autostrings, categories
    
    menuItems := []
    hotkeys := Map()
    autostrings := Map()
    
    LoadCategories()
    
    maxIdFound := 0
    
    ; Fix 8: Track lines that fail to parse so we can warn the user instead of
    ; silently dropping their data. skippedLines collects the 1-based line
    ; number and a short reason for each failure.
    skippedLines := []

    try {
        filePath := DataPath("menu_items.txt")
        if (FileExist(filePath)) {
            fileContent := FileRead(filePath, "UTF-8")

            if (Trim(fileContent) != "") {
                lines := StrSplit(fileContent, "`n", "`r")
                itemsLoaded := 0

                for lineNum, line in lines {
                    line := Trim(line)
                    if (line != "") {
                        parts := StrSplit(line, "|")

                        if (parts.Length >= 6) {
                            try {
                                id := Integer(parts[5])
                                if (id > maxIdFound) {
                                    maxIdFound := id
                                }
                                category := UnescapeData(parts[6])

                                if (!HasValue(categories, category)) {
                                    categories.Push(category)
                                }

                                newItem := {
                                    type: UnescapeData(parts[1]),
                                    name: UnescapeData(parts[2]),
                                    displayName: UnescapeData(parts[3]),
                                    path: UnescapeData(parts[4]),
                                    id: id,
                                    category: category
                                }

                                menuItems.Push(newItem)
                                itemsLoaded++
                            } catch Error as e {
                                skippedLines.Push("Line " . lineNum . ": " . e.Message . " — " . SubStr(line, 1, 60))
                                continue
                            }
                        } else if (parts.Length >= 4) {
                            try {
                                id := Integer(parts[4])
                                if (id > maxIdFound) {
                                    maxIdFound := id
                                }
                                rawName := UnescapeData(parts[2])

                                displayName := rawName
                                if (InStr(displayName, ": ")) {
                                    displayName := SubStr(displayName, InStr(displayName, ": ") + 2)
                                }

                                newItem := {
                                    type: UnescapeData(parts[1]),
                                    name: rawName,
                                    displayName: displayName,
                                    path: UnescapeData(parts[3]),
                                    id: id,
                                    category: "Main"
                                }

                                menuItems.Push(newItem)
                                itemsLoaded++
                            } catch Error as e {
                                skippedLines.Push("Line " . lineNum . ": " . e.Message . " — " . SubStr(line, 1, 60))
                                continue
                            }
                        } else if (parts.Length >= 3) {
                            try {
                                maxIdFound++
                                rawName := UnescapeData(parts[2])

                                displayName := rawName
                                if (InStr(displayName, ": ")) {
                                    displayName := SubStr(displayName, InStr(displayName, ": ") + 2)
                                }

                                newItem := {
                                    type: UnescapeData(parts[1]),
                                    name: rawName,
                                    displayName: displayName,
                                    path: UnescapeData(parts[3]),
                                    id: maxIdFound,
                                    category: "Main"
                                }

                                menuItems.Push(newItem)
                                itemsLoaded++
                            } catch Error as e {
                                skippedLines.Push("Line " . lineNum . ": " . e.Message . " — " . SubStr(line, 1, 60))
                                continue
                            }
                        } else if (parts.Length > 0 && parts.Length < 3) {
                            ; Too few fields to parse in any format — record it.
                            skippedLines.Push("Line " . lineNum . ": too few fields (" . parts.Length . ") — " . SubStr(line, 1, 60))
                        }
                    }
                }
            }
        }
    } catch Error as e {
        MsgBox("Error loading menu items file: " . e.Message, "Load Error", "OK Iconx")
        menuItems := []
    }

    ; Fix 8: Alert the user if any lines were unreadable.
    if (skippedLines.Length > 0) {
        detail := ""
        for entry in skippedLines {
            detail .= "  • " . entry . "`n"
        }
        MsgBox(skippedLines.Length . " line(s) in menu_items.txt could not be loaded and were skipped:`n`n"
            . detail . "`n"
            . "Your other items loaded normally. To inspect the raw file, open the tray icon menu and choose Troubleshooting, then Show File Contents.",
            "Load Warning — Corrupted Lines", "OK Icon!")
    }

    try {
        filePath := DataPath("hotkeys.txt")
        if (FileExist(filePath)) {
            fileContent := FileRead(filePath, "UTF-8")
            if (Trim(fileContent) != "") {
                lines := StrSplit(fileContent, "`n", "`r")
                for line in lines {
                    line := Trim(line)
                    if (line != "") {
                        parts := StrSplit(line, "|", , 2)
                        if (parts.Length >= 2) {
                            hotkeys[UnescapeData(parts[1])] := UnescapeData(parts[2])
                        }
                    }
                }
            }
        }
    } catch Error as e {
        MsgBox("Error loading hotkeys file: " . e.Message, "Load Error", "OK Iconx")
        hotkeys := Map()
    }
    
    try {
        filePath := DataPath("autostrings.txt")
        if (FileExist(filePath)) {
            fileContent := FileRead(filePath, "UTF-8")
            if (Trim(fileContent) != "") {
                lines := StrSplit(fileContent, "`n", "`r")
                for line in lines {
                    line := LTrim(line)   ; keep trailing spaces: they can be part of the replacement text
                    if (Trim(line) != "") {
                        parts := StrSplit(line, "|", , 2)
                        if (parts.Length >= 2) {
                            autostrings[UnescapeData(parts[1])] := UnescapeData(parts[2])
                        }
                    }
                }
            }
        }
    } catch Error as e {
        MsgBox("Error loading autostrings file: " . e.Message, "Load Error", "OK Iconx")
        autostrings := Map()
    }
}

;------------------------------------------------------------------------------
; Function: LoadCategories
; Params: (none)
; Returns: (see body) — behavior unchanged.
; Description: loads – shows message boxes; does string/regex processing
; Notes: Documentation added 2025-09-13. No code changes.
;------------------------------------------------------------------------------
LoadCategories() {
    global categories
    
    categories := ["Main"]
    
    try {
        filePath := DataPath("categories.txt")
        if (FileExist(filePath)) {
            fileContent := FileRead(filePath, "UTF-8")
            if (Trim(fileContent) != "") {
                lines := StrSplit(fileContent, "`n", "`r")
                tempCategories := []
                
                for line in lines {
                    line := Trim(line)
                    if (line != "") {
                        categoryName := UnescapeData(line)
                        if (categoryName != "" && !HasValue(tempCategories, categoryName)) {
                            tempCategories.Push(categoryName)
                        }
                    }
                }
                
                if (tempCategories.Length > 0) {
                    categories := tempCategories
                }
            }
        }
        
        if (!HasValue(categories, "Main")) {
            categories.Push("Main")
        }
    } catch Error as e {
        MsgBox("Error loading categories: " . e.Message, "Load Error", "OK Iconx")
        categories := ["Main"]
    }
}
;------------------------------------------------------------------------------
; Function: SaveData
; Params: (none)
; Returns: (see body) — behavior unchanged.
; Description: saves – shows message boxes
; Notes: Documentation added 2025-09-13. No code changes.
;------------------------------------------------------------------------------
SaveData() {
    if (!IsDataDirReady())
        return false
    global menuItems, hotkeys, autostrings, categories
    
    if (!SaveCategories()) {
        return false
    }
    
    content := ""
    itemCount := 0
    for item in menuItems {
        if (item.HasOwnProp("type") && item.HasOwnProp("name") && item.HasOwnProp("displayName") && item.HasOwnProp("path") && item.HasOwnProp("id") && item.HasOwnProp("category")) {
            content .= EscapeData(item.type) . "|" . EscapeData(item.name) . "|" . EscapeData(item.displayName) . "|" . EscapeData(item.path) . "|" . item.id . "|" . EscapeData(item.category) . "`n"
            itemCount++
        }
    }
    
    try {
        filePath := DataPath("menu_items.txt")
        WF_WriteFile(filePath, content)
        
        if (FileExist(filePath)) {
            try {
                verifyContent := FileRead(filePath, "UTF-8")
                if (verifyContent != content) {
                    MsgBox("WARNING: File verification failed for menu_items.txt", "Save Warning", "OK Icon!")
                }
            } catch {
                MsgBox("WARNING: Could not verify menu_items.txt after saving", "Save Warning", "OK Icon!")
            }
        } else {
            MsgBox("CRITICAL ERROR: menu_items.txt was not created!", "Save Error", "OK Iconx")
            return false
        }
    } catch Error as e {
        MsgBox("CRITICAL ERROR saving menu items: " . e.Message, "Save Error", "OK Iconx")
        return false
    }
    
    content := ""
    for hotkey, appPath in hotkeys {
        content .= EscapeData(hotkey) . "|" . EscapeData(appPath) . "`n"
    }
    try {
        filePath := DataPath("hotkeys.txt")
        WF_WriteFile(filePath, content)
    } catch Error as e {
        MsgBox("ERROR saving hotkeys: " . e.Message, "Save Error", "OK Iconx")
        return false
    }
    
    content := ""
    for trigger, replacement in autostrings {
        content .= EscapeData(trigger) . "|" . EscapeData(replacement) . "`n"
    }
    try {
        filePath := DataPath("autostrings.txt")
        WF_WriteFile(filePath, content)
    } catch Error as e {
        MsgBox("ERROR saving autostrings: " . e.Message, "Save Error", "OK Iconx")
        return false
    }
    
    ; Also save settings
    SaveSettings()
    
    return true
}

;------------------------------------------------------------------------------
; Function: SaveCategories
; Params: (none)
; Returns: (see body) — behavior unchanged.
; Description: saves – shows message boxes
; Notes: Documentation added 2025-09-13. No code changes.
;------------------------------------------------------------------------------
SaveCategories() {
    global categories
    content := ""
    
    for category in categories {
        content .= EscapeData(category) . "`n"
    }
    
    try {
        filePath := DataPath("categories.txt")
        
        WF_WriteFile(filePath, content)
        
        if (FileExist(filePath)) {
            try {
                verifyContent := FileRead(filePath, "UTF-8")
                if (verifyContent = content) {
                    return true
                } else {
                    MsgBox("WARNING: Category file verification failed!", "Save Verification Failed", "OK Icon!")
                    return false
                }
            } catch Error as e {
                MsgBox("WARNING: Could not verify categories.txt after saving: " . e.Message, "Verification Error", "OK Icon!")
                return true
            }
        } else {
            MsgBox("CRITICAL: categories.txt was not created", "File Creation Failed", "OK Iconx")
            return false
        }
        
    } catch Error as e {
        MsgBox("ERROR saving categories: " . e.Message, "Save Error", "OK Iconx")
        return false
    }
}

;------------------------------------------------------------------------------
; Function: ReloadAllData
; Params: *
; Returns: (see body) — behavior unchanged.
; Description: loads – shows message boxes
; Notes: Documentation added 2025-09-13. No code changes.
;------------------------------------------------------------------------------
ReloadAllData(*) {
    global menuItems, hotkeys, autostrings, categories
    
    oldItemCount := menuItems.Length
    oldHotkeyCount := hotkeys.Count
    oldAutostringCount := autostrings.Count
    oldCategoryCount := categories.Length
    
    CleanupHotkeys()
    
    LoadData()
    
    BuildMenu()
    
    ApplyStoredHotkeys()
    ApplyStoredAutostrings()
    
    UpdateTrayTooltip()
    
    result := "✅ DATA RELOAD COMPLETE!`n`n"
    result .= "Before reload: " . oldItemCount . " items, " . oldHotkeyCount . " hotkeys, " . oldAutostringCount . " autostrings, " . oldCategoryCount . " categories`n"
    result .= "After reload: " . menuItems.Length . " items, " . hotkeys.Count . " hotkeys, " . autostrings.Count . " autostrings, " . categories.Length . " categories`n`n"
    
    if (menuItems.Length != oldItemCount) {
        result .= "⚠ Item count changed! Check files for issues.`n"
    }
    
    result .= "`nLocation: " . GetDataDir()
    
    MsgBox(result, "Reload Complete")
}

;------------------------------------------------------------------------------
; Function: EscapeData
; Params: str
; Returns: (see body) — behavior unchanged.
; Description: performs its core task
; Notes: Documentation added 2025-09-13. No code changes.
;------------------------------------------------------------------------------
EscapeData(str) {
    return StrReplace(StrReplace(str, "|", "&#124;"), "`n", "&#10;")
}

;------------------------------------------------------------------------------
; Function: UnescapeData
; Params: str
; Returns: (see body) — behavior unchanged.
; Description: performs its core task
; Notes: Documentation added 2025-09-13. No code changes.
;------------------------------------------------------------------------------
UnescapeData(str) {
    return StrReplace(StrReplace(str, "&#124;", "|"), "&#10;", "`n")
}

;------------------------------------------------------------------------------
; Function: HasValue
; Params: arr, value
; Returns: (see body) — behavior unchanged.
; Description: performs its core task
; Notes: Documentation added 2025-09-13. No code changes.
;------------------------------------------------------------------------------
HasValue(arr, value) {
    for item in arr {
        if (item = value)
            return true
    }
    return false
}
;------------------------------------------------------------------------------
; Function: UpdateTrayTooltip
; Params: (none)
; Returns: (see body) — behavior unchanged.
; Description: updates the tray
; Notes: Documentation added 2025-09-13. No code changes.
;------------------------------------------------------------------------------
UpdateTrayTooltip() {
    global menuItems, hotkeys, autostrings, currentLaunchHotkey
    itemCount := menuItems.Length
    hotkeyCount := hotkeys.Count
    autostringCount := autostrings.Count

    displayHotkey := FormatHotkeyForDisplay(currentLaunchHotkey)

    tooltip := "Wayfinder Menu - " . displayHotkey . " to show menu"
    if (itemCount > 0 || hotkeyCount > 0 || autostringCount > 0) {
        tooltip .= "`nLoaded: " . itemCount . " items, " . hotkeyCount . " hotkeys, " . autostringCount . " autostrings"
    }
    TrayTooltipSafe(tooltip)
}

;------------------------------------------------------------------------------
; Function: IsDataDirReady
; Params: (none)
; Returns: (see body) — behavior unchanged.
; Description: retrieves – manages directories
; Notes: Documentation added 2025-09-13. No code changes.
;------------------------------------------------------------------------------
IsDataDirReady() {
    global DataDir
    return (DataDir != "" && DirExist(DataDir))
}


;------------------------------------------------------------------------------
; Function: EnsureRequiredFiles
; Params: (none)
; Returns: (see body) — behavior unchanged.
; Description: performs its core task
; Notes: Documentation added 2025-09-13. No code changes.
;------------------------------------------------------------------------------
EnsureRequiredFiles() {
    global suppressFileCreation
    if (suppressFileCreation || !IsDataDirReady() || (!isInstalled && !isPortableMode))
        return
    dir := GetDataDir()
    requiredFiles := ["menu_items.txt","categories.txt","hotkeys.txt","autostrings.txt","settings.txt"]
    for fileName in requiredFiles {
        filePath := dir . "\" . fileName
        try {
            if (!FileExist(filePath)) {
                FileAppend("", filePath, "UTF-8")
            }
        } catch {
        }
    }
}


;------------------------------------------------------------------------------
; Function: StrJoin
; Params: arr, delimiter
; Returns: (see body) — behavior unchanged.
; Description: performs its core task
; Notes: Documentation added 2025-09-13. No code changes.
;------------------------------------------------------------------------------
StrJoin(arr, delimiter) {
    result := ""
    for i, item in arr {
        if (i > 1) {
            result .= delimiter
        }
        result .= item
    }
    return result
}

;------------------------------------------------------------------------------
; Function: BuildMenu
; Params: (none)
; Returns: (see body) — behavior unchanged.
; Description: builds the menu – builds or updates menus
; Notes: Documentation added 2025-09-13. No code changes.
;------------------------------------------------------------------------------
BuildMenu() {
    global menuItems, categories, MyMenu, enableInstructions
    try {
        MyMenu.Delete()
    } catch {
    }
    
    ; Only add Instructions if enabled in settings
    if (enableInstructions) {
        MyMenu.Add("Instructions", ShowInstructions)
    }
    ; Names already used in the main menu. A menu holds one entry per name, so a
    ; second item with the same name would silently replace the first.
    usedMain := Map()
    usedMain.CaseSense := "Off"
    for reserved in ["Instructions", "Edit Menu", "Exit"]
        usedMain[reserved] := true
    
    ; --- Create the "Add New" submenu with separator option ---
    AddNewSubMenu := Menu()
    AddNewSubMenu.Add("Open F&older", AddOpenFolderMenuItem)
    AddNewSubMenu.Add("Launch &Email", AddLaunchEmailMenuItem)
    AddNewSubMenu.Add("Open &File", AddOpenFileMenuItem)
    AddNewSubMenu.Add("Add &Website", AddWebsiteMenuItem)
    AddNewSubMenu.Add("Add &Note", AddNoteMenuItem)
    AddNewSubMenu.Add("Send &Keystroke", AddKeystrokeMenuItem)
    AddNewSubMenu.Add("Assign &Hotkey", AddAssignHotkeyMenuItem)
    AddNewSubMenu.Add()  ; Separator in submenu
    AddNewSubMenu.Add("Add &Separator", AddSeparatorMenuItem)

    ; --- Create the "Category Management" submenu ---
    ManageCategoriesSubMenu := Menu()
    ManageCategoriesSubMenu.Add("&Add New Category", AddNewCategory)
    if (categories.Length > 1) {
        ManageCategoriesSubMenu.Add("&Rename Category", RenameCategory)
        ManageCategoriesSubMenu.Add("&Delete Category", DeleteCategory)
        ManageCategoriesSubMenu.Add("&List Categories", ListCategories)
    }
    
    ; --- Create the main Edit Menu and attach the submenus ---
    EditMenu := Menu()
    EditMenu.Add("&Add New Menu Item", AddNewSubMenu)
    EditMenu.Add("&Category Management", ManageCategoriesSubMenu)
    EditMenu.Add("&Hotkey Management", HotkeyManagement)
    EditMenu.Add("Auto S&trings Management", AutoStringsManagement)
    EditMenu.Add()
    EditMenu.Add("&Settings", ShowSettings)
    EditMenu.Add("Sho&w Status", ShowSystemStatus)
    EditMenu.Add("Check for &Updates", (*) => WF_CheckForUpdate(true))
    EditMenu.Add("A&bout Wayfinder Menu", WF_ShowAbout)
    
    if (menuItems.Length > 0) {
        EditMenu.Add()
        EditMenu.Add("&Move Item to Category", MoveItemToCategory)
        EditMenu.Add("&Remove Menu Item", RemoveMenuItem)
        EditMenu.Add("Manage Menu &Order", ManageMenuOrder)
        EditMenu.Add("&Edit Note Content", EditExistingNote)
    }
    
    MyMenu.Add("Edit Menu", EditMenu)

    if (menuItems.Length > 0) {
        MyMenu.Add()

        for category in categories {
            categoryItems := []
            for item in menuItems {
                if (item.HasOwnProp("category") && item.category = category) {
                    categoryItems.Push(item)
                }
            }

            ; Fix C: Skip categories that contain only separators — an all-separator
            ; submenu is invalid in AHK v2 and would crash on the first subMenu.Add().
            hasRealItem := false
            for item in categoryItems {
                if (item.HasOwnProp("type") && item.type != "separator") {
                    hasRealItem := true
                    break
                }
            }

            if (categoryItems.Length > 0 && hasRealItem) {
                if (category = "Main") {
                    ; Add items directly to main menu, handling separators.
                    ; Fix A: Track whether a real item has been added yet so we never
                    ; emit a separator as the very first Main item (which would create
                    ; two consecutive separators right after the mandatory one above,
                    ; causing AHK to silently drop the user's separator).
                    ; Also skip a trailing separator to avoid a double-separator before Exit.
                    mainItemAdded := false
                    pendingSeparator := false
                    for item in categoryItems {
                        if (item.HasOwnProp("type") && item.HasOwnProp("id")) {
                            if (item.type = "separator") {
                                if (mainItemAdded) {
                                    ; Don't flush immediately — hold it until the next
                                    ; real item confirms it isn't trailing.
                                    pendingSeparator := true
                                }
                                ; If no real item yet, silently skip (can't lead with separator).
                            } else if (item.HasOwnProp("displayName")) {
                                if (pendingSeparator) {
                                    MyMenu.Add()   ; Flush the held separator now it's mid-list
                                    pendingSeparator := false
                                }
                                MyMenu.Add(WF_MenuLabel(item.displayName, usedMain), CreateMenuItemHandler(item.id))
                                mainItemAdded := true
                            }
                        }
                    }
                    ; pendingSeparator is intentionally NOT flushed here — a trailing
                    ; separator would collide with the mandatory separator before Exit.
                } else {
                    ; Create submenu for category, handling separators.
                    ; Fix A: Same pending-separator pattern so the submenu never starts
                    ; or ends with a separator (AHK v2 errors on subMenu.Add() when
                    ; the menu object is still empty).
                    subMenu := Menu()
                    usedSub := Map()
                    usedSub.CaseSense := "Off"
                    subItemAdded := false
                    pendingSubSep := false
                    for item in categoryItems {
                        if (item.HasOwnProp("type") && item.HasOwnProp("id")) {
                            if (item.type = "separator") {
                                if (subItemAdded) {
                                    pendingSubSep := true
                                }
                            } else if (item.HasOwnProp("displayName")) {
                                if (pendingSubSep) {
                                    subMenu.Add()
                                    pendingSubSep := false
                                }
                                subMenu.Add(WF_MenuLabel(item.displayName, usedSub), CreateMenuItemHandler(item.id))
                                subItemAdded := true
                            }
                        }
                    }
                    MyMenu.Add(WF_MenuLabel(category, usedMain), subMenu)
                }
            }
        }
    }

    MyMenu.Add()
    MyMenu.Add("Exit", AppExit)
}

; Returns a menu label for user text: "&" is shown literally instead of becoming
; an access key, and a name already used in that menu gets " (2)", " (3)"...
WF_MenuLabel(text, used) {
    base := StrReplace(text, "&", "&&")
    if (base = "")
        base := "(no name)"
    label := base
    n := 1
    while (used.Has(label)) {
        n += 1
        label := base . " (" . n . ")"
    }
    used[label] := true
    return label
}

; New Instructions Dialog Function
;------------------------------------------------------------------------------
; Function: ShowInstructions
; Params: *
; Returns: (see body) — behavior unchanged.
; Description: performs its core task
; Notes: Documentation added 2025-09-13. No code changes.
;------------------------------------------------------------------------------
ShowInstructions(*) {
instructionsText := GetInstructionsText()
; Create dialog similar to ShowTextDialog, but with a clickable Contact section
instrGui := Gui("+Resize -MaximizeBox", "Wayfinder Menu - Instructions")

WFX_AppIconApply(instrGui)

; Main instructions text (read-only Edit)
editCtl := instrGui.Add("Edit", "x10 y10 w600 h390 ReadOnly VScroll Multi")
editCtl.Text := StrReplace(instructionsText, "`n", "`r`n")

        ; Clickable Contact & Support links
        instrGui.Add("Text", "x10 y405 w600 +Wrap", "Contact & Support:")
        q := Chr(34)
        links := "Website: <a href=" . q . "https://eyetechanalytics.com" . q . ">eyetechanalytics.com</a>`n"
        links .= "Email: <a href=" . q . "mailto:wayfinder@eyetechanalytics.com" . q . ">wayfinder@eyetechanalytics.com</a>`n"
        links .= "Phone: <a href=" . q . "tel:+18593572940" . q . ">(859) 357-2940</a>"
        instrGui.Add("Link", "x10 y425 w600 h60", links)

okBtn := instrGui.Add("Button", "x260 y490 w90 h30 Default", "&OK")
okBtn.Focus()

okBtn.OnEvent("Click", (*) => instrGui.Destroy())
instrGui.OnEvent("Close", (*) => instrGui.Destroy())
instrGui.OnEvent("Escape", (*) => instrGui.Destroy())

; Set minimum size and show
instrGui.Show("w625 h540")
WinWaitClose(instrGui.Hwnd)
}

;------------------------------------------------------------------------------
; Function: GetInstructionsText
; Params: (none)
; Returns: (see body) — behavior unchanged.
; Description: retrieves – handles install/portable/user paths
; Notes: Documentation added 2025-09-13. No code changes.
;------------------------------------------------------------------------------
GetInstructionsText() {
    return "WAYFINDER MENU - COMPLETE INSTRUCTIONS`n`n" .
           "╔═══════════════════════════════════════════════════════════════════════════════════════╗`n`n" .
           "OVERVIEW:`n" .
           "This application creates a context-aware, customizable menu system that allows you to quickly access`n" .
           "folders, files, websites, emails, hotkeys, text notes, and keystroke sequences. All your items are saved`n" .
           "automatically and persist between sessions. The system now includes intelligent context detection`n" .
           "that creates app-specific and domain-specific categories automatically.`n`n" .
           "GETTING STARTED:`n" .
           "• Press your configured launch hotkey (default: Win+Space) to show the main menu anytime`n" .
           "• Press Ctrl+Alt+M for context-aware menu (shows items for focused app/website)`n" .
           "• Press Ctrl+Alt+N to create/switch to context category for current app/website`n" .
           "• Press Ctrl+Alt+A to quickly add items to the current context`n" .
           "• Press Ctrl+Alt+R to show quick reference of all hotkeys and autostrings`n" .
           "• Right-click the Wayfinder Menu icon in your system tray for Settings, Help, Check for Updates and more`n" .
           "• Access Settings through Edit Menu → Settings to customize launch hotkey and interface`n" .
           "• Your data is stored in text files in the same folder as this script`n`n" .
           
           "CONTEXT-AWARE FEATURES:`n`n" .
           "AUTOMATIC CONTEXT DETECTION:`n" .
           "• When focused on Word: Creates 'winword.exe' category for document-related items`n" .
           "• When focused on VS Code: Creates 'code.exe' category for coding tools`n" .
           "• When browsing GitHub: Creates 'github.com' category for repository shortcuts`n" .
           "• When browsing Google Docs: Creates 'docs.google.com' category for document links`n" .
           "• Falls back to app name if browser domain can't be detected`n`n" .
           
           "CONTEXT HOTKEYS:`n" .
           "• Ctrl+Alt+M: Show context menu (items for current app/website only)`n" .
           "• Ctrl+Alt+N: Create category for current context (app or domain)`n" .
           "• Ctrl+Alt+A: Add item to current context category`n" .
           "• Ctrl+Alt+R: Show quick reference of all hotkeys and autostrings`n`n" .
           
           "SMART MENU BEHAVIOR:`n" .
           "• Context menu shows only relevant items for your current work`n" .
           "• If no context category exists, offers to create one`n" .
           "• Always includes option to access full menu and management tools`n" .
           "• Seamlessly integrates with existing category system`n`n" .
           
           "MENU ITEM TYPES:`n`n" .
           "1. OPEN FOLDER - Opens a specified folder in Windows Explorer`n" .
           "   • Browse and select the folder using a graphical dialog`n" .
           "   • Give it a custom name for easy identification`n" .
           "   • Assigns to a category for organization`n`n" .
           "2. OPEN FILE - Opens a specific file with its default application`n" .
           "   • Browse and select any file type`n" .
           "   • Documents, images, videos, etc. will open with default programs`n" .
           "   • Custom name and category assignment`n`n" .
           "3. LAUNCH EMAIL - Opens your email client with pre-filled information`n" .
           "   • Specify recipient email address`n" .
           "   • Optional: Pre-fill subject line and message body`n" .
           "   • Perfect for frequently contacted people or templates`n`n" .
           "4. ADD WEBSITE - Opens a website URL in your default browser`n" .
           "   • Enter any website URL (http:// is added automatically if needed)`n" .
           "   • Bookmark frequently visited sites for quick access`n`n" .
           "5. ADD NOTE - Store and view text notes within the menu system`n" .
           "   • Create multi-line text notes with full formatting support`n" .
           "   • Enhanced editor with paste, clear, and undo functions`n" .
           "   • Character and line counting for reference`n" .
           "   • Resizable editor window for comfortable writing`n" .
           "   • View notes in a scrollable, read-only dialog`n" .
           "   • Perfect for storing information, reminders, or reference text`n`n" .
           "6. SEND KEYSTROKE - Execute keyboard shortcuts and text input`n" .
           "   • Visual keystroke builder with modifier checkboxes`n" .
           "   • Common key dropdown for easy selection`n" .
           "   • Real-time preview of keystroke sequence`n" .
           "   • Supports: Ctrl+S, Alt+F4, F5, text input, complex combinations`n" .
           "   • Perfect for automating repetitive keyboard actions`n" .
           "   • Examples: ^s (save), {F5} (refresh), ^{Home} (go to start)`n`n" .
           "7. ASSIGN HOTKEY - Create keyboard shortcuts for applications AND SCRIPTS`n" .
           "   • Dual input methods for both modifier keys and main keys`n" .
           "   • Check individual modifier boxes OR select common combinations from dropdown`n" .
           "   • Applications key is mutually exclusive with other modifiers`n" .
           "   • Type the main key manually OR select from comprehensive dropdown`n" .
           "   • Real-time preview shows the resulting hotkey combination`n" .
           "   • Advanced application discovery finds ALL installed programs`n" .
           "   • Includes Windows built-in apps (Notepad, Calculator, Paint, etc.)`n" .
           "   • SCRIPT FILE SUPPORT: AutoHotkey (.ahk), Batch (.bat, .cmd), PowerShell (.ps1), VBScript (.vbs), JavaScript (.js), Python (.py)`n" .
           "   • Intelligent script launching based on file extension`n" .
           "   • Intelligent filtering removes uninstallers and system junk`n" .
           "   • Alphabetically sorted list with search and browse options`n" .
           "   • Double-click to select or use Browse button for manual selection`n" .
           "   • Debug button shows discovery details if issues occur`n" .
           "   • Hotkeys work system-wide, even when menu is closed`n" .
           "   • Modify existing hotkeys or change target applications/scripts`n`n" .
           "8. ADD SEPARATOR - Visual menu dividers for organization`n" .
           "   • Creates horizontal lines to separate menu items`n" .
           "   • Helps organize long menus into logical sections`n" .
           "   • Can be added to any category or context`n" .
           "   • No functionality - purely visual organization tool`n" .
           "   • Can be moved, deleted, and reordered like other items`n`n" .
           
           "KEYBOARD SHORTCUTS:`n" .
           "• Launch hotkey (configurable in Settings): Show main menu`n" .
           "• Ctrl+Alt+M: Context-aware menu for focused app/website`n" .
           "• Ctrl+Alt+N: Create context category for current app/domain`n" .
           "• Ctrl+Alt+A: Add item to current context category`n" .
           "• Ctrl+Alt+R: Show quick reference of all hotkeys and autostrings`n" .
           "• In dialogs: Use arrow keys to scroll, Tab to navigate buttons`n" .
           "• In text dialogs: Use Page Up/Page Down for faster scrolling`n" .
           "• In note editor: Ctrl+Z for undo, standard text editing shortcuts`n`n" .
           
           "DATA PERSISTENCE:`n" .
           "• menu_items.txt: Stores all your menu items including notes, keystrokes, and separators`n" .
           "• categories.txt: Stores category definitions including auto-detected ones`n" .
           "• hotkeys.txt: Stores hotkey assignments`n" .
           "• autostrings.txt: Stores text replacement shortcuts`n" .
           "• settings.txt: Stores application settings (launch hotkey, interface options)`n" .
           "• All files are human-readable. The previous copy of each file is kept beside it as a .bak file`n`n" .
           
           "UPDATES:`n" .
           "• Wayfinder Menu checks for a new version shortly after it starts`n" .
           "• The update window lists what changed and offers Update Now, Remind Me Later or Skip This Version`n" .
           "• To check yourself: Edit Menu > Check for Updates, or the same item on the tray icon menu`n" .
           "• Updates are code-signed by EyeTech Analytics LLC and never change your menu items or settings`n`n" .
           
           "TROUBLESHOOTING:`n" .
           "• If menu items don't appear: Check if files exist and aren't corrupted`n" .
           "• Use 'Show Status' for system information and file verification`n" .
           "• Use 'Reload All Data' to refresh from files without restarting`n" .
           "• Debug options are under Troubleshooting in the tray icon menu`n`n" .
           
           "TIPS & BEST PRACTICES:`n" .
           "• Use descriptive names for menu items and notes`n" .
           "• Take advantage of context categories for app-specific tools`n" .
           "• Create domain categories for frequently visited websites`n" .
           "• Use keystroke sequences for common shortcuts and automation`n" .
           "• Organize similar items into categories`n" .
           "• Use separators to group related items visually`n" .
           "• Regular backup of .txt files recommended`n" .
           "• Test hotkeys don't conflict with existing shortcuts`n" .
           "• Use auto strings for frequently typed text`n" .
           "• Take advantage of the enhanced note editor for detailed content`n" .
           "• Use script file support for automation and custom tools`n" .
           "• Leverage context awareness to reduce menu clutter`n" .
           "• Add separators before and after important groups of items`n" .
           "• Use Ctrl+Alt+R to quickly reference all your configured shortcuts`n`n" .
           
           "╚═══════════════════════════════════════════════════════════════════════════════════════╝`n" .
           "For additional help, use the Troubleshooting options in the tray icon menu.`n`n" .
"CONTACT & SUPPORT:`n" .
"• Website: https://eyetechanalytics.com`n" .
"• Email: wayfinder@eyetechanalytics.com`n" .
"• Phone: (859) 357-2940`n"
}

; Generic Text Dialog Function
;------------------------------------------------------------------------------
; Function: ShowTextDialog
; Params: title, text
; Returns: (see body) — behavior unchanged.
; Description: Create the GUI
; Notes: Documentation added 2025-09-13. No code changes.
;------------------------------------------------------------------------------
ShowTextDialog(title, text) {
    ; Create the GUI
    textGui := Gui("+Resize -MaximizeBox", title)
    
    WFX_AppIconApply(textGui)
    
    ; Add the text control (read-only, multi-line with scroll)
    textControl := textGui.Add("Edit", "x10 y10 w600 h400 ReadOnly VScroll Multi")
    ; FIX: The Edit control on Windows needs `r`n (CRLF) for newlines, not just `n (LF).
    textControl.Text := StrReplace(text, "`n", "`r`n")
    
    ; Add OK button
    okButton := textGui.Add("Button", "x260 y420 w80 h30 Default", "&OK")
    okButton.Focus()
    
    ; Event handlers
    okButton.OnEvent("Click", (*) => textGui.Destroy())
    textGui.OnEvent("Close", (*) => textGui.Destroy())
    textGui.OnEvent("Escape", (*) => textGui.Destroy())
    
    ; Set minimum size and show
    textGui.Show("w620 h470")
    
    ; Wait for the dialog to close
    WinWaitClose(textGui.Hwnd)
}

; Enhanced Note Creation Dialog
;------------------------------------------------------------------------------
; Function: AddNoteMenuItem
; Params: *
; Returns: (see body) — behavior unchanged.
; Description: performs its core task the menu – shows message boxes; does string/regex processing
; Notes: Documentation added 2025-09-13. No code changes.
;------------------------------------------------------------------------------
AddNoteMenuItem(*) {
    global menuItems
    
    customName := InputBox("Enter a name for this note:", "Note Name")
    if (customName.Result != "OK" || customName.Value = "")
        return
        
    ; Use the new multi-line note editor instead of InputBox
    noteContent := ShowNoteEditor("Create New Note", "")
    if (noteContent = "")
        return
        
    category := GetCategorySelection()
    if (category = "")
        return

    newItem := {
        type: "note", 
        name: "Note: " . Trim(customName.Value),
        displayName: Trim(customName.Value),
        path: noteContent, 
        id: GetNextId(),
        category: category
    }
    
    menuItems.Push(newItem)
    
    if (SaveData()) {
        BuildMenu()
        UpdateTrayTooltip()
        MsgBox("✅ Note '" . newItem.displayName . "' added to '" . category . "' and SAVED successfully!", "Success")
    } else {
        menuItems.Pop()
        MsgBox("❌ FAILED to save note! Note was not added.", "Save Failed", "OK Iconx")
    }
}

; Enhanced Multi-line Note Editor Dialog
;------------------------------------------------------------------------------
; Function: ShowNoteEditor
; Params: title, initialContent := ""
; Returns: (see body) — behavior unchanged.
; Description: Create the GUI with resize capability
; Notes: Documentation added 2025-09-13. No code changes.
;------------------------------------------------------------------------------
ShowNoteEditor(title, initialContent := "") {
    ; Create the GUI with resize capability
    noteGui := Gui("+Resize -MaximizeBox", title)
    
    WFX_AppIconApply(noteGui)
    
    ; Add instruction label
    instructionLabel := noteGui.Add("Text", "x10 y10 w580", "Enter your note content below. Supports multiple lines and preserves formatting:")
    
    ; Add the main text editor (multi-line, with scroll, NOT read-only)
    textEditor := noteGui.Add("Edit", "x10 y35 w580 h350 VScroll Multi WantReturn")
    
    ; Set initial content if provided
    if (initialContent != "") {
        textEditor.Text := StrReplace(initialContent, "`n", "`r`n")
    }
    
    ; Focus the text editor
    textEditor.Focus()
    
    ; Add formatting options panel
    formatPanel := noteGui.Add("GroupBox", "x10 y395 w580 h45", "Quick Actions")
    
    ; Add formatting buttons
    clearBtn := noteGui.Add("Button", "x20 y410 w80 h25", "Clear All")
    pasteBtn := noteGui.Add("Button", "x110 y410 w80 h25", "Paste")
    undoBtn := noteGui.Add("Button", "x200 y410 w80 h25", "Undo")
    
    ; Add character/line counter
    counterLabel := noteGui.Add("Text", "x400 y415 w180", "Characters: 0 | Lines: 1")
    
    ; Add action buttons
    okButton := noteGui.Add("Button", "x450 y450 w80 h30 Default", "&OK")
    cancelButton := noteGui.Add("Button", "x540 y450 w80 h30", "&Cancel")
    
    ; Variables to track dialog result
    dialogResult := ""
    
    ; Function to update character and line counter
    UpdateCounter() {
        content := textEditor.Text
        charCount := StrLen(content)
        lineCount := StrSplit(content, "`n").Length
        counterLabel.Text := "Characters: " . charCount . " | Lines: " . lineCount
    }
    
    ; Event handlers for formatting buttons
    clearBtn.OnEvent("Click", ClearButtonHandler)
    pasteBtn.OnEvent("Click", PasteButtonHandler)
    undoBtn.OnEvent("Click", UndoButtonHandler)
    
    ; Define button handler functions
    ClearButtonHandler(*) {
        textEditor.Text := ""
        textEditor.Focus()
        UpdateCounter()
    }
    
    PasteButtonHandler(*) {
        ; Get clipboard content and paste it
        clipContent := A_Clipboard
        if (clipContent != "") {
            ; Get current cursor position
            currentPos := textEditor.CaretPos
            currentText := textEditor.Text
            
            ; Insert clipboard content at cursor position
            newText := SubStr(currentText, 1, currentPos) . clipContent . SubStr(currentText, currentPos + 1)
            textEditor.Text := newText
            
            ; Move cursor to end of pasted content
            textEditor.CaretPos := currentPos + StrLen(clipContent)
        }
        textEditor.Focus()
        UpdateCounter()
    }
    
    UndoButtonHandler(*) {
        ; Simple undo by sending Ctrl+Z
        textEditor.Focus()
        Send("^z")
        UpdateCounter()
    }
    
    ; Update counter when text changes
    textEditor.OnEvent("Change", UpdateCounterHandler)
    
    ; Define event handler functions
    UpdateCounterHandler(*) {
        UpdateCounter()
    }
    
    OKButtonHandler(*) {
        content := textEditor.Text
        if (Trim(content) = "") {
            MsgBox("Please enter some content for the note.", "Empty Note", "OK Icon!")
            textEditor.Focus()
            return
        }
        dialogResult := content
        noteGui.Destroy()
    }
    
    CancelButtonHandler(*) {
        dialogResult := ""
        noteGui.Destroy()
    }
    
    CloseHandler(*) {
        dialogResult := ""
        noteGui.Destroy()
    }
    
    ; OK button handler
    okButton.OnEvent("Click", OKButtonHandler)
    
    ; Cancel button handler
    cancelButton.OnEvent("Click", CancelButtonHandler)
    
    ; Window close handlers
    noteGui.OnEvent("Close", CloseHandler)
    noteGui.OnEvent("Escape", CloseHandler)
    
    ; Handle window resize
    noteGui.OnEvent("Size", ResizeNoteEditor)
    
    ; Define resize handler function
    ResizeNoteEditor(guiObj, MinMax, Width, Height) {
        if (MinMax = -1)  ; Minimized
            return
            
        ; Resize text editor
        textEditor.Move(, , Width - 30, Height - 140)
        
        ; Move format panel
        formatPanel.Move(, Height - 95, Width - 30)
        
        ; Move buttons within format panel
        clearBtn.Move(, Height - 80)
        pasteBtn.Move(, Height - 80)
        undoBtn.Move(, Height - 80)
        
        ; Move counter
        counterLabel.Move(Width - 220, Height - 75)
        
        ; Move action buttons
        okButton.Move(Width - 180, Height - 40)
        cancelButton.Move(Width - 90, Height - 40)
    }
    
    ; Set minimum window size
    noteGui.Show("w630 h500")
    
    ; Initial counter update
    UpdateCounter()
    
    ; Wait for the dialog to close
    WinWaitClose(noteGui.Hwnd)
    
    ; Return the content (empty string if cancelled)
    return dialogResult
}

; Function to edit existing note content
;------------------------------------------------------------------------------
; Function: EditExistingNote
; Params: *
; Returns: (see body) — behavior unchanged.
; Description: performs its core task – shows message boxes
; Notes: Documentation added 2025-09-13. No code changes.
;------------------------------------------------------------------------------
EditExistingNote(*) {
    global menuItems
    
    ; Find all note items
    noteItems := []
    for item in menuItems {
        if (item.HasOwnProp("type") && item.type = "note") {
            noteItems.Push(item)
        }
    }
    
    if (noteItems.Length = 0) {
        MsgBox("No notes found to edit.", "No Notes", "OK Iconi")
        return
    }
    
    ; Create list of notes to choose from
    noteList := "Select a note to edit:`n`n"
    for i, item in noteItems {
        noteList .= i . ": " . item.displayName . " [" . item.category . "]`n"
    }
    
    noteChoice := InputBox(noteList, "Edit Note - Select Note")
    if (noteChoice.Result != "OK" || noteChoice.Value = "")
        return
        
    try {
        noteIndex := Integer(noteChoice.Value)
        if (noteIndex <= 0 || noteIndex > noteItems.Length) {
            MsgBox("Invalid note selection.", "Error")
            return
        }
        
        selectedNote := noteItems[noteIndex]
        
        ; Open the note editor with current content
        newContent := ShowNoteEditor("Edit Note: " . selectedNote.displayName, selectedNote.path)
        
        ; Fix 2: Previously the guard was (newContent != selectedNote.path), which
        ; silently discarded a save if the user edited a note back to its original
        ; text. Now we only bail out if the editor was cancelled (empty return),
        ; and we always show feedback — including a "no changes" notice.
        if (newContent = "") {
            ; Editor was cancelled — nothing to do
        } else if (newContent = selectedNote.path) {
            MsgBox("ℹ️ No changes were made to '" . selectedNote.displayName . "'.", "No Changes")
        } else {
            ; Update the note content
            selectedNote.path := newContent
            if (SaveData()) {
                MsgBox("✅ Note '" . selectedNote.displayName . "' updated successfully!", "Note Updated")
            } else {
                MsgBox("❌ FAILED to save note changes!", "Save Failed", "OK Iconx")
            }
        }
        
    } catch {
        MsgBox("Invalid input. Please enter a number.", "Error")
    }
}

;------------------------------------------------------------------------------
; Function: ChooseSeparatorInsertPosition
; Params: category  — the category name to insert into
; Returns: The 1-based index in the global menuItems array where the new
;   separator should be inserted, or -1 if the user cancelled.
; Description: Fix B helper. Collects existing items for the given category,
;   shows a numbered list, asks the user where they want the separator, then
;   maps the chosen within-category position back to a global array index.
;   If the category has no items yet, the separator goes straight to the end
;   (menuItems.Length + 1) without prompting.
; Notes: Added 2025 as part of Fix B.
;------------------------------------------------------------------------------
ChooseSeparatorInsertPosition(category) {
    global menuItems

    ; Collect items that belong to this category, preserving their global index.
    catIndices := []   ; global array indices of items in this category
    catLabels  := []   ; display labels matching those indices
    for globalIdx, item in menuItems {
        if (item.HasOwnProp("category") && item.category = category) {
            label := (item.HasOwnProp("type") && item.type = "separator")
                ? "--- Separator ---"
                : (item.HasOwnProp("displayName") ? item.displayName : "(unknown)")
            catIndices.Push(globalIdx)
            catLabels.Push(label)
        }
    }

    ; If the category is empty, just append to the end of the global array.
    if (catIndices.Length = 0)
        return menuItems.Length + 1

    ; Build the prompt list (1-based within-category positions).
    prompt := "Where should the separator be inserted in '" . category . "'?`n`n"
    prompt .= "Position 1 = before the first item.`n"
    prompt .= "Position " . (catIndices.Length + 1) . " = after the last item.`n`n"
    prompt .= "Current items:`n"
    for i, label in catLabels {
        prompt .= "  " . i . ": " . label . "`n"
    }
    prompt .= "`nEnter a position number (1 – " . (catIndices.Length + 1) . "):"

    result := InputBox(prompt, "Insert Separator — Choose Position")
    if (result.Result != "OK" || Trim(result.Value) = "")
        return -1

    try {
        pos := Integer(Trim(result.Value))
    } catch {
        MsgBox("Invalid position — please enter a number.", "Error")
        return -1
    }

    if (pos < 1 || pos > catIndices.Length + 1) {
        MsgBox("Position must be between 1 and " . (catIndices.Length + 1) . ".", "Error")
        return -1
    }

    ; Map within-category position back to a global array index.
    ; pos = 1  → insert before catIndices[1]  (i.e. at that global index)
    ; pos = N  → insert before catIndices[N]
    ; pos = catIndices.Length + 1 → insert after the last category item
    if (pos <= catIndices.Length)
        return catIndices[pos]          ; InsertAt shifts existing item right
    else
        return catIndices[catIndices.Length] + 1   ; one past the last category item
}

; Add separator menu item (Fix B: position-aware insertion)
;------------------------------------------------------------------------------
; Function: AddSeparatorMenuItem
; Params: *
; Returns: (none)
; Description: Inserts a separator at a user-chosen position within the
;   selected category rather than always appending to the global array end.
; Notes: Fix B applied 2025 — replaced Push() with InsertSeparatorAtPosition().
;------------------------------------------------------------------------------
AddSeparatorMenuItem(*) {
    global menuItems

    category := GetCategorySelection()
    if (category = "")
        return

    insertIndex := ChooseSeparatorInsertPosition(category)
    if (insertIndex = -1)
        return   ; User cancelled

    newItem := {
        type: "separator",
        name: "Separator",
        displayName: "--- Separator ---",
        path: "",
        id: GetNextId(),
        category: category
    }

    menuItems.InsertAt(insertIndex, newItem)

    if (SaveData()) {
        BuildMenu()
        UpdateTrayTooltip()
        MsgBox("✅ Separator added to '" . category . "' and SAVED successfully!", "Success")
    } else {
        menuItems.RemoveAt(insertIndex)
        MsgBox("❌ FAILED to save separator! Separator was not added.", "Save Failed", "OK Iconx")
    }
}

;------------------------------------------------------------------------------
; Function: AddNewCategory
; Params: *
; Returns: (see body) — behavior unchanged.
; Description: performs its core task the categories – shows message boxes; does string/regex processing
; Notes: Documentation added 2025-09-13. No code changes.
;------------------------------------------------------------------------------
AddNewCategory(*) {
    global categories
    
    newCategory := InputBox("Enter the name for the new category/folder:", "Add New Category")
    if (newCategory.Result != "OK" || newCategory.Value = "")
        return
        
    categoryName := Trim(newCategory.Value)
    if (categoryName = "") {
        MsgBox("Category name cannot be empty.", "Error")
        return
    }
    
    if (HasValue(categories, categoryName)) {
        MsgBox("Category '" . categoryName . "' already exists.", "Error")
        return
    }
    
    categories.Push(categoryName)
    
    debugMsg := "Adding category: " . categoryName . "`nTotal categories now: " . categories.Length . "`n"
    for i, cat in categories {
        debugMsg .= i . ": " . cat . "`n"
    }
    
    if (SaveCategories()) {
        MsgBox("✅ CATEGORY ADDED AND SAVED!`n`n" . 
               "New category: " . categoryName . "`n" . 
               "Total categories: " . categories.Length . "`n`n" . 
               "All categories:`n" . GetCategoryListString(), "Success")
    } else {
        categories.Pop()
        MsgBox("❌ FAILED to save new category! Category was not added.", "Save Failed", "OK Iconx")
    }
}

;------------------------------------------------------------------------------
; Function: GetCategoryListString
; Params: (none)
; Returns: (see body) — behavior unchanged.
; Description: retrieves the categories
; Notes: Documentation added 2025-09-13. No code changes.
;------------------------------------------------------------------------------
GetCategoryListString() {
    global categories
    result := ""
    for i, category in categories {
        result .= "• " . category . "`n"
    }
    return result
}

;------------------------------------------------------------------------------
; Function: RenameCategory
; Params: *
; Returns: (see body) — behavior unchanged.
; Description: performs its core task the categories – shows message boxes; does string/regex processing
; Notes: Documentation added 2025-09-13. No code changes.
;------------------------------------------------------------------------------
RenameCategory(*) {
    global categories, menuItems
    
    if (categories.Length <= 1) {
        MsgBox("No categories to rename.", "Error")
        return
    }
    
    categoryList := ""
    for i, category in categories {
        if (category != "Main") {
            categoryList .= i . ": " . category . "`n"
        }
    }
    
    if (categoryList = "") {
        MsgBox("No renameable categories found.", "Error")
        return
    }
    
    categoryIndex := InputBox("Select category to rename:`n`n" . categoryList, "Rename Category")
    if (categoryIndex.Result != "OK" || categoryIndex.Value = "")
        return
        
    try {
        idx := Integer(categoryIndex.Value)
        if (idx <= 0 || idx > categories.Length || categories[idx] = "Main") {
            MsgBox("Invalid selection or cannot rename Main category.", "Error")
            return
        }
        
        oldName := categories[idx]
        newName := InputBox("Enter new name for category '" . oldName . "':", "Rename Category")
        if (newName.Result != "OK" || newName.Value = "")
            return
            
        newNameTrimmed := Trim(newName.Value)
        if (newNameTrimmed = "") {
            MsgBox("Category name cannot be empty.", "Error")
            return
        }
        
        if (HasValue(categories, newNameTrimmed)) {
            MsgBox("Category '" . newNameTrimmed . "' already exists.", "Error")
            return
        }
        
        categories[idx] := newNameTrimmed
        
        for item in menuItems {
            if (item.category = oldName) {
                item.category := newNameTrimmed
            }
        }
        
        SaveCategories()
        SaveData()
        BuildMenu()
        UpdateTrayTooltip()
        MsgBox("Category renamed from '" . oldName . "' to '" . newNameTrimmed . "'!", "Success")
        
    } catch {
        MsgBox("Invalid input. Please enter a number.", "Error")
    }
}

;------------------------------------------------------------------------------
; Function: DeleteCategory
; Params: *
; Returns: (see body) — behavior unchanged.
; Description: removes the categories – shows message boxes
; Notes: Documentation added 2025-09-13. No code changes.
;------------------------------------------------------------------------------
DeleteCategory(*) {
    global categories, menuItems
    
    if (categories.Length <= 1) {
        MsgBox("No categories to delete.", "Error")
        return
    }
    
    categoryList := ""
    for i, category in categories {
        if (category != "Main") {
            categoryList .= i . ": " . category . "`n"
        }
    }
    
    if (categoryList = "") {
        MsgBox("No deleteable categories found.", "Error")
        return
    }
    
    categoryIndex := InputBox("Select category to delete:`n`n" . categoryList, "Delete Category")
    if (categoryIndex.Result != "OK" || categoryIndex.Value = "")
        return
        
    try {
        idx := Integer(categoryIndex.Value)
        if (idx <= 0 || idx > categories.Length || categories[idx] = "Main") {
            MsgBox("Invalid selection or cannot delete Main category.", "Error")
            return
        }
        
        categoryToDelete := categories[idx]
        
        itemsInCategory := 0
        for item in menuItems {
            if (item.category = categoryToDelete) {
                itemsInCategory++
            }
        }
        
        if (itemsInCategory > 0) {
            result := MsgBox("Category '" . categoryToDelete . "' contains " . itemsInCategory . " item(s). Move them to 'Main' category?", "Category Not Empty", 4)
            if (result = "Yes") {
                for item in menuItems {
                    if (item.category = categoryToDelete) {
                        item.category := "Main"
                    }
                }
            } else {
                return
            }
        }
        
        categories.RemoveAt(idx)
        SaveCategories()
        SaveData()
        BuildMenu()
        UpdateTrayTooltip()
        MsgBox("Category '" . categoryToDelete . "' deleted!", "Success")
        
    } catch {
        MsgBox("Invalid input. Please enter a number.", "Error")
    }
}

;------------------------------------------------------------------------------
; Function: ListCategories
; Params: *
; Returns: (see body) — behavior unchanged.
; Description: performs its core task – shows message boxes
; Notes: Documentation added 2025-09-13. No code changes.
;------------------------------------------------------------------------------
ListCategories(*) {
    global categories, menuItems
    
    categoryList := "Available Categories:`n`n"
    for i, category in categories {
        itemCount := 0
        separatorCount := 0
        for item in menuItems {
            if (item.category = category) {
                if (item.type = "separator") {
                    separatorCount++
                } else {
                    itemCount++
                }
            }
        }
        totalCount := itemCount + separatorCount
        categoryText := i . ": " . category . " (" . totalCount . " items"
        if (separatorCount > 0) {
            categoryText .= ", " . separatorCount . " separators"
        }
        categoryText .= ")`n"
        categoryList .= categoryText
    }
    
    MsgBox(categoryList, "Category List")
}

;------------------------------------------------------------------------------
; Function: ApplyStoredHotkeys
; Params: (none)
; Returns: (see body) — behavior unchanged.
; Description: applies – registers or alters hotkeys; shows message boxes
; Notes: Documentation added 2025-09-13. No code changes.
;------------------------------------------------------------------------------
ApplyStoredHotkeys() {
    global activeHotkeys, hotkeys
    CleanupHotkeys()
    
    for hotkeyStr, appPath in hotkeys {
        try {
            ; Use a bound function to properly capture the appPath
            hotkeyFunc := LaunchApp.Bind(appPath)
            Hotkey(hotkeyStr, hotkeyFunc, "On")
            activeHotkeys.Push(hotkeyStr)
        } catch Error as e {
            MsgBox("Error setting hotkey " . hotkeyStr . ": " . e.Message, "Hotkey Error", "OK Iconx")
        }
    }
}

; Helper function to launch applications
;------------------------------------------------------------------------------
; Function: LaunchApp
; Params: appPath, *
; Returns: (see body) — behavior unchanged.
; Description: performs its core task – shows message boxes; launches external programs/files; does string/regex processing
; Notes: Documentation added 2025-09-13. No code changes.
;------------------------------------------------------------------------------
LaunchApp(appPath, *) {
    try {
        ; Fix 11: Escape any embedded double-quotes in the path before building
        ; the Run() command string, so paths that contain " characters don't
        ; produce malformed shell commands.
        safePath := StrReplace(appPath, '"', '""')

        ; Get file extension to determine how to launch
        SplitPath(appPath, , , &fileExt)
        fileExt := StrLower(fileExt)

        ; Handle different file types appropriately
        switch fileExt {
            case "exe", "lnk":
                ; Standard executables and shortcuts - launch directly
                Run('"' . safePath . '"')

            case "ahk":
                ; AutoHotkey scripts - run with AutoHotkey
                Run('"' . safePath . '"')

            case "bat", "cmd":
                ; Batch files - can run directly
                Run('"' . safePath . '"')

            case "ps1":
                ; PowerShell scripts - run with PowerShell
                Run('powershell.exe -ExecutionPolicy Bypass -File "' . safePath . '"')

            case "vbs":
                ; VBScript files - run with Windows Script Host
                Run('wscript.exe "' . safePath . '"')

            case "js":
                ; JavaScript files - run with Windows Script Host
                Run('wscript.exe "' . safePath . '"')

            case "py":
                ; Python scripts - run with Python (if installed)
                Run('python.exe "' . safePath . '"')

            default:
                ; For any other file type, try to run it directly and let Windows handle it
                Run('"' . safePath . '"')
        }
    } catch Error as e {
        ; Enhanced error message that shows the file type
        SplitPath(appPath, , , &fileExt)
        errorMsg := "Error launching " . (fileExt ? StrUpper(fileExt) . " file" : "file") . ": " . appPath . "`n`nError: " . e.Message
        
        ; Provide helpful suggestions based on file type
        switch StrLower(fileExt) {
            case "ps1":
                errorMsg .= "`n`nNote: PowerShell scripts may require execution policy changes."
            case "py":
                errorMsg .= "`n`nNote: Python scripts require Python to be installed and in PATH."
            case "js":
                errorMsg .= "`n`nNote: JavaScript files require Windows Script Host."
            case "ahk":
                errorMsg .= "`n`nNote: AutoHotkey scripts require AutoHotkey to be installed."
        }
        
        MsgBox(errorMsg, "Launch Error", "OK Iconx")
    }
}

;------------------------------------------------------------------------------
; Function: ApplyStoredAutostrings
; Params: (none)
; Returns: (see body) — behavior unchanged.
; Description: applies – shows message boxes
; Notes: Documentation added 2025-09-13. No code changes.
;------------------------------------------------------------------------------
ApplyStoredAutostrings() {
    global autostrings, activeAutostrings
    
    ; First, disable all existing hotstrings if they exist
    if (IsSet(activeAutostrings)) {
        for trigger in activeAutostrings {
            try {
                Hotstring(trigger, , "Off")
            } catch {
                ; Ignore errors for hotstrings that couldn't be disabled
            }
        }
    }
    
    ; Initialize or clear the tracking array
    activeAutostrings := []
    
    ; Apply all current autostrings
    for trigger, replacement in autostrings {
        try {
            Hotstring(trigger, replacement, "On")
            activeAutostrings.Push(trigger)
        } catch Error as e {
            MsgBox("Error setting autostring " . trigger . ": " . e.Message, "Autostring Error", "OK Iconx")
        }
    }
}

;------------------------------------------------------------------------------
; Function: CleanupHotkeys
; Params: (none)
; Returns: (see body) — behavior unchanged.
; Description: performs its core task – registers or alters hotkeys
; Notes: Documentation added 2025-09-13. No code changes.
;------------------------------------------------------------------------------
CleanupHotkeys() {
    global activeHotkeys
    for hotkeyStr in activeHotkeys {
        try {
            Hotkey(hotkeyStr, "Off")
        } catch {
        }
    }
    activeHotkeys := []
}

;------------------------------------------------------------------------------
; Function: GetCategorySelection
; Params: (none)
; Returns: (see body) — behavior unchanged.
; Description: retrieves the categories – shows message boxes
; Notes: Documentation added 2025-09-13. No code changes.
;------------------------------------------------------------------------------
GetCategorySelection() {
    global categories
    
    if (categories.Length = 1) {
        return "Main"
    }
    
    categoryList := ""
    for i, category in categories {
        categoryList .= i . ": " . category . "`n"
    }
    
    categoryChoice := InputBox("Select category for this item:`n`n" . categoryList . "`nEnter number:", "Select Category")
    if (categoryChoice.Result != "OK" || categoryChoice.Value = "")
        return ""
        
    try {
        idx := Integer(categoryChoice.Value)
        if (idx > 0 && idx <= categories.Length) {
            return categories[idx]
        }
    } catch {
    }
    
    MsgBox("Invalid category selection.", "Error")
    return ""
}

;------------------------------------------------------------------------------
; Function: AddOpenFolderMenuItem
; Params: *
; Returns: (see body) — behavior unchanged.
; Description: performs its core task the menu – shows message boxes; does string/regex processing
; Notes: Documentation added 2025-09-13. No code changes.
;------------------------------------------------------------------------------
AddOpenFolderMenuItem(*) {
    global menuItems
    
    customName := InputBox("Enter a custom name for this folder item:", "Custom Name")
    if (customName.Result != "OK" || customName.Value = "")
        return
        
    folderPath := DirSelect("*", 0, "Select a folder to add to the menu:")
    if (folderPath = "")
        return
        
    category := GetCategorySelection()
    if (category = "")
        return

    newItem := {
        type: "folder", 
        name: "Open: " . folderPath,
        displayName: Trim(customName.Value),
        path: folderPath, 
        id: GetNextId(),
        category: category
    }
    
    menuItems.Push(newItem)
    
    if (SaveData()) {
        BuildMenu()
        UpdateTrayTooltip()
        
        successMsg := "✅ FOLDER ITEM SAVED SUCCESSFULLY!`n`n"
        successMsg .= "Item Details:`n"
        successMsg .= "• Name: " . newItem.displayName . "`n"
        successMsg .= "• Category: " . newItem.category . "`n"
        successMsg .= "• Path: " . newItem.path . "`n"
        successMsg .= "• ID: " . newItem.id . "`n`n"
        successMsg .= "Total items now: " . menuItems.Length
        
        MsgBox(successMsg, "Save Success")
    } else {
        menuItems.Pop()
        MsgBox("❌ FAILED to save folder item! Item was not added.", "Save Failed", "OK Iconx")
    }
}

;------------------------------------------------------------------------------
; Function: AddLaunchEmailMenuItem
; Params: *
; Returns: (see body) — behavior unchanged.
; Description: performs its core task the menu – shows message boxes; does string/regex processing
; Notes: Documentation added 2025-09-13. No code changes.
;------------------------------------------------------------------------------
AddLaunchEmailMenuItem(*) {
    global menuItems
    
    customName := InputBox("Enter a custom name for this email item:", "Custom Name")
    if (customName.Result != "OK" || customName.Value = "")
        return
    
    recipient := InputBox("Please enter the email recipient:", "Email Recipient")
    if (recipient.Result != "OK" || recipient.Value = "")
        return
        
    subject := InputBox("Please enter the email subject (optional):", "Email Subject")
    subjectText := (subject.Result = "OK") ? subject.Value : ""
    
    body := InputBox("Please enter the email body (optional):", "Email Body")
    bodyText := (body.Result = "OK") ? body.Value : ""
    
    category := GetCategorySelection()
    if (category = "")
        return

    newItem := {
        type: "email", 
        name: "Email: " . recipient.Value,
        displayName: Trim(customName.Value),
        path: "mailto:" . recipient.Value . "?subject=" . UrlEncode(subjectText) . "&body=" . UrlEncode(bodyText),
        id: GetNextId(),
        category: category
    }
    
    menuItems.Push(newItem)
    
    if (SaveData()) {
        BuildMenu()
        UpdateTrayTooltip()
        MsgBox("✅ Email item '" . newItem.displayName . "' added to '" . category . "' and SAVED successfully!", "Success")
    } else {
        menuItems.Pop()
        MsgBox("❌ FAILED to save email item! Item was not added.", "Save Failed", "OK Iconx")
    }
}

;------------------------------------------------------------------------------
; Function: AddOpenFileMenuItem
; Params: *
; Returns: (see body) — behavior unchanged.
; Description: performs its core task the menu – shows message boxes; does string/regex processing
; Notes: Documentation added 2025-09-13. No code changes.
;------------------------------------------------------------------------------
AddOpenFileMenuItem(*) {
    global menuItems
    
    customName := InputBox("Enter a custom name for this file item:", "Custom Name")
    if (customName.Result != "OK" || customName.Value = "")
        return
    
    filePath := FileSelect(1, "", "Select a file to add to the menu:", "All Files (*.*)")
    if (filePath = "")
        return
        
    category := GetCategorySelection()
    if (category = "")
        return

    newItem := {
        type: "file", 
        name: "File: " . filePath,
        displayName: Trim(customName.Value),
        path: filePath, 
        id: GetNextId(),
        category: category
    }
    
    menuItems.Push(newItem)
    
    if (SaveData()) {
        BuildMenu()
        UpdateTrayTooltip()
        MsgBox("✅ File item '" . newItem.displayName . "' added to '" . category . "' and SAVED successfully!", "Success")
    } else {
        menuItems.Pop()
        MsgBox("❌ FAILED to save file item! Item was not added.", "Save Failed", "OK Iconx")
    }
}

;------------------------------------------------------------------------------
; Function: AddWebsiteMenuItem
; Params: *
; Returns: (see body) — behavior unchanged.
; Description: performs its core task the menu – shows message boxes; does string/regex processing
; Notes: Documentation added 2025-09-13. No code changes.
;------------------------------------------------------------------------------
AddWebsiteMenuItem(*) {
    global menuItems
    
    customName := InputBox("Enter a custom name for this website item:", "Custom Name")
    if (customName.Result != "OK" || customName.Value = "")
        return
    
    websiteUrl := InputBox("Please enter the URL of the website:", "Add Website")
    if (websiteUrl.Result != "OK" || websiteUrl.Value = "")
        return

    url := websiteUrl.Value
    if (!RegExMatch(url, "^https?://"))
        url := "http://" . url
        
    category := GetCategorySelection()
    if (category = "")
        return

    newItem := {
        type: "website", 
        name: "Web: " . websiteUrl.Value,
        displayName: Trim(customName.Value),
        path: url, 
        id: GetNextId(),
        category: category
    }
    
    menuItems.Push(newItem)
    
    if (SaveData()) {
        BuildMenu()
        UpdateTrayTooltip()
        MsgBox("✅ Website item '" . newItem.displayName . "' added to '" . category . "' and SAVED successfully!", "Success")
    } else {
        menuItems.Pop()
        MsgBox("❌ FAILED to save website item! Item was not added.", "Save Failed", "OK Iconx")
    }
}

;------------------------------------------------------------------------------
; Function: AddAssignHotkeyMenuItem
; Params: *
; Returns: (see body) — behavior unchanged.
; Description: performs its core task the menu – shows message boxes
; Notes: Documentation added 2025-09-13. No code changes.
;------------------------------------------------------------------------------
AddAssignHotkeyMenuItem(*) {
    global hotkeys
    
    ; Use the new hotkey builder dialog
    hotkeyStr := ShowHotkeyBuilder("Create New Hotkey", "")
    if (hotkeyStr = "")
        return
        
    if (hotkeys.Has(hotkeyStr)) {
        result := MsgBox("Hotkey '" . hotkeyStr . "' already exists. Replace it?", "Hotkey Exists", "YesNo")
        if (result = "No")
            return
    }
    
    ; Use the new application selector
    appPath := ShowApplicationSelector("Select Application for Hotkey: " . hotkeyStr)
    if (appPath = "")
        return

    hotkeys[hotkeyStr] := appPath
    
    if (SaveData()) {
        ApplyStoredHotkeys()
        UpdateTrayTooltip()
        MsgBox("✅ Hotkey " . hotkeyStr . " assigned to " . appPath . " and SAVED successfully!", "Success")
    } else {
        hotkeys.Delete(hotkeyStr)
        MsgBox("❌ FAILED to save hotkey! Hotkey was not assigned.", "Save Failed", "OK Iconx")
    }
}

;------------------------------------------------------------------------------
; Function: AddKeystrokeMenuItem
; Params: *
; Returns: (see body) — behavior unchanged.
; Description: performs its core task the menu – shows message boxes; does string/regex processing
; Notes: Documentation added 2025-09-13. No code changes.
;------------------------------------------------------------------------------
AddKeystrokeMenuItem(*) {
    global menuItems
    
    customName := InputBox("Enter a name for this keystroke sequence:", "Keystroke Name")
    if (customName.Result != "OK" || customName.Value = "")
        return
    
    ; Show keystroke builder dialog
    keystrokeSequence := ShowKeystrokeBuilder("Create Keystroke Sequence")
    if (keystrokeSequence = "")
        return
        
    category := GetCategorySelection()
    if (category = "")
        return

    newItem := {
        type: "keystroke", 
        name: "Keys: " . keystrokeSequence,
        displayName: Trim(customName.Value),
        path: keystrokeSequence, 
        id: GetNextId(),
        category: category
    }
    
    menuItems.Push(newItem)
    
    if (SaveData()) {
        BuildMenu()
        UpdateTrayTooltip()
        MsgBox("✅ Keystroke '" . newItem.displayName . "' added to '" . category . "' and SAVED successfully!", "Success")
    } else {
        menuItems.Pop()
        MsgBox("❌ FAILED to save keystroke item! Item was not added.", "Save Failed", "OK Iconx")
    }
}

;------------------------------------------------------------------------------
; Function: HotkeyManagement
; Params: *
; Returns: (see body) — behavior unchanged.
; Description: performs its core task – creates or updates a GUI dialog; shows message boxes
; Notes: Documentation added 2025-09-13. No code changes.
;------------------------------------------------------------------------------
HotkeyManagement(*) {
    global hotkeys
    
    ; Create the hotkey management GUI
    hotkeyGui := Gui("+Resize -MaximizeBox", "Hotkey Management")
    
    WFX_AppIconApply(hotkeyGui)
    
    ; Add instruction label
    instructionLabel := hotkeyGui.Add("Text", "x10 y10 w580", "Manage your keyboard shortcuts. Select a hotkey to modify or delete, or add a new one.")
    
    ; Add hotkey list (ListView control)
    hotkeyList := hotkeyGui.Add("ListView", "x10 y35 w580 h280 Grid Lines", ["Hotkey", "Application Path"])
    
    ; Add management buttons
    addBtn := hotkeyGui.Add("Button", "x10 y325 w100 h30", "&Add Hotkey")
    modifyBtn := hotkeyGui.Add("Button", "x120 y325 w100 h30", "&Modify Selected")
    deleteBtn := hotkeyGui.Add("Button", "x230 y325 w100 h30", "&Delete Selected")
    clearAllBtn := hotkeyGui.Add("Button", "x340 y325 w100 h30", "&Clear All")
    
    ; Add status label
    statusLabel := hotkeyGui.Add("Text", "x10 y365 w580", "Ready - " . hotkeys.Count . " hotkeys configured")
    
    ; Add action buttons
    refreshBtn := hotkeyGui.Add("Button", "x450 y365 w60 h25", "&Refresh")
    closeBtn := hotkeyGui.Add("Button", "x520 y365 w70 h25 Default", "&Close")
    
    ; Function to refresh the hotkey list (defined after controls are created)
    RefreshHotkeyList() {
        ; Check if GUI still exists
        try {
            hotkeyList.Delete()
            rowCount := 0
            for hotkeyStr, appPath in hotkeys {
                rowCount++
                hotkeyList.Add(, hotkeyStr, appPath)
            }
            statusLabel.Text := "Ready - " . hotkeys.Count . " hotkeys configured"
            
            ; Enable/disable buttons based on selection
            modifyBtn.Enabled := false
            deleteBtn.Enabled := false
        } catch {
            ; GUI was destroyed, ignore errors
            return
        }
    }
    
    ; Function to get selected hotkey
    GetSelectedHotkey() {
        selectedRow := hotkeyList.GetNext()
        if (selectedRow = 0) {
            return ""
        }
        return hotkeyList.GetText(selectedRow, 1)  ; Get hotkey from first column
    }
    
    ; Event handlers for buttons
    addBtn.OnEvent("Click", AddHotkeyHandler)
    modifyBtn.OnEvent("Click", ModifyHotkeyHandler)
    deleteBtn.OnEvent("Click", DeleteHotkeyHandler)
    clearAllBtn.OnEvent("Click", ClearAllHotkeysHandler)
    refreshBtn.OnEvent("Click", RefreshHandler)
    closeBtn.OnEvent("Click", CloseHandler)
    
    ; Event handler for list selection changes
    hotkeyList.OnEvent("ItemSelect", ListSelectionHandler)
    
    ; Define button handler functions
    AddHotkeyHandler(*) {
        ; Use the new hotkey builder dialog
        hotkeyStr := ShowHotkeyBuilder("Create New Hotkey", "")
        if (hotkeyStr = "")
            return
        
        if (hotkeys.Has(hotkeyStr)) {
            result := MsgBox("Hotkey '" . hotkeyStr . "' already exists. Replace it?", "Hotkey Exists", "YesNo")
            if (result = "No")
                return
        }
        
        ; Use the new application selector
        appPath := ShowApplicationSelector("Select Application for Hotkey: " . hotkeyStr)
        if (appPath = "")
            return

        hotkeys[hotkeyStr] := appPath
        
        if (SaveData()) {
            ApplyStoredHotkeys()
            try {
                RefreshHotkeyList()
                UpdateTrayTooltip()
                statusLabel.Text := "✅ Hotkey '" . hotkeyStr . "' added successfully!"
            } catch {
                ; GUI might be destroyed
            }
        } else {
            hotkeys.Delete(hotkeyStr)
            try {
                statusLabel.Text := "❌ Failed to save hotkey!"
            } catch {
                ; GUI might be destroyed
            }
        }
    }
    
    ModifyHotkeyHandler(*) {
        selectedHotkey := GetSelectedHotkey()
        if (selectedHotkey = "") {
            MsgBox("Please select a hotkey to modify.", "No Selection", "OK Icon!")
            return
        }
        
        if (!hotkeys.Has(selectedHotkey)) {
            MsgBox("Selected hotkey not found in configuration.", "Error", "OK Iconx")
            RefreshHotkeyList()
            return
        }
        
        currentPath := hotkeys[selectedHotkey]
        
        ; Show custom modify dialog instead of MsgBox
        choice := ShowModifyHotkeyDialog(selectedHotkey, currentPath)
        
        if (choice = "cancel") {
            return
        } else if (choice = "hotkey") {
            ; Modify the hotkey combination
            newHotkeyStr := ShowHotkeyBuilder("Modify Hotkey Combination", selectedHotkey)
            if (newHotkeyStr = "") {
                return
            }
            
            if (newHotkeyStr != selectedHotkey && hotkeys.Has(newHotkeyStr)) {
                MsgBox("Hotkey '" . newHotkeyStr . "' already exists!", "Duplicate Hotkey", "OK Icon!")
                return
            }
            
            ; Remove old hotkey and add new one
            hotkeys.Delete(selectedHotkey)
            hotkeys[newHotkeyStr] := currentPath
            
        } else if (choice = "application") {
            ; Modify the application path using the application selector
            newAppPath := ShowApplicationSelector("Select New Application for Hotkey: " . selectedHotkey)
            if (newAppPath = "")
                return
                
            hotkeys[selectedHotkey] := newAppPath
        }
        
        if (SaveData()) {
            ApplyStoredHotkeys()
            try {
                RefreshHotkeyList()
                UpdateTrayTooltip()
                statusLabel.Text := "✅ Hotkey modified successfully!"
            } catch {
                ; GUI might be destroyed
            }
        } else {
            try {
                statusLabel.Text := "❌ Failed to save hotkey changes!"
            } catch {
                ; GUI might be destroyed
            }
        }
    }
    
    DeleteHotkeyHandler(*) {
        selectedHotkey := GetSelectedHotkey()
        if (selectedHotkey = "") {
            MsgBox("Please select a hotkey to delete.", "No Selection", "OK Icon!")
            return
        }
        
        if (!hotkeys.Has(selectedHotkey)) {
            MsgBox("Selected hotkey not found in configuration.", "Error", "OK Iconx")
            RefreshHotkeyList()
            return
        }
        
        appPath := hotkeys[selectedHotkey]
        result := MsgBox("Delete hotkey: " . selectedHotkey . "`nApplication: " . appPath . "`n`nAre you sure?", "Confirm Delete", "YesNo")
        
        if (result = "Yes") {
            hotkeys.Delete(selectedHotkey)
            
            if (SaveData()) {
                ApplyStoredHotkeys()
                try {
                    RefreshHotkeyList()
                    UpdateTrayTooltip()
                    statusLabel.Text := "✅ Hotkey '" . selectedHotkey . "' deleted successfully!"
                } catch {
                    ; GUI might be destroyed
                }
            } else {
                try {
                    statusLabel.Text := "❌ Failed to save after deleting hotkey!"
                } catch {
                    ; GUI might be destroyed
                }
            }
        }
    }
    
    ClearAllHotkeysHandler(*) {
        if (hotkeys.Count = 0) {
            MsgBox("No hotkeys to clear.", "No Hotkeys", "OK Iconi")
            return
        }
        
        result := MsgBox("This will delete ALL " . hotkeys.Count . " configured hotkeys.`n`nAre you sure you want to continue?", "Clear All Hotkeys", "YesNo")
        
        if (result = "Yes") {
            hotkeys.Clear()
            
            if (SaveData()) {
                ApplyStoredHotkeys()
                try {
                    RefreshHotkeyList()
                    UpdateTrayTooltip()
                    statusLabel.Text := "✅ All hotkeys cleared successfully!"
                } catch {
                    ; GUI might be destroyed
                }
            } else {
                try {
                    statusLabel.Text := "❌ Failed to save after clearing hotkeys!"
                } catch {
                    ; GUI might be destroyed
                }
            }
        }
    }
    
    RefreshHandler(*) {
        try {
            RefreshHotkeyList()
            statusLabel.Text := "✅ Hotkey list refreshed"
        } catch {
            ; GUI might be destroyed
        }
    }
    
    CloseHandler(*) {
        hotkeyGui.Destroy()
    }
    
    ListSelectionHandler(ctrl, item, selected) {
        ; Enable/disable buttons based on selection
        hasSelection := (hotkeyList.GetNext() > 0)
        modifyBtn.Enabled := hasSelection
        deleteBtn.Enabled := hasSelection
        
        if (selected && item > 0) {
            selectedHotkey := hotkeyList.GetText(item, 1)
            selectedApp := hotkeyList.GetText(item, 2)
            statusLabel.Text := "Selected: " . selectedHotkey . " → " . selectedApp
        }
    }
    
    ; Handle window close
    hotkeyGui.OnEvent("Close", CloseHandler)
    hotkeyGui.OnEvent("Escape", CloseHandler)
    
    ; Handle window resize
    hotkeyGui.OnEvent("Size", ResizeHotkeyGui)
    
    ResizeHotkeyGui(guiObj, MinMax, Width, Height) {
        if (MinMax = -1)  ; Minimized
            return
            
        ; Resize hotkey list
        hotkeyList.Move(, , Width - 30, Height - 120)
        
        ; Move management buttons
        addBtn.Move(, Height - 85)
        modifyBtn.Move(, Height - 85)
        deleteBtn.Move(, Height - 85)
        clearAllBtn.Move(, Height - 85)
        
        ; Move status and action controls
        statusLabel.Move(, Height - 45, Width - 150)
        refreshBtn.Move(Width - 140, Height - 45)
        closeBtn.Move(Width - 70, Height - 45)
    }
    
    ; Show the dialog
    hotkeyGui.Show("w620 h410")
    
    ; Initial list population
    RefreshHotkeyList()
    
    ; Wait for the dialog to close
    WinWaitClose(hotkeyGui.Hwnd)
}

; Custom Modify Hotkey Dialog with proper button labels
;------------------------------------------------------------------------------
; Function: ShowModifyHotkeyDialog
; Params: currentHotkey, currentApp
; Returns: (see body) — behavior unchanged.
; Description: performs its core task – creates or updates a GUI dialog
; Notes: Documentation added 2025-09-13. No code changes.
;------------------------------------------------------------------------------
ShowModifyHotkeyDialog(currentHotkey, currentApp) {
    modifyGui := Gui("", "Modify Hotkey")
    
    WFX_AppIconApply(modifyGui)
    
    ; Add info labels
    modifyGui.Add("Text", "x10 y10 w400", "Current hotkey: " . currentHotkey)
    modifyGui.Add("Text", "x10 y30 w400", "Current application: " . currentApp)
    modifyGui.Add("Text", "x10 y60 w400", "Choose what to modify:")
    
    ; Add custom buttons
    changeHotkeyBtn := modifyGui.Add("Button", "x10 y90 w150 h30", "Change &Hotkey")
    changeAppBtn := modifyGui.Add("Button", "x170 y90 w150 h30", "Change &Application")
    cancelBtn := modifyGui.Add("Button", "x330 y90 w80 h30", "&Cancel")
    
    dialogResult := ""
    
    ; Define button event handler functions
    ChangeHotkeyHandler(*) {
        dialogResult := "hotkey"
        modifyGui.Destroy()
    }
    
    ChangeAppHandler(*) {
        dialogResult := "application"
        modifyGui.Destroy()
    }
    
    CancelModifyHandler(*) {
        dialogResult := "cancel"
        modifyGui.Destroy()
    }
    
    CloseModifyHandler(*) {
        dialogResult := "cancel"
        modifyGui.Destroy()
    }
    
    ; Button event handlers
    changeHotkeyBtn.OnEvent("Click", ChangeHotkeyHandler)
    changeAppBtn.OnEvent("Click", ChangeAppHandler)
    cancelBtn.OnEvent("Click", CancelModifyHandler)
    
    ; Window close handlers
    modifyGui.OnEvent("Close", CloseModifyHandler)
    modifyGui.OnEvent("Escape", CloseModifyHandler)
    
    ; Show dialog and wait
    modifyGui.Show("w420 h140")
    WinWaitClose(modifyGui.Hwnd)
    
    return dialogResult
}
; ===============================
; INSTALLATION / STARTUP FEATURES
; ===============================
;------------------------------------------------------------------------------
; Function: CheckInstallationStatus
; Params: (none)
; Returns: (see body) — behavior unchanged.
; Description: checks the installation – manages directories; does string/regex processing; handles install/portable/user paths
; Notes: Documentation added 2025-09-13. No code changes.
;------------------------------------------------------------------------------
CheckInstallationStatus() {
    global documentsInstallPath, isInstalled, isFirstRun, installPath, isPortableMode, portableDataPath, DataDir
    ; Paths to check
    installedExe := documentsInstallPath "\" A_ScriptName
    installedAlt := documentsInstallPath "\Wayfinder Menu.exe"
    marker       := documentsInstallPath "\.installed"
    portableDirName := "Wayfinder Menu"
    portableDir  := A_ScriptDir "\" portableDirName
    portableExe  := portableDir "\" A_ScriptName

    try {
        ; 0) If already running from the Documents install path, treat as installed
        if (InStr(A_ScriptDir, documentsInstallPath) = 1) {
            installPath      := A_ScriptDir
            isInstalled      := true
            isFirstRun       := false
            isPortableMode   := false
            DataDir          := installPath
            return INSTALL_STATUS_INSTALLED
        }

        ; 1) If we are inside a portable folder (A_ScriptDir ends with "\Wayfinder Menu" or "\Wayfinder Menu\")
        if RegExMatch(A_ScriptDir, "i)\\Wayfinder Menu\\?$") {
            isInstalled      := false
            isFirstRun       := false
            isPortableMode   := true
            portableDataPath := A_ScriptDir
            DataDir          := A_ScriptDir
            return INSTALL_STATUS_PORTABLE
        }

        ; 2) If a proper install exists in Documents, prefer that
        if (FileExist(marker) || FileExist(installedExe) || FileExist(installedAlt)) {
            installPath      := documentsInstallPath
            isInstalled      := true
            isFirstRun       := false
            isPortableMode   := false
            DataDir          := installPath
            return INSTALL_STATUS_INSTALLED
        }

        ; 3) If a valid portable copy exists next to the script, run in portable mode
        if (DirExist(portableDir) && (FileExist(portableExe) || FileExist(portableDir "\assets\wayfinder_icon.ico"))) {
            isInstalled      := false
            isFirstRun       := false
            isPortableMode   := true
            portableDataPath := A_ScriptDir
            DataDir          := portableDir
            return INSTALL_STATUS_PORTABLE
        }

        ; 4) Otherwise, treat as first run and show setup
        isInstalled      := false
        isFirstRun       := true
        isPortableMode   := false   ; undecided until user picks 'Portable' in setup
        portableDataPath := ""      ; not applicable yet
        DataDir          := ""      ; do NOT create .\Wayfinder Menu until user chooses Portable
        return INSTALL_STATUS_FIRST_RUN

    } catch Error as _ {
        ; On unexpected failure, fall back to portable
        isInstalled      := false
        isFirstRun       := false
        isPortableMode   := true
        portableDataPath := A_ScriptDir
        DataDir          := portableDir
        return INSTALL_STATUS_PORTABLE
    }
}


;------------------------------------------------------------------------------
; Function: InstallToDocuments
; Params: (none)
; Returns: (see body) — behavior unchanged.
; Description: installs the installation – manages directories; shows message boxes; handles install/portable/user paths
; Notes: Documentation added 2025-09-13. No code changes.
;------------------------------------------------------------------------------
InstallToDocuments() {
    global documentsInstallPath, currentExecutablePath, installPath, isInstalled
    global isPortableMode, suppressFileCreation, installedExePath
    try {
        if (!DirExist(documentsInstallPath)) {
            DirCreate(documentsInstallPath)
        }
        if (!CopyMainExecutable()) {
            MsgBox("Failed to copy the main script to the Documents folder.", "Installation Error", "OK IconX")
            return false
        }
        if (!IsSet(installedExePath) || installedExePath = "") {
            installedExePath := documentsInstallPath "\" A_ScriptName
        }
if (!CopyDataFiles()) {
            MsgBox("Some data files failed to copy. The app will still continue.", "Copy Warning", "OK Icon!")
        }
        ; Create installation marker (ensure path is set)
        installPath := documentsInstallPath
        CreateInstallationMarker()
        isInstalled := true
        installPath := documentsInstallPath
        isPortableMode := false
        suppressFileCreation := true
        return true
    } catch Error as e {
        MsgBox("Installation failed: " . e.Message, "Installation Error", "OK IconX")
        return false
    }
}
;------------------------------------------------------------------------------
; Function: CopyMainExecutable
; Params: (none)
; Returns: (see body) — behavior unchanged.
; Description: performs its core task – installs or copies files; manages directories; shows message boxes
; Notes: Documentation added 2025-09-13. No code changes.
;------------------------------------------------------------------------------
CopyMainExecutable() {
    global documentsInstallPath, installedExePath
    try {
        if (!DirExist(documentsInstallPath))
            DirCreate(documentsInstallPath)
        src := A_ScriptFullPath
        ; The installed copy keeps the file name it was started with.
        dest := documentsInstallPath "\" A_ScriptName
        FileCopy(src, dest, true)
        installedExePath := dest
        return true
    } catch Error as e {
        MsgBox("CopyMainExecutable failed: " . e.Message, "Install Error", "OK IconX")
        return false
    }
}
;------------------------------------------------------------------------------
; Function: CopyDataFiles
; Params: (none)
; Returns: (see body) — behavior unchanged.
; Description: performs its core task – manages directories
; Notes: Documentation added 2025-09-13. No code changes.
;------------------------------------------------------------------------------
CopyDataFiles() {
    global documentsInstallPath
    try {
        ok := true
        srcAssets := A_ScriptDir "\assets"
        dstAssets := documentsInstallPath "\assets"
        if (DirExist(srcAssets)) {
            ok := CopyFolderRecursive(srcAssets, dstAssets) && ok
        }
        try {
            WFX_EnsureAssets()
        } catch as _ {
        }
        return ok
    } catch Error as e {
        return false
    }
}


;------------------------------------------------------------------------------
; Function: CreateInstallationMarker
; Params: (none)
; Returns: (see body) — behavior unchanged.
; Description: builds the installation – manages directories
; Notes: Documentation added 2025-09-13. No code changes.
;------------------------------------------------------------------------------
CreateInstallationMarker() {
    global installPath, documentsInstallPath, CURRENT_VERSION
    try {
        markerContent := "Installed: " . A_Now . "`n"
        markerContent .= "Version: " . CURRENT_VERSION . "`n"
        markerContent .= "Executable: " . A_ScriptName . "`n"
        targetDir := (installPath != "" ? installPath : documentsInstallPath)
        if (!DirExist(targetDir)) {
            DirCreate(targetDir)
        }
        FileAppend(markerContent, targetDir . "\.installed")
    } catch {
        ; Ignore marker failure
    }
}

; --- Startup (Run at login) helpers ---

;------------------------------------------------------------------------------
; Function: AddToStartup
; Params: (none)
; Returns: (see body) — behavior unchanged.
; Description: performs its core task the startup settings – shows message boxes; handles install/portable/user paths
; Notes: Documentation added 2025-09-13. No code changes.
;------------------------------------------------------------------------------
AddToStartup() {
    global startupFolderPath
    try {
        startupShortcutPath := startupFolderPath . "\Wayfinder Menu.lnk"
        targetPath := (FileExist(A_ScriptFullPath) ? A_ScriptFullPath : A_ScriptDir . "\" . A_ScriptName)
        static shell := ComObject("WScript.Shell")
        shortcut := shell.CreateShortcut(startupShortcutPath)
        shortcut.TargetPath := targetPath
        shortcut.WorkingDirectory := A_ScriptDir
        shortcut.Description := "Wayfinder Menu"
        if (A_IsCompiled) {
            shortcut.IconLocation := targetPath . ",0"
        }
        shortcut.Save()
        return FileExist(startupShortcutPath)
    } catch Error as e {
        MsgBox("Failed to add to startup: " . e.Message, "Startup Error", "OK IconX")
        return false
    }
}

;------------------------------------------------------------------------------
; Function: RemoveFromStartup
; Params: (none)
; Returns: (see body) — behavior unchanged.
; Description: removes the startup settings – shows message boxes; handles install/portable/user paths
; Notes: Documentation added 2025-09-13. No code changes.
;------------------------------------------------------------------------------
RemoveFromStartup() {
    global startupFolderPath
    try {
        startupShortcutPath := startupFolderPath . "\Wayfinder Menu.lnk"
        if (FileExist(startupShortcutPath)) {
            FileDelete(startupShortcutPath)
        }
        return !FileExist(startupShortcutPath)
    } catch Error as e {
        MsgBox("Failed to remove from startup: " . e.Message, "Startup Error", "OK IconX")
        return false
    }
}

;------------------------------------------------------------------------------
; Function: IsInStartup
; Params: (none)
; Returns: (see body) — behavior unchanged.
; Description: checks the startup settings
; Notes: Documentation added 2025-09-13. No code changes.
;------------------------------------------------------------------------------
IsInStartup() {
    global startupFolderPath
    return FileExist(startupFolderPath . "\Wayfinder Menu.lnk")
}

; --- First time setup & update dialogs ---

;------------------------------------------------------------------------------
; Function: ShowFirstTimeSetup
; Params: (none)
; Returns: (see body) — behavior unchanged.
; Description: initializes – creates or updates a GUI dialog; launches external programs/files; handles install/portable/user paths
; Notes: Documentation added 2025-09-13. No code changes.
;------------------------------------------------------------------------------
ShowFirstTimeSetup() {
    global documentsInstallPath, installedExePath
    setupGui := Gui("", "Wayfinder Menu - First Time Setup")
    WFX_AppIconApply(setupGui)

    setupGui.Add("Text", "x10 y10 w480 h60", "Welcome to Wayfinder Menu! How would you like to run it?")
    installRadio := setupGui.Add("Radio", "x20 y80 w450 Checked Group", "&Install to Documents folder (Recommended)")
    setupGui.Add("Text", "x40 y105 w430", "Creates: " . documentsInstallPath)
    portableRadio := setupGui.Add("Radio", "x20 y130 w450", "Run in &portable mode (no installation)")

    setupGui.Add("GroupBox", "x10 y165 w480 h95", "Preferences")
    startupCheck := setupGui.Add("CheckBox", "x20 y190 w450 Checked", "&Run at Windows startup")
    desktopCheck := setupGui.Add("CheckBox", "x20 y215 w450 Checked", "Create &desktop shortcut")

    middleMouseCheck := setupGui.Add("CheckBox", "x20 y240 w450 Checked", "Also open with &middle mouse button")
    
    ; --- Explicit defaults for radios to prevent dual-selection ---
    installRadio.Value := 1
    portableRadio.Value := 0
middleMouseCheck.Value := 1

    continueBtn := setupGui.Add("Button", "x260 y255 w110 Default", "Continue")
    cancelBtn := setupGui.Add("Button", "x380 y255 w110", "Cancel")

    selectedInstall := true
    selectedStartup := true
    selectedDesktop := true
    setupChoice := ""

    installRadio.OnEvent("Click", InstallRadio_Click)
portableRadio.OnEvent("Click", PortableRadio_Click)
startupCheck.OnEvent("Click", StartupCheck_Click)
desktopCheck.OnEvent("Click", DesktopCheck_Click)
selectedMiddleMouse := middleMouseCheck.Value
middleMouseCheck.OnEvent("Click", MiddleMouse_Click)
    continueBtn.OnEvent("Click", Continue_Click)
    cancelBtn.OnEvent("Click", ShowFTS_Cancel.Bind(setupGui, &setupChoice))


    Continue_Click(*) {
    ShowFTS_Continue(installRadio, startupCheck, desktopCheck, middleMouseCheck, setupGui,
        &selectedInstall, &selectedStartup, &selectedDesktop, &selectedMiddleMouse, &setupChoice)
}


; Local handlers
InstallRadio_Click(*) {
    installRadio.Value := 1
    portableRadio.Value := 0
    selectedInstall := true
    startupCheck.Value := 1
    desktopCheck.Value := 1
    selectedStartup := 1
    selectedDesktop := 1
}
PortableRadio_Click(*) {
    installRadio.Value := 0
    portableRadio.Value := 1
    selectedInstall := false
    startupCheck.Value := 0
    desktopCheck.Value := 0
    selectedStartup := 0
    selectedDesktop := 0
}
StartupCheck_Click(*) {
    selectedStartup := startupCheck.Value
}
DesktopCheck_Click(*) {
    selectedDesktop := desktopCheck.Value
}
MiddleMouse_Click(*) {
    selectedMiddleMouse := middleMouseCheck.Value
}
setupGui.Show("w500 h295")
    WinWaitClose("ahk_id " . setupGui.Hwnd)

    if (setupChoice != "continue")
        return
    return
}
;------------------------------------------------------------------------------
; Function: ShowFTS_Continue
; Params: installRadio, startupCheck, desktopCheck, middleMouseCheck, setupGui , &selectedInstall, &selectedStartup, &selectedDesktop, &selectedMiddleMouse, &setupChoice, *
; Returns: (see body) — behavior unchanged.
; Description: performs its core task – installs or copies files; manages directories; shows message boxes
; Notes: Documentation added 2025-09-13. No code changes.
;------------------------------------------------------------------------------
ShowFTS_Continue(installRadio, startupCheck, desktopCheck, middleMouseCheck, setupGui
    , &selectedInstall, &selectedStartup, &selectedDesktop, &selectedMiddleMouse, &setupChoice, *) {
    global documentsInstallPath, installedExePath, useMiddleMouse, DataDir, isInstalled, isPortableMode

    try {
        selectedInstall      := (installRadio.Value = 1)
        selectedStartup      := startupCheck.Value
        selectedDesktop      := desktopCheck.Value
        selectedMiddleMouse  := middleMouseCheck.Value

        if (selectedInstall) {
            ; --- INSTALL TO DOCUMENTS ---
            ; Perform actual install (copy files)
            if (!InstallToDocuments()) {
                MsgBox("Installation failed. Please check write permissions for " . documentsInstallPath, "Install Error", "OK IconX")
                return
            }
            newExecutablePath := (installedExePath != "" && FileExist(installedExePath))
                ? installedExePath
                : documentsInstallPath "\" A_ScriptName

            ; Set mode & path FIRST so DataPath("") resolves to installed folder
            DataDir       := documentsInstallPath
            isInstalled   := true
            isPortableMode:= false

            ; Apply preferences
            useMiddleMouse := (selectedMiddleMouse = 1)
            ApplyMiddleMouseOption()

            ; Persist and assets
            DirCreate(DataPath(""))
            WFX_EnsureAssets()
            SaveSettings()

            ; Shortcuts (install mode only)
            if (selectedDesktop = 1)
                CreateDesktopShortcut("Wayfinder Menu", newExecutablePath, documentsInstallPath, true)
            if (selectedStartup = 1)
                CreateStartupShortcut("Wayfinder Menu", newExecutablePath, documentsInstallPath, true)

            ; Launch installed exe and exit setup
            try Run(newExecutablePath)
            setupChoice := "continue"
            try setupGui.Destroy()
            ExitApp
            return
        } else {
            ; --- PORTABLE MODE ---
            isInstalled    := false
            isPortableMode := true
            DataDir        := A_ScriptDir "\Wayfinder Menu"

            ; Create portable data folder and assets
            EnsurePortableDataDir()

            ; Apply preferences
            useMiddleMouse := (selectedMiddleMouse = 1)
            ApplyMiddleMouseOption()

            DirCreate(DataPath(""))
            WFX_EnsureAssets()

            ; Copy this script/exe into the portable folder and relaunch from there
            newScriptPath := DataDir "\" A_ScriptName
            try FileCopy(A_ScriptFullPath, newScriptPath, true)
            try Run(newScriptPath)

            ; Do NOT create any shortcuts in portable mode

            ; Close installer instance
            setupChoice := "continue"
            try setupGui.Destroy()
            ExitApp
            return
        }
    } catch Error as e {
        MsgBox("Error applying setup: " . e.Message, "Wayfinder Menu", "OK")
        return
    }
}

;------------------------------------------------------------------------------
; Function: ShowFTS_Cancel
; Params: setupGui, &setupChoice, *
; Returns: (see body) — behavior unchanged.
; Description: performs its core task
; Notes: Documentation added 2025-09-13. No code changes.
;------------------------------------------------------------------------------
ShowFTS_Cancel(setupGui, &setupChoice, *) {
    setupChoice := "cancel"
    try setupGui.Destroy()
}


;------------------------------------------------------------------------------
; Function: WFX_GetInstalledTarget
; Params: (none)
; Returns: (see body) — behavior unchanged.
; Description: retrieves the installation – manages directories
; Notes: Documentation added 2025-09-13. No code changes.
;------------------------------------------------------------------------------
WFX_GetInstalledTarget() {
    target := A_ScriptFullPath
    if (IsSet(installedExePath) && installedExePath != "" && FileExist(installedExePath)) {
        target := installedExePath
    } else if (IsSet(documentsInstallPath) && DirExist(documentsInstallPath)) {
        if (FileExist(documentsInstallPath "\Wayfinder Menu.exe"))
            target := documentsInstallPath "\Wayfinder Menu.exe"
        else if (FileExist(documentsInstallPath "\" A_ScriptName))
            target := documentsInstallPath "\" A_ScriptName
    }
    return target
}


;------------------------------------------------------------------------------
; Function: WFX_GetInstallDir
; Params: (none)
; Returns: (see body) — behavior unchanged.
; Description: retrieves the installation
; Notes: Documentation added 2025-09-13. No code changes.
;------------------------------------------------------------------------------
WFX_GetInstallDir() {
    target := WFX_GetInstalledTarget()
    SplitPath(target, , &dirOut)
    return dirOut
}


;------------------------------------------------------------------------------
; Function: WFX_RecreateShortcutNow
; Params: shortcutName := "Wayfinder Menu"
; Returns: (see body) — behavior unchanged.
; Description: builds the shortcuts – manages directories
; Notes: Documentation added 2025-09-13. No code changes.
;------------------------------------------------------------------------------
WFX_RecreateShortcutNow(shortcutName := "Wayfinder Menu") {
    if DesktopShortcutExists(shortcutName) {
        RemoveDesktopShortcut(shortcutName)
    } else {
        target := A_ScriptFullPath
        if (IsSet(installedExePath) && installedExePath != "" && FileExist(installedExePath)) {
            target := installedExePath
        } else if (IsSet(documentsInstallPath) && DirExist(documentsInstallPath)) {
            if (FileExist(documentsInstallPath "\Wayfinder Menu.exe"))
                target := documentsInstallPath "\Wayfinder Menu.exe"
            else if (FileExist(documentsInstallPath "\" A_ScriptName))
                target := documentsInstallPath "\" A_ScriptName
        }
        SplitPath(target, , &dirOut)
        dir := dirOut
        CreateDesktopShortcut(shortcutName, target, dir, true)
    }
    return DesktopShortcutExists(shortcutName)
}


;------------------------------------------------------------------------------
; UPDATES
;   Wayfinder Menu looks for a newer version a few seconds after it starts and
;   when "Check for Updates" is chosen. Three files on the main branch of the
;   public GitHub repository drive it:
;     Wayfinder_version.txt     the latest version number, e.g. 2.3.0
;     RELEASE_NOTES.txt         plain-text notes shown in the update window
;     wayfinder_menu.exe        the code-signed program
;   A download is installed only if it is signed by EyeTech Analytics LLC and
;   carries the version number that was announced.
;   The update window lists what changed and offers Update Now, Remind Me Later
;   (asks again in 7 days) and Skip This Version.
;------------------------------------------------------------------------------
WF_UpdateBase() {
    return "https://raw.githubusercontent.com/eyetechanalytics/Wayfinder/"
}

WF_HomeUrl() {
    return "https://eyetechanalytics.com/wayfinder/"
}

WF_PublisherName() {
    return "EyeTech Analytics LLC"
}

; True when the program was started with the given command-line switch.
WF_HasSwitch(name) {
    for arg in A_Args {
        if (arg = name)
            return true
    }
    return false
}

WF_QuoteArg(arg) {
    return '"' . StrReplace(arg, '"', '\"') . '"'
}

; Compares two dotted version strings. Returns true if latest > current.
; Anything that is not a number counts as 0, so odd input cannot raise an error.
WF_IsNewerVersion(latest, current) {
    lParts := StrSplit(Trim(latest),  ".")
    cParts := StrSplit(Trim(current), ".")
    loop Max(lParts.Length, cParts.Length) {
        l := (lParts.Length >= A_Index && IsDigit(lParts[A_Index]) && lParts[A_Index] != "") ? Integer(lParts[A_Index]) : 0
        c := (cParts.Length >= A_Index && IsDigit(cParts[A_Index]) && cParts[A_Index] != "") ? Integer(cParts[A_Index]) : 0
        if (l > c)
            return true
        if (l < c)
            return false
    }
    return false
}

; Returns the text of a small file on the update server, or "" on any error.
WF_FetchText(url) {
    try {
        http := ComObject("WinHttp.WinHttpRequest.5.1")
        http.SetTimeouts(6000, 6000, 6000, 6000)
        http.Open("GET", url . "?t=" . A_TickCount, false)
        http.Send()
        if (http.Status = 200)
            return http.ResponseText
    } catch {
    }
    return ""
}

WF_RemoteFileExists(url) {
    try {
        http := ComObject("WinHttp.WinHttpRequest.5.1")
        http.SetTimeouts(6000, 6000, 6000, 6000)
        http.Open("HEAD", url, false)
        http.Send()
        return (http.Status = 200)
    } catch {
        return false
    }
}

; The installed program in Documents\Wayfinder Menu, or "" when there is none.
WF_FindInstalledExe() {
    global documentsInstallPath
    candidates := []
    for lnk in [A_Startup . "\Wayfinder Menu.lnk", A_Desktop . "\Wayfinder Menu.lnk"] {
        try {
            if (FileExist(lnk)) {
                FileGetShortcut(lnk, &lnkTarget)
                candidates.Push(lnkTarget)
            }
        } catch {
        }
    }
    candidates.Push(documentsInstallPath . "\" . A_ScriptName)
    candidates.Push(documentsInstallPath . "\Wayfinder Menu.exe")
    candidates.Push(documentsInstallPath . "\wayfinder_menu.exe")
    for path in candidates {
        if (path != "" && InStr(path, documentsInstallPath . "\") = 1 && SubStr(path, -4) = ".exe" && FileExist(path))
            return path
    }
    try {
        loop files documentsInstallPath . "\*.exe"
            return A_LoopFileFullPath
    } catch {
    }
    return ""
}

; Version number stored in a program file, without trailing ".0" parts beyond
; three numbers. Builds older than 2.3.0 carry no Wayfinder version and report
; a lower number, so they always count as older.
WF_GetExeVersion(path) {
    ver := ""
    try ver := FileGetVersion(path)
    if (RegExMatch(ver, "^(\d+\.\d+\.\d+)\.\d+$", &m))
        ver := m[1]
    return ver
}

; The program file an update should replace.
WF_GetUpdateTargetPath() {
    global documentsInstallPath
    if (InStr(A_ScriptDir, documentsInstallPath) = 1)
        return A_ScriptFullPath
    if (!RegExMatch(A_ScriptDir, "i)\\Wayfinder Menu\\?$")) {
        installed := WF_FindInstalledExe()
        if (installed != "")
            return installed
    }
    return A_ScriptFullPath
}

; True only when Windows reports a valid code signature from EyeTech Analytics
; LLC on the file. The path is passed in an environment variable so that no
; character in it can change the command.
WF_IsSignedByPublisher(path) {
    psExe := A_WinDir . "\System32\WindowsPowerShell\v1.0\powershell.exe"
    if (!FileExist(psExe))
        return false
    psCmd := "$s = Get-AuthenticodeSignature -LiteralPath $env:WF_VERIFY_FILE; "
        . "if ($s.Status -eq 'Valid' -and $s.SignerCertificate.Subject -match 'O=EyeTech Analytics LLC') { exit 0 } else { exit 3 }"
    try {
        EnvSet("WF_VERIFY_FILE", path)
        exitCode := RunWait(WF_QuoteArg(psExe) . ' -NoProfile -NonInteractive -ExecutionPolicy Bypass -Command "' . psCmd . '"', , "Hide")
        return (exitCode = 0)
    } catch {
        return false
    }
}

; Downloads the new program, checks its signature, then starts a hidden helper
; that waits for this copy to close, swaps the file and starts the new version.
; The old program is kept beside it as <name>.previous.
WF_DownloadAndInstallUpdate(downloadURL, latestVersion) {
    tempDir := A_Temp . "\WayfinderUpdate"
    tempExe := tempDir . "\wayfinder_menu." . latestVersion . ".download.exe"
    helperPath := tempDir . "\Install-WayfinderUpdate.ps1"
    targetExe := WF_GetUpdateTargetPath()

    try {
        DirCreate(tempDir)
        if FileExist(tempExe)
            FileDelete(tempExe)

        Download(downloadURL . "?t=" . A_TickCount, tempExe)

        if (!FileExist(tempExe) || FileGetSize(tempExe) < 500000)
            throw Error("The downloaded update file is missing or too small.")

        ; The server can lag a few minutes behind a new release. Never install
        ; a file that is older than the version that was announced.
        if (WF_IsNewerVersion(latestVersion, WF_GetExeVersion(tempExe))) {
            try FileDelete(tempExe)
            throw Error("The download server is still providing an older version. Please try again in a few minutes.")
        }

        if (!WF_IsSignedByPublisher(tempExe)) {
            try FileDelete(tempExe)
            throw Error("The downloaded file is not signed by " . WF_PublisherName() . ", so it was not installed.")
        }

        scriptText := ""
        scriptText .= "param([int]$AppPid, [string]$Source, [string]$Target)`r`n"
        scriptText .= "$ErrorActionPreference = 'Stop'`r`n"
        scriptText .= "try { Wait-Process -Id $AppPid -Timeout 30 -ErrorAction SilentlyContinue } catch { }`r`n"
        scriptText .= "Start-Sleep -Milliseconds 500`r`n"
        scriptText .= "$targetDir = Split-Path -Parent $Target`r`n"
        scriptText .= "New-Item -ItemType Directory -Path $targetDir -Force | Out-Null`r`n"
        scriptText .= "$backup = $Target + '.previous'`r`n"
        scriptText .= "$ok = $false`r`n"
        scriptText .= "for ($i = 0; $i -lt 30; $i++) {`r`n"
        scriptText .= "  try {`r`n"
        scriptText .= "    if ((Test-Path -LiteralPath $Target) -and -not (Test-Path -LiteralPath $backup)) { Copy-Item -LiteralPath $Target -Destination $backup -Force }`r`n"
        scriptText .= "    Copy-Item -LiteralPath $Source -Destination $Target -Force`r`n"
        scriptText .= "    $ok = $true; break`r`n"
        scriptText .= "  } catch { Start-Sleep -Milliseconds 500 }`r`n"
        scriptText .= "}`r`n"
        scriptText .= "if ($ok) { try { Remove-Item -LiteralPath $Source -Force -ErrorAction SilentlyContinue } catch { } }`r`n"
        scriptText .= "Start-Process -FilePath $Target`r`n"
        scriptText .= "if (!$ok) { exit 1 }`r`n"

        if FileExist(helperPath)
            FileDelete(helperPath)
        ; A fresh backup of the version being replaced
        try {
            if (FileExist(targetExe . ".previous"))
                FileDelete(targetExe . ".previous")
        } catch {
        }
        FileAppend(scriptText, helperPath, "UTF-8")

        psExe := A_WinDir . "\System32\WindowsPowerShell\v1.0\powershell.exe"
        currentPID := DllCall("GetCurrentProcessId", "UInt")
        cmd := WF_QuoteArg(psExe)
            . " -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File " . WF_QuoteArg(helperPath)
            . " -AppPid " . currentPID
            . " -Source " . WF_QuoteArg(tempExe)
            . " -Target " . WF_QuoteArg(targetExe)

        MsgBox("Wayfinder Menu " . latestVersion . " has been downloaded. Wayfinder Menu will now close, update and start again.`n`n"
            . "Your menu items, hotkeys, auto strings and settings are not changed.",
            "Wayfinder Menu Update Ready", 64|4096)
        Run(cmd, , "Hide")
        ExitApp()
    } catch as err {
        MsgBox("Wayfinder Menu could not install the update automatically:`n"
            . err.Message . "`n`nYou can download it yourself from:`n" . WF_HomeUrl(),
            "Wayfinder Menu Update Failed", 48|4096)
    }
}

; Screen-reader-friendly update window. The release notes are in a read-only
; edit box that has focus when the window opens.
;   Update Now         - download and install
;   Remind Me Later    - ask again after 7 days (also Escape / Close)
;   Skip This Version  - do not ask again until a newer version exists
WF_ShowUpdatePrompt(latestVersion, notes, downloadURL, testMode := false) {
    global CURRENT_VERSION, updateSkippedVersion, updateRemindAfter
    static openGui := ""
    if (IsObject(openGui)) {
        try {
            openGui.Show()
            return
        } catch {
            openGui := ""
        }
    }
    notes := StrReplace(StrReplace(notes, "`r`n", "`n"), "`n", "`r`n")

    updGui := Gui("+AlwaysOnTop", "Wayfinder Menu Update Available")
    openGui := updGui
    WFX_AppIconApply(updGui)
    updGui.SetFont("s11")
    updGui.Add("Text", "w600", "Wayfinder Menu " . latestVersion . " is available. You are using version " . CURRENT_VERSION . ".")
    updGui.Add("Text", "w600 y+10", "What is new in version " . latestVersion . ":")
    notesEdit := updGui.Add("Edit", "w600 r14 ReadOnly VScroll", notes)
    btnNow := updGui.Add("Button", "w180 y+12 Default", A_IsCompiled || testMode ? "&Update Now" : "&Open Download Page")
    btnLater := updGui.Add("Button", "w190 x+10 yp", "&Remind Me Later")
    btnSkip := updGui.Add("Button", "w210 x+10 yp", "&Skip This Version")
    btnNow.OnEvent("Click", UpdateNow)
    btnLater.OnEvent("Click", RemindLater)
    btnSkip.OnEvent("Click", SkipVersion)
    updGui.OnEvent("Close", RemindLater)
    updGui.OnEvent("Escape", RemindLater)
    updGui.Show()
    notesEdit.Focus()
    try SendMessage(0xB1, 0, 0, notesEdit)   ; EM_SETSEL: clear the select-all highlight

    CloseGui() {
        openGui := ""
        updGui.Destroy()
    }
    UpdateNow(*) {
        CloseGui()
        if (testMode)
            FinishTest("Update Now")
        else if (A_IsCompiled)
            WF_DownloadAndInstallUpdate(downloadURL, latestVersion)
        else
            try Run(WF_HomeUrl())
    }
    RemindLater(*) {
        CloseGui()
        if (testMode) {
            FinishTest("Remind Me Later")
        } else {
            updateRemindAfter := DateAdd(A_Now, 7, "Days")
            SaveSettings()
        }
    }
    SkipVersion(*) {
        CloseGui()
        if (testMode) {
            FinishTest("Skip This Version")
        } else {
            updateSkippedVersion := latestVersion
            SaveSettings()
        }
    }
    FinishTest(choice) {
        MsgBox("Test mode: you chose " . choice . ". Nothing was downloaded or saved.",
            "Wayfinder Menu Update Test", 64|4096)
    }
}

; Shows the update window in test mode: start the program with /testupdateprompt.
; Uses RELEASE_NOTES.txt beside the program when it exists.
WF_TestUpdatePrompt() {
    global CURRENT_VERSION
    notes := ""
    notesFile := A_ScriptDir . "\RELEASE_NOTES.txt"
    if FileExist(notesFile) {
        try notes := FileRead(notesFile, "UTF-8")
    }
    if (notes = "")
        notes := "Sample release notes.`n`n- First fix or feature.`n- Second fix or feature."
    WF_ShowUpdatePrompt(CURRENT_VERSION . " (test)", notes, "", true)
}

; manual = true when the user chose "Check for Updates": always report the
; result, and ignore earlier "Remind Me Later" / "Skip This Version" choices.
WF_CheckForUpdate(manual := false) {
    global CURRENT_VERSION, updateSkippedVersion, updateRemindAfter
    static busy := false
    if (busy)
        return
    busy := true
    try {
        latestVersion := Trim(WF_FetchText(WF_UpdateBase() . "main/Wayfinder_version.txt"), " `t`r`n")

        ; Should be digits and dots only; anything else means no usable answer.
        if (!RegExMatch(latestVersion, "^\d+(\.\d+){0,3}$")) {
            if (manual)
                MsgBox("Wayfinder Menu could not check for updates right now. Check your internet connection and try again.`n`n"
                    . "The latest version is always at:`n" . WF_HomeUrl(), "Check for Updates", 48)
            return
        }

        if (!WF_IsNewerVersion(latestVersion, CURRENT_VERSION)) {
            if (manual)
                MsgBox("You have the latest version of Wayfinder Menu (version " . CURRENT_VERSION . ").", "Check for Updates", 64)
            return
        }

        if (!manual) {
            if (updateSkippedVersion = latestVersion)
                return
            if (updateRemindAfter != "" && IsDigit(updateRemindAfter) && A_Now < updateRemindAfter)
                return
        }

        downloadURL := WF_UpdateBase() . "main/wayfinder_menu.exe"
        if (A_IsCompiled && !WF_RemoteFileExists(downloadURL)) {
            if (manual)
                MsgBox("Wayfinder Menu " . latestVersion . " has been announced but its download is not ready yet. Please try again later, or visit:`n"
                    . WF_HomeUrl(), "Check for Updates", 48)
            return
        }

        notes := WF_FetchText(WF_UpdateBase() . "main/RELEASE_NOTES.txt")
        if (notes = "" || InStr(notes, "<html") || InStr(notes, "<!DOCTYPE"))
            notes := "Release notes are not available right now. Visit " . WF_HomeUrl() . " for details."
        if (StrLen(notes) > 8000)
            notes := SubStr(notes, 1, 8000)
        WF_ShowUpdatePrompt(latestVersion, notes, downloadURL)
    } catch {
        ; Network unavailable or server unreachable
        if (manual)
            MsgBox("Wayfinder Menu could not check for updates right now.", "Check for Updates", 48)
    } finally {
        busy := false
    }
}

; Runs at startup when an installed copy exists in Documents but this copy was
; started from somewhere else, for example a newer download. A newer copy
; offers to update the installed one; otherwise the installed copy takes over,
; so two copies never run side by side with the same hotkeys.
WF_HandleRunFromOtherLocation() {
    global documentsInstallPath, CURRENT_VERSION, installedExePath
    if (!A_IsCompiled)
        return
    if (InStr(A_ScriptDir, documentsInstallPath) = 1)
        return
    target := WF_FindInstalledExe()
    if (target = A_ScriptFullPath)
        return
    if (target = "") {
        ; Data from an earlier setup (for example the script version) is in
        ; Documents, but no program file is. Offer to put this one there.
        answer := MsgBox("Wayfinder Menu already keeps its data in:`n" . documentsInstallPath . "`n`n"
            . "The program itself is not installed in that folder. Install this version there now? "
            . "Your menu items, hotkeys, auto strings and settings are kept, and existing shortcuts are pointed at it.`n`n"
            . "Choose No to run it from its current folder with the same data.",
            "Install Wayfinder Menu", "YesNo Icon?")
        if (answer != "Yes")
            return
        if (!InstallToDocuments())
            return
        target := (installedExePath != "") ? installedExePath : documentsInstallPath . "\" . A_ScriptName
        try {
            if (StartupShortcutExists())
                CreateStartupShortcut("Wayfinder Menu", target, documentsInstallPath, true)
            if (DesktopShortcutExists())
                CreateDesktopShortcut("Wayfinder Menu", target, documentsInstallPath, true)
        } catch {
        }
        try {
            Run(WF_QuoteArg(target))
            ExitApp
        } catch {
        }
        return
    }

    installedVer := WF_GetExeVersion(target)
    if (WF_IsNewerVersion(CURRENT_VERSION, installedVer)) {
        answer := MsgBox("Wayfinder Menu is already installed in:`n" . documentsInstallPath . "`n`n"
            . "You have started the newer version " . CURRENT_VERSION . " from:`n" . A_ScriptDir . "`n`n"
            . "Update the installed copy to version " . CURRENT_VERSION . "? Your menu items, hotkeys, auto strings and settings are kept.",
            "Update Wayfinder Menu", "YesNo Icon?")
        if (answer != "Yes")
            return   ; keep running this copy with the installed data, as before
        if (!WF_ReplaceInstalledCopy(target)) {
            MsgBox("The installed copy could not be replaced. Close Wayfinder Menu from its tray icon and try again.", "Update Wayfinder Menu", "OK Icon!")
            return
        }
    }
    try {
        Run(WF_QuoteArg(target))
        ExitApp
    } catch {
        ; The installed copy would not start: carry on with this one.
    }
}

; Closes the installed copy if it is running and copies this program over it.
WF_ReplaceInstalledCopy(target) {
    prevDetect := DetectHiddenWindows(true)
    try {
        for hwnd in WinGetList("ahk_exe " . target) {
            try ProcessClose(WinGetPID(hwnd))
        }
    } catch {
    }
    DetectHiddenWindows(prevDetect)

    try FileCopy(target, target . ".previous", true)
    loop 20 {
        try {
            FileCopy(A_ScriptFullPath, target, true)
            return true
        } catch {
            Sleep(250)
        }
    }
    return false
}

; About window: version, publisher and contact links.
WF_ShowAbout(*) {
    global CURRENT_VERSION
    static openGui := ""
    if (IsObject(openGui)) {
        try {
            openGui.Show()
            return
        } catch {
            openGui := ""
        }
    }
    aboutGui := Gui("", "About Wayfinder Menu")
    openGui := aboutGui
    WFX_AppIconApply(aboutGui)
    aboutGui.SetFont("s11")
    aboutGui.Add("Text", "w460", "Wayfinder Menu version " . CURRENT_VERSION)
    aboutGui.Add("Text", "w460 y+6", "A free keyboard launcher and text expander from " . WF_PublisherName() . ". Released under the MIT License.")
    q := Chr(34)
    links := "Website: <a href=" . q . WF_HomeUrl() . q . ">eyetechanalytics.com/wayfinder</a>`n"
    links .= "Source code: <a href=" . q . "https://github.com/eyetechanalytics/Wayfinder" . q . ">github.com/eyetechanalytics/Wayfinder</a>`n"
    links .= "Email: <a href=" . q . "mailto:wayfinder@eyetechanalytics.com" . q . ">wayfinder@eyetechanalytics.com</a>`n"
    links .= "Office: <a href=" . q . "tel:+18593572940" . q . ">(859) 357-2940</a>"
    aboutGui.Add("Link", "w460 r4 y+10", links)
    btnUpdate := aboutGui.Add("Button", "w200 y+12", "Check for &Updates")
    btnOk := aboutGui.Add("Button", "w100 x+10 yp Default", "&OK")
    btnUpdate.OnEvent("Click", (*) => WF_CheckForUpdate(true))
    btnOk.OnEvent("Click", CloseAbout)
    aboutGui.OnEvent("Close", CloseAbout)
    aboutGui.OnEvent("Escape", CloseAbout)
    aboutGui.Show()
    btnOk.Focus()

    CloseAbout(*) {
        openGui := ""
        aboutGui.Destroy()
    }
}


;------------------------------------------------------------------------------
; Function: ShowUninstallDialog
; Params: (none)
; Returns: (see body) — behavior unchanged.
; Description: installs the installation – creates or updates a GUI dialog; shows message boxes
; Notes: Documentation added 2025-09-13. No code changes.
;------------------------------------------------------------------------------
ShowUninstallDialog() {
    uninstallGui := Gui("", "Uninstall Wayfinder Menu")
    
    WFX_AppIconApply(uninstallGui)

    uninstallGui.Add("Text", "x10 y10 w400", "This will remove shortcuts and let you manually delete data if desired.")
    keepDataRadio := uninstallGui.Add("Radio", "x20 y40 w350 Checked Group", "Keep my data files (recommended)")
    removeDataRadio := uninstallGui.Add("Radio", "x20 y65 w350", "Remove data files (manual)")
    proceedBtn := uninstallGui.Add("Button", "x200 y95 w80 h30", "&Proceed")
    cancelBtn := uninstallGui.Add("Button", "x290 y95 w80 h30", "&Cancel")

    choice := ""
    proceedBtn.OnEvent("Click", (*) => (choice := "proceed", uninstallGui.Destroy()))
    cancelBtn.OnEvent("Click", (*) => (choice := "cancel", uninstallGui.Destroy()))

    uninstallGui.Show("w420 h140")
    WinWaitClose("ahk_id " . uninstallGui.Hwnd)

    if (choice = "proceed") {
        RemoveFromStartup()
        RemoveDesktopShortcut()
        MsgBox("Uninstall helpers complete. To fully remove the app, delete the folder:`n" . A_ScriptDir, "Uninstall Complete", "OK Iconi")
    }
}

; A lightweight dedicated Installation Settings dialog to avoid modifying the main settings layout

; ===============================
; END INSTALLATION FEATURES
; ===============================

; === WF desktop shortcut helpers (single definition) ===
;------------------------------------------------------------------------------
; Function: CreateDesktopShortcut
; Params: shortcutName := "Wayfinder Menu", target := "", workingDir := "", overwrite := true, iconFile := "", iconIndex := 0, args := ""
; Returns: (see body) — behavior unchanged.
; Description: builds the shortcuts – creates or manages shortcuts
; Notes: Documentation added 2025-09-13. No code changes.
;------------------------------------------------------------------------------
CreateDesktopShortcut(shortcutName := "Wayfinder Menu", target := "", workingDir := "", overwrite := true, iconFile := "", iconIndex := 0, args := "") {
    try {
        if (target = "") {
            global documentsInstallPath, isInstalled, isPortableMode
            if (isInstalled && !isPortableMode) {
                target := (FileExist(documentsInstallPath "\Wayfinder Menu.exe"))
                    ? documentsInstallPath "\Wayfinder Menu.exe"
                    : documentsInstallPath "\" A_ScriptName
                workingDir := documentsInstallPath
            } else {
                target := A_ScriptFullPath
                workingDir := A_ScriptDir
            }
        }
        if (workingDir = "")
            SplitPath(target, , &workingDir)

        lnkp := A_Desktop "\" shortcutName ".lnk"
        if (!overwrite && FileExist(lnkp))
            return true
        if (FileExist(lnkp))
            FileDelete(lnkp)

        if (iconFile = "") {
            if FileExist(DataPath("assets\wayfinder_icon.ico"))
                iconFile := DataPath("assets\wayfinder_icon.ico")
            else if FileExist(A_ScriptDir "\assets\wayfinder_icon.ico")
                iconFile := A_ScriptDir "\assets\wayfinder_icon.ico"
            else if FileExist(workingDir "\assets\wayfinder_icon.ico")
                iconFile := workingDir "\assets\wayfinder_icon.ico"
            else
                iconFile := target
        }

        FileCreateShortcut(target, lnkp, workingDir, args, "Wayfinder Menu", iconFile, "", iconIndex)
        return FileExist(lnkp)
    } catch Error as e {
        return false
    }
}
;------------------------------------------------------------------------------
; Function: ShortcutCheckbox_Toggle
; Params: ctrl
; Returns: (see body) — behavior unchanged.
; Description: checks the shortcuts – manages directories
; Notes: Documentation added 2025-09-13. No code changes.
;------------------------------------------------------------------------------
ShortcutCheckbox_Toggle(ctrl) {
    name := "Wayfinder Menu"
    if (ctrl.Value) {
        target := A_ScriptFullPath
        if (IsSet(installedExePath) && installedExePath != "" && FileExist(installedExePath)) {
            target := installedExePath
        } else if (IsSet(documentsInstallPath) && DirExist(documentsInstallPath)) {
            if (FileExist(documentsInstallPath "\Wayfinder Menu.exe"))
                target := documentsInstallPath "\Wayfinder Menu.exe"
            else if (FileExist(documentsInstallPath "\" A_ScriptName))
                target := documentsInstallPath "\" A_ScriptName
        }
        SplitPath(target, , &dirOut)
        dir := dirOut
        CreateDesktopShortcut(name, target, dir, true)
    } else {
        RemoveDesktopShortcut(name)
    }
    ctrl.Value := DesktopShortcutExists(name) ? 1 : 0
}




;------------------------------------------------------------------------------
; Function: RemoveDesktopShortcut
; Params: name := "Wayfinder Menu"
; Returns: (see body) — behavior unchanged.
; Description: removes the shortcuts
; Notes: Documentation added 2025-09-13. No code changes.
;------------------------------------------------------------------------------
RemoveDesktopShortcut(name := "Wayfinder Menu") {
    ok := true
    for dir in [A_Desktop, A_DesktopCommon] {
        linkPath := dir "\" name ".lnk"
        try {
            if FileExist(linkPath)
                FileDelete(linkPath)
        } catch as _ {
            ok := false
        }
    }
    return ok
}
;------------------------------------------------------------------------------
; Function: DesktopShortcutExists
; Params: name := "Wayfinder Menu"
; Returns: (see body) — behavior unchanged.
; Description: performs its core task the shortcuts
; Notes: Documentation added 2025-09-13. No code changes.
;------------------------------------------------------------------------------
DesktopShortcutExists(name := "Wayfinder Menu") {
    return (FileExist(A_Desktop "\" name ".lnk") || FileExist(A_DesktopCommon "\" name ".lnk")) ? 1 : 0
}
; === /WF desktop shortcut helpers ===


; ============================================================================
; Wayfinder Assets (namespaced class) - AutoHotkey v2
; - Avoids global function name conflicts by using static class methods
; - Installs assets\wayfinder_icon.ico via FileInstall/copy/Base64 fallback
; ============================================================================
; === Wayfinder Assets helpers (flat functions) ===
;------------------------------------------------------------------------------
; Function: WFA_InstallAssets
; Params: installDir
; Returns: (see body) — behavior unchanged.
; Description: installs the installation – installs or copies files; manages directories
; Notes: Documentation added 2025-09-13. No code changes.
;------------------------------------------------------------------------------
WFA_InstallAssets(installDir) {
    assetsDir := installDir "\assets"
    if !DirExist(assetsDir)
        DirCreate(assetsDir)

    iconDest := assetsDir "\wayfinder_icon.ico"

    if A_IsCompiled {
        try {
            FileInstall("wayfinder_icon.ico", iconDest, 1) ; overwrite
            return
        } catch as e {
            ; fall through
        }
    }

    localIcon := A_ScriptDir "\wayfinder_icon.ico"
    if FileExist(localIcon) {
        try {
            FileCopy(localIcon, iconDest, 1)
            return
        } catch as e {
            ; fall through
        }
    }

    WFA_WriteIconFromB64(iconDest)
}

;------------------------------------------------------------------------------
; Function: WFA_SetTrayIconIfPresent
; Params: installDir
; Returns: (see body) — behavior unchanged.
; Description: performs its core task the icon – applies the tray icon
; Notes: Documentation added 2025-09-13. No code changes.
;------------------------------------------------------------------------------
WFA_SetTrayIconIfPresent(installDir) {
    icon := installDir "\assets\wayfinder_icon.ico"
    if FileExist(icon) {
        try TraySetIcon(icon)
    }
}

;------------------------------------------------------------------------------
; Function: WFA_SetGuiIconIfPresent
; Params: guiObj, installDir
; Returns: (see body) — behavior unchanged.
; Description: performs its core task the icon
; Notes: Documentation added 2025-09-13. No code changes.
;------------------------------------------------------------------------------
WFA_SetGuiIconIfPresent(guiObj, installDir) {
    if !(IsObject(guiObj))
        return
    icon := installDir "\assets\wayfinder_icon.ico"
    if FileExist(icon) {
        try guiObj.SetIcon(icon)
    }
}

;------------------------------------------------------------------------------
; Function: WFA_WriteIconFromB64
; Params: outPath
; Returns: (see body) — behavior unchanged.
; Description: saves the icon
; Notes: Documentation added 2025-09-13. No code changes.
;------------------------------------------------------------------------------
WFA_WriteIconFromB64(outPath) {
    b64 := WFA_IconB64()
    buf := WFA_B64ToBuffer(b64)
    if !(IsObject(buf)) || buf.Size = 0
        return
    f := FileOpen(outPath, "w")
    if !IsObject(f)
        return
    f.RawWrite(buf, buf.Size)
    f.Close()
}

;------------------------------------------------------------------------------
; Function: WFA_B64ToBuffer
; Params: b64
; Returns: (see body) — behavior unchanged.
; Description: Remove whitespace/newlines
; Notes: Documentation added 2025-09-13. No code changes.
;------------------------------------------------------------------------------
WFA_B64ToBuffer(b64) {
    ; Remove whitespace/newlines
    b64 := RegExReplace(b64, "\s")
    if (b64 = "")
        return Buffer(0)

    ; Calculate output length
    len := StrLen(b64)
    pad := 0
    if (len >= 2 && SubStr(b64, -1) = "==")
        pad := 2
    else if (len >= 1 && SubStr(b64, 0) = "=")
        pad := 1
    outLen := (len // 4) * 3 - pad
    if (outLen < 0)
        outLen := 0

    buf := Buffer(outLen)
    o := 0

    ; Build base64 lookup table once
    static tbl := ""
    if (tbl = "") {
        tbl := Map()
        chars := "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
        Loop Parse chars
            tbl[A_LoopField] := A_Index - 1
    }

    i := 1
    while (i <= len) {
        c1 := SubStr(b64, i, 1), i += 1
        c2 := SubStr(b64, i, 1), i += 1
        c3 := SubStr(b64, i, 1), i += 1
        c4 := SubStr(b64, i, 1), i += 1

        v1 := tbl.Has(c1) ? tbl[c1] : 0
        v2 := tbl.Has(c2) ? tbl[c2] : 0
        v3 := (c3 != "=") && tbl.Has(c3) ? tbl[c3] : 0
        v4 := (c4 != "=") && tbl.Has(c4) ? tbl[c4] : 0

        b1 := (v1 << 2) | (v2 >> 4)
        if (o < outLen) {
            NumPut("UChar", b1 & 0xFF, buf, o), o += 1
        }

        if (c3 != "=") {
            b2 := ((v2 & 0xF) << 4) | (v3 >> 2)
            if (o < outLen) {
                NumPut("UChar", b2 & 0xFF, buf, o), o += 1
            }
        }

        if (c4 != "=") {
            b3 := ((v3 & 0x3) << 6) | v4
            if (o < outLen) {
                NumPut("UChar", b3 & 0xFF, buf, o), o += 1
            }
        }
    }
    return buf
}

;------------------------------------------------------------------------------
; Function: WFA_IconB64
; Params: (none)
; Returns: (see body) — behavior unchanged.
; Description: performs its core task the icon
; Notes: Documentation added 2025-09-13. No code changes.
;------------------------------------------------------------------------------
WFA_IconB64() {
    b := ""
    b .= "AAABAAkAEBAAAAAAIAASAwAAlgAAABQUAAAAACAAWwQAAKgDAAAYGAAAAAAgAGgFAAADCAAAICAAAAAAIABDCAAAaw0AACgoAAAAACAAZAsAAK4VAAAwMAAA"
    b .= "AAAgADQPAAASIQAAQEAAAAAAIACOFwAARjAAAICAAAAAACAAzkQAANRHAAAAAAAAAAAgAO7SAACijAAAiVBORw0KGgoAAAANSUhEUgAAABAAAAAQCAYAAAAf"
    b .= "8/9hAAAC2UlEQVR4nJWTTUxcdRTFf///e8MbeWMHBpihtIgBtO2kklpFg1Hb2WAXLFoVY+pHjInFhQvj1sQHunBpgokfSV0YF8bqprsmTRxcmFjS0bbKUJ1Q"
    b .= "dQrD18gwMB/te2/edQGaolHj2d2be8/JzT0H/g6FkzZFRClAAY6Ixkmb2+W/Qf4ykIxAwv6TWQGOo3eq3bKsUCJ8GGp5/fDLLb1dTzdZZp8g4ta93Ma1wqel"
    b .= "tx88DXhbQkoAttkcrZQWaX91d3Qs/lVXPDRpWfKQ29qSaER3dd6mbz7SkQi/d+iNcxfvfvad4ygljJ4x/iBQjgMifVb/E/eefe2V1FBqT8N9po/GoUJGHq7n"
    b .= "5PE7Go2RfU3u86ceG9DtuyeQY5aTnBFAmThp462JlM/IJy/YB+4ZjO2NurOzVlO8cw/dNxXhiM1iqWYsFteNWn7Drbb1DvDki6fenHjqXZy0qRk/GghAR9vJ"
    b .= "SqCCn8sYmz58m1vn4rzL9NwmhSosbfhsKstwQYhFn9s6/WhgolRwAJqyWt1ZX1vT5898HRRzv6DbCvQmuwlH2nALeYxykYUrN7RXqSiU7mnvSEZWJ1RFA2RB"
    b .= "FL4s5+ZJRoSXThxmMG4y8+U3FGe+p9ScoDo0TEWHpbYwDw0fvWpuf8ERrcCT1aW5zpgdDD+6P7j6Y57+Lpu9iRiltQpeNM66p/ATPWIoA2rV/ApXqjiiNVPj"
    b .= "W69c+vXj4EZNX7p0LWiJ3s7B+w7y20qRUM9+6pensa//xPK5s0F9bdXHr58WgKkpvWUkx9Gj2az6PN97Pjn0QGpwX8y9fHXByP4wq+8aOc71zHfB5sKiiN1q"
    b .= "Ul4Bd+N+LkxmGB011A4LD4+3Uva+oDmWwo6imy2CehVau8EMofKZtJQXP0KraS5M5sDRO6wMSkREh068PxZYu04GGP0oUL43J7XSZyyHPyAz5v3PMA3YO1pH"
    b .= "nP9MpeKIYyK3kImof1r8HVcMMiMqAXY5AAAAAElFTkSuQmCCiVBORw0KGgoAAAANSUhEUgAAABQAAAAUCAYAAACNiR0NAAAEIklEQVR4nIWVW2xUVRSGv33O"
    b .= "mVunndLSKbUttsVSaKUUQiUBwVaDiIrRBKcvKtEYwQSNT17ig8OB6JM88IDReImYYGIn4UFJjVFCyzWaFEMr15a2o71ObzPt3GfO3j4MEJRaV7Jf1sr68++V"
    b .= "f/1LsFj4/Rq0atAKdOZyZqcEUy7ad28oQbvSxQIVAdCudFALlTEWZGUKSRuWcu2tyH9+22ZHSeEKaVkqORHuT3x3/DxtYlwToBAopRYh5vdrAsjf+VlJ0bvn"
    b .= "Pqn+ciSy5qRSTWdyr+Fnpaq+GJ4pfPvsYXix9FaTds8P7oAdMKWqfafe9fBD31c/WFUrVZJYYZkllpUrlclgGwsKWyysY/fgmR0Jhf8aOtJ/9M0DLX6/0WWa"
    b .= "WQDt9sz8QIHyFa94ZFXHW3s21T7bVJh+vDpPvb7O0KuunjEaJ3qMPZtL9E1e1CuPVmZefWNnqXNp6WuU71vayX55e6Y5QF9AO2iacm7HE+by5ubq+uaKTMzI"
    b .= "s8fsblHRXMOGDXU0Na/GXVNBXHeIwYTT1ts3k0kXV1ayacuHuikkvoB2C1AJAm3WshZ/CZWVuyOxmLo+Ko2ppCJqafx2JUHvSJybkyk6To8xGjPovjyGzZNn"
    b .= "xFNJRVnZbsf6feUE2izwaxot+3WA6aWVG3EXetJZS0Z1TUSiSabDca4Es6ScHoJTKQoqyzBsCmG3M5W2CyuVkhSUuFIVDVsBaEEzcqI1kbpWhTBUIjypfjp6"
    b .= "ilD/MKlEmoq1UZbfX0S+18ts31UiwyMI5yzDiXGy6YzCgcJurwFgVbm4o0OZyiiBxdAfQ2xpXslTT9Zjdzj44XQ/F69dY2VzA0oJ1LbnkECq9wJzgzdhVQ1k"
    b .= "kjkxXq9TGqWTCkBIa0BNjgpvsUfb+9JWGtfVMdAXZNdjdSjszI+No2oamJyThGYl2dr12O2GYD4iSMQGc7Q60Qj4JIDHNf8roeBMYYGTob6gPHzoWxxuN/l5"
    b .= "Dlx2jWyBl/i1HtwuDbdbI32jR6XiKZ35UEpO3zgLQBdSA6HwtevhwHsREZ38NBSa18JxmW1t2cAuXytTccHkwCBL6ptI4GL++DGSZ05x/cSP2WzasohMHOH3"
    b .= "r0bxtetgytwMA21S+f3asvPRjyaCN575OqAaN64pS3d/3G7rvjQk3I4Msb5e0qEpxi9eUhSOSpzFNuYiEOmLAILQZXG3OShMxASHYs7tB5+eCv55omN0Zi1Y"
    b .= "UFBkJbUCdfWXc5DnFaJxu04ypqtgdw+x2c8xtClA0Yqk6+5dvrPopize4fdEtCJTuYtfVvneJUq35xbfSqGi0xGSkWPE5z7g5PvT//aXBTwtBwrA6hfuw1u3"
    b .= "GZvxAABWeoDRwQv0fTOSE7LfoBWJ+f+GK3JD/o/I1RY02AWT/2Dbwq0TANAJXSx6Av4G7MbYkRoY3fwAAAAASUVORK5CYIKJUE5HDQoaCgAAAA1JSERSAAAA"
    b .= "GAAAABgIBgAAAOB3PfgAAAUvSURBVHicpZVrbJN1FMZ///d9e1k31nXd2qGQTTcc2TCTiyCMmxjwQlQ0KWpM/OI3Y4wavyCR0sRPRk0MmnhJxBhQWWMiwYiJ"
    b .= "9wsxiggIDkdgOCaDdWXt2nXt2/dy/FBuk2FEn+RN3pycPE+ec/7nHMW/hwI5/yv/mHlViPXo9IiulEIpKp+mIP6VQaxH/+/E8biGiJocbJ8GHTWTQiKKeFwD"
    b .= "/pZbwZRBYj06yfUOAKvfWBOe3fKgPxpaYASqIkpcsQrmmeJI9sfRX377gD1Pfa1RKd5UdbtcINajq+R6p+b+7bP01uYt9Z1tt1e3RzF84JRAaaB5wcxD6Y8U"
    b .= "6QNHPs69mnyWwPggT7bkSCTcKwvE45pKJFzpSnR7Om/Y2drVErZTg44TapB8bVSrbm5RjmninOwX//CAS1VAM7w1WmN51DkzeGpX/9bH7ov19OjJ9efcTxKI"
    b .= "xzVJbBb/rKeui3Z37Lvj7sV1s2c12T9+e8BYuKyL/mODfP/LAAG/lztva2dkuIBdKjN7bqsdaqo3Xn4+mTmw46ebtT9fOu5u2qSdd6JdakBHidnc9vpNKxbV"
    b .= "LV07x3aDDcaE6EhdIwvumsctC2axuHsObYvbMA0f1dMj9Gb9xoG+MdueFg4xv+tNRIDNFzi1C01NJFzv/Vu7ub599Vih4PQPu0Yqb1G0XEYKFgNp4WzRIeco"
    b .= "Dh4z6TuZY++vQ/SdOIuvNmAUyyWH69tXee548TYSyj3/hA0AOhoVgFVd/SB1DVIqjUnG0ii5GqYyyDoevvvmD8oTXoJic3h4hFBTE9lsAYVGURmYxZJQGxK7"
    b .= "LvoI8AWpCmfFweaVDoB4ffOxy6osmioKpIaGyY1mOXLoBN76BkLhavJFk84lMzALeZzRYQoTFhlb4VqOhm0p1x+YDyi+XWWfd6BQSgBdXIlg20yMpNSX2z5n"
    b .= "8MgAgSqDzMFPWXTXYizNJRhpYvDwSdKHD1HdEET17+eEOQQKhWkCNEBHNdI7DqKMSc+0bIlSwtGD/bS0tfDoPTfimgVcX5B3du4nXGPRvGwppeN9TFtzL6NG"
    b .= "FdM8YO35jPSR34V57QrLmkRZGcK4aICDbZ4hlyUYDsvGx1az9p6FhKNNRGt1Hl57I6fTFrkTx/C3zuaUVDExajJ4VtC7uvH7PFAyoVwagd4CSgFKKj34erMG"
    b .= "oJULP0hujGvqfZI+Pcy+vcd5b+tHnB4ZJ+x3qA0FsT0BzHwOwwBLFJpHYRWLWGXTxbGF4vg+QFi+ybjY5JW4AL5i/n2yQ5RsUb6qKnn37V2sXNPN2nXdWKJT"
    b .= "TKcJNN9A6mg/3r5eavyK+vEUZ3btwHEcjUJWSW54OwCRTpk8ybGYTjLpqO4NHxjB6Q88tG6u1dV5nUfh0DQjykuv7Wb/nr3Mf/JpnNo6+t7ags8DpUATE0d7"
    b .= "bWV4lejabj7feDfx+IVJvtjkZIdAXJMAT1iZoSXbPizPPNQ7YBmu5RnKlDl1/CSNER9jfb9SyoxgjRcp5AsQ1h1VHzYkkwUzdy3NK/xA+fJddG4fkUi4rNgw"
    b .= "B/F8gnhn4pQddE1UKKJJMa8wCxCICJGZrvL6lIyldU73/sn42Vfw+JvJ9D3DsU/NqQUmicRnaP6aLdQ0rJPa6YjXD25lSSpNR+wyTIzBeHo3E9nH+WJD/2Vc"
    b .= "UwpcKgKw/LlbqQo+hO5biK5HAcFxUtjFnymkd7Dnhc8AWBE3iPQKyaQzJefluHAKL6Kxo4bGKU4mf8u7KsRiemUzXmpWVTZwLPY/jv7UUFyprFfAX1jnVn8a"
    b .= "Ax2lAAAAAElFTkSuQmCCiVBORw0KGgoAAAANSUhEUgAAACAAAAAgCAYAAABzenr0AAAICklEQVR4nMWXbWyV5RnHf/fzct7a05dT2lLa0lIoRUgrmg2MbpQy"
    b .= "FqcyGWGn2dTFZbq4Jcv84rItC1T25mLi/KDJyHSbWwJxrbCBwTHEUIavzAhYOby1lAq0tOe0p+e05+V5uZ97H8qLpYhm6vZPnjzPh/t+rv/9z/W/7uuC/zPE"
    b .= "J9urPvgbdZ21nxI6OjRa9xl0dupCTIUVgBACOjt1WvcZdHRon0FkJYh26lfJpUFrIbQU8AElBUC0Uwf1sdT96EXRTl10tUsFUP7IfG5p/lphVWRlsKSw0fAZ"
    b .= "JQrhudn8eG48czwzGN/LW7EXSf72LACtHQYVSxRd7fK/IxDt1Olql0QerPHd/pWNFUsa7i1tWhAyImGED9QlsSVgg5OcIPFuLDV85ORfVG/fr/XYpgse10+O"
    b .= "DyfQ2mGI/Ztcc91z64qaFm4uXbKgQgTBi5S7ZhChLITMSyE0HSOEcj2UPZpSQb/P0FyN3u0vDVqvvvYrZvkStNT/jd8/5Hx8ApdOvvLJh8zqqs1Vc4sIZkbd"
    b .= "iQsjeqh6jhgLRPAtaKKorg5pW6RiMfxD/fgSF8h7KKO6WgYyGWNpcz097xzzjm9+sEQpNSkEgJgmiDEzeFQXXe1Su3XD2uJy/+blLUVy+S2NIhj+vLFvz5tE"
    b .= "7/sSPW8dp6fnbWJvHyBoarQ1lLHiu1/k3SNnwXFE883zDH+oyKuqC7iPbUxA4w++rAuxfepgTMuHqyzTodHV6ZU/sKNS+sJ/XN/+BXXvD+8QNS0LtDwaectB"
    b .= "BoIsWnETD/x0PbfeUMkdq5ey9nu3E5pTzmTewUIjXFfB3iMJrW9AGi6ej4VLnym9+6k5dEU9mG7T6QSiSwQINZq3NjB3YcTylDw/5mkj44qsC66ClAUXRm0G"
    b .= "xzxkIEQWg/NxSU6Cp+lgGAyOQaw/iQjqmuM6Lo3NkXFf4S9AqKkY1ySgBF3tksX3z1bhkvsJmCqTs/RJT2PCFUw4CltCyoa8MMlpGrYrsaTCMXRePzRKrC/J"
    b .= "e6dG2bH7FA3zK5iQ4NiuTsD0VGnFvdz4cD1d7fKDxeoKgdZuHYCqxXeqitpCpCPzEjFhQ9rySFselivJSo+TA0m2bz/GoFOI7Svgxd2nOX4mRf1NTRTX1TA0"
    b .= "PE6kopixHLhSCaTrUVnnp2JuFIDuldcgcAmhcCv+oMJ1yDoeaRtsU0OaQZSmk/dpHHpviDmNtRTMinC8dxyzIMAtqxpIjyQI+gWLbruZE31jWMrDkR7YllD+"
    b .= "gCIUbgOgIn7ZCVdc0L1SIkCY/kY8JbAt4RkBHFdy7nCMod5zjA7FeW1rNwWFZcxuKmT40EEqq2uoaZlDOgeJc0MMjgzjFPdTvrABx9CQ0gNpC5QSmOZ8QLtY"
    b .= "GQWgLhEQCKEAoTRRKhwb0ERqoI9/xU4z0DeGP+TH9Bcz+Hofs8rOcLbKjzIDZLM2WcvjyHPPEzYVlUsXo6wcw2++wnvZOGbAD2lb4DogRBHli0PEY5NXK6Au"
    b .= "v6X0lOMCktjBE3hl87j7tipml/hxbRvXqOCFV4d4Y8dBIuY48+5az7G/76EsUkRozRoGU2DoMG/5Cs7/dQuDh44hbliNsmyQErRqBbFruOBiZgrHTmLl0aWt"
    b .= "3JIa7rttFg8/fCe1DXXUN81n7dpl3HdrGZ4R5NzpESbjcWR8iIKVd3F0QJJPu6QSNj1JnZrb1yBzOZQrFa4Ljp1i+OXctW3YffHbc2NiYkzJvK3mRzTWRVcz"
    b .= "nIDGRfWcivXzsx//gTVfb+PGKh2vuIZ8ahwzHCbpCHSlQGgYho60PDJGIYWRYrBsJRwHnGwv4E1d11Oqz3CBkPZeMZkQuFJURkLsfH4X6dEkW/60k39se4Wv"
    b .= "rmvjzQPvUGRKBAKzdBaTyRQB6eCi4TouectF92mo9Cip4TgYulK5SchNdgMwcvRyMbpCYP+jEsCT8p+MnUsgXW0ya3nLVtzMy7vfoPul1/jmQ+tZ+rklVNTO"
    b .= "xRM6KpvBFy7BLa9jeOdWaiMaetBHsMhPtZHnzM5tBAr8CoUuRs86JM9um4qFN5MAQtHaYbD3Jymc3NNC2uLUwJiXy7qECn18/0ffpvmmxZhBjUhJMYdPxlHp"
    b .= "EfKpNFVtqzg35nL2mafx/XsP2oFdHHvyMc709GIpU5JJCjU5tpV3n+2fkn/TtQgA+zdJOjo0ryzyBJlEXyadMR5/aqdcvqyJcMjk6MFDJM+f5zePb2UkLSku"
    b .= "Uni+EP6wxuJv3EMiOcnJXbs51T/B+ILVUDZbOaIA3j+UIfP+RkDQdXTadTyzH4hGdbq6JKt+uUxYEweUGTYxTK+hplg3DI2BC1msTJ6gF6ekqoJQYzN2eozE"
    b .= "4cNYIoTSdLAzUFiqlKYJ4oNQvgDOH3mCI88+crnXuIiZ/UBXl7y46KBq64gKz3pBOY55+kTKAQw0T2j+ILlQLbkzg3B6D/hLobIFimYBSpHPSMYvGIwPKuzJ"
    b .= "DcR7oxjmyMUA05N+BoFLaO0w2L/Jpe2xFULX/ixCxfVoGsoXclVBRKAZAjcv8CTCF1RKCIXnKYQw8BTE+4fIJB5k38aXPjTGdQnAldZs0bfKqG3eQKDoOxRV"
    b .= "hjF8IMTUA6A88BQ4OUgPZ8mMbmHo2KOceH5w6iA/d8ETV7djH00AruQEwA331FFSv5ZgwSoM30KEVopCgTeOa5/CznWTGt1Bz+9Oz9j7yTA1mMwgX9lSQOX0"
    b .= "wWQq8Kc5mExDh0Yr2jWHjWinzshRMVVkrvj8UyZw3b3/g+H0M8B/APsDvhgRnYAMAAAAAElFTkSuQmCCiVBORw0KGgoAAAANSUhEUgAAACgAAAAoCAYAAACM"
    b .= "/rhtAAALK0lEQVR4nO2YeXBd1X3HP+fe+3Y9PUnP0hOWJS/yKhsvmLg2ppbMYmKggZB5Tia0U3emSYxJYZLOpM209CEgLZlO02GyQCCdLA3MICVT2umEYMAL"
    b .= "xDhBeGyw5X2TZa3W8vTW++4995z+8WxiYwlD6kn+yfevd+688zuf+zvnd+7v94M/6v8ncW1t6UvN6g/57+9FgmSHSesOi5Q2yg8ueeOUNmjdYZHsMLm2jria"
    b .= "tKA1ZV0BBBYkK+D2CHAl8O8I+vEmJDtMOjd5AtD8ZZC1f7KemvBtvmj4hkBFsNH0+yIoraXjZkr54lk5UexiLLONXz/8KwGevsTGtQdMdpiic5OnW7ZWkFj6"
    b .= "QHBG3RdqF8yaV9XcRKA6ihHwgVk2p6VG2Q7FkQnGj59i9MS5A87Q6Pc5uec/6PmxTbLDpKVb096uucpZ/SiAgmSHQecmjzXfvDvQPP/fZq5bNb+mZTqeD1Uo"
    b .= "oVwXoRUCXbYnBNow0P4wOujHIIMx2HWYvq4DBy3D+Vv3xb/Ypj6iX64GKEh2GKJzk2fc+6PH4i2LHqlfMZuxwX5ZzNlGoGmWUTkjgWmCKoFyPTAMrKBAWJAd"
    b .= "SJM9ehRfrFIlli5Qun/cOvCTn8HgmZeMqkhEKfsBdnzjJKQMaJ+U+cMBW1MWu9old33/af+0xJZ4zPGsXFqEpG0UcwWiiTi9BYHZvIBYy2LCddVoFyZOHCe7"
    b .= "by+17gRGMY9ddHBicVBKza4JGGs3rObtd86w++nnN+iB/3xNJDuNqc6lNSVc+TBL0Zp6wtT2lkUVo+4Ny+ZaazdsFIe7B3h37yG+8NA97N99hHff7ubgS/sZ"
    b .= "iFRjuiVmBhWfWruYtXeu5OWXurDQ3HzbUtIjttE4t05HKnEOHOy1qK69zRwQrzKcmtJRkwNeiDTzvmfvUJmJf9j6xfVyRev1lqcQPh/k8kVKtoOtYNbKhcxf"
    b .= "vZDPlBye+5cXmLNyHnfd/6fki6D9UCjYWIagoq6SPFHe2n9eLF8SD8hSXtHQ/LXg9T/aWXhx88tTRbcxCZ6gs1uz+ishz4p8l0hER+vrxHgRMTLmki9pJAJP"
    b .= "Q9GDdEYyNOIiA35iDQlCdXHSRc3IqEOupJFa4HjgeIrd+/r4zeERjICB50qYPkPbhv8ZWrZW0NKtQV/hySsBW3eY0K6MiobNNC1oJmB5E5miWfCgoAxyUmBL"
    b .= "8BRkXSh4goJnkC5qiiVJoeSRd8ERJgQESgg8BDpkcLo/S+OMavIeSCkNwkGPxoVNXDf7AdrbFa2PmlcH3NXmQdLUFVUPUhPXSClsJchLKEjISbA9kLr8O+8J"
    b .= "pGmi/AJPKwoliWsKRrMO//WLs3QfG+XQqXGefa6bfEkyvTHO+Sx4WoCUBjU1mmjsQVYnQ+x61OMDgXs5YDJpgtCsW3KDrq5djGWA55q2V4YrSMi7YEuF62ny"
    b .= "LhRczc7dp3ix4xBOpI7o9DqOnMzw8/89QNETrNy4liVtN3LqbJrr6mNYQR+ZErhKg+caWKYm3jAT/7I2EJpkhzE14PBWAWAEKtqI1YHWHlpRlJq8o8mXPHIu"
    b .= "lJSBq8A1NN1Hh+gbzjF9Tj3Z4DS63hvn9VePs3zVXD7R2sjg0WNMnO1h4+fXcvjYIKMZF1uBVAo8D5RSxOKaYOiOMkPth3iQnQAoy1qB3w+uBKWwXYWtBYT9"
    b .= "KMAt5PAcm5IW9PTlaJydoHFBDdXOAPXTLG799Epi8RjpPLgKCrZE+cAXieLgo+gqPAUohXZdgT8g8PmXA9DWdtmFffk104ZiFwjTatIIcByhpUQEIzi5PKdf"
    b .= "38lo/yjjaQetJP+TehYVjtJw82fJ2jB8to+6UBRHgbZMJgbH6dt/AHd8lOFDR0gXNNn5UUJLZiClB54BUpY9ZpoNgEm7uHgO9ZWA7Y8pAC1EJUpByRGmz8fw"
    b .= "wX2c7j7DuIojdZhwIIynNFnto6JY4s2nvsuaBzfjj1QgpYcZgrO7D3Kko5Nl61dROf9OlKdw+8+w9+lnaL73UwQqItCfB+mVtxoiJP48yNBP81N78IKEVkpL"
    b .= "FwwTZRd5b3sX3uw11BdOccuN0wkHLXyWxckzQ7xxUjISmsOeZ54nUhXGmNVMujfNwRdeYMNXtjB8XROHRst2441zuW3Fjbzx7WcpZjKI+PXguOBJ0BoYuoLl"
    b .= "8jOY+qfyWMoJPA8cWxumiZq1iubSYZ74+3v43F/fzemeUYxQJe2P3c/f/NkcArk+MsEmTm3fSai6miO/eI2l629iqL6JwyccnKKHW/Q43etwiCpWbfo0I6d7"
    b .= "y2mPlCAlQsocQ6/aHw6488JYlk6jNJzv0Ua0Fn+6hy9vuZdYQ4KhAYfNWzaxYtUi/vnJ/ybWMJPNd8yjkCvAtJnYmQzO+CiReYvpPa8JBQxAoBCEAibnxzQy"
    b .= "MZPqhgS6WERorXFdkM45wCOVMrgkR5zsU4co5buwCxjFNK4ULJsVpWluI+kRh2iln/17u3nkoX/nrd3v0jQrweKlC6kRGXRlAs+TaCgHiirvnNIarTXqwti9"
    b .= "GKfla0ZjF7SWpX2XOWlSwDYUgCpOvEZ6wMOTJkrp6soQ3/vXHzJ45ixvv3WQ7a/sAaHZ+vD9dL93nDde2cGMuhhKguEPIaJVZE4eJRYVFG2JVhqtNKWSSzgs"
    b .= "cIf6GO8bAJ+J9qRBdlTg5l4FoG6xnhqwvV2RShm889RR7OyvcRzwPFUsOtx6dyvRqhg/+F4HZ0/0ceudN7F4WTPV02qZt2QR4xM50B6uXaL2pja6f7mN+MQI"
    b .= "NbVBXExcLEKxIE0Bl0M/76Rmei14SuFJwcRgL2dO7gIEnZvU1ICXuljLb2k7L1AlfeDEEAtb5rB7937i0RBf/vpf8cn7bieddmlelMAXCNI7kEXY45QKRSpn"
    b .= "JwitXM/uxx8jvHcHDc4gDaV+4sf2sP/JdvpODyM9BWhFLiMoTjzDuc4irSmTD9QokyeKqZRB+6Oadak3DUOsVeGEt3F5hfnJ+26ncW4921/6FdPq61l+81xG"
    b .= "zozyePsP6HETcGQbix/6R6LzF6C0yfHfvMv4tk78hkRUTqMkTbCz4JQAU2Eog3DtYU50rebET7OTFfxTZ9QITehbX1KZwb2GOWa9vM/TRftlcec9a8iNjxAM"
    b .= "mLzz+hg//slOet06Kv1pIsuWojHwx0ycgSz1kRI5HzglBdWNUDsTEYyi9/wMpHYRPj+9e9/kxPMZkveYdHJFwjp1TXIxw73lic3YuR8Ky5LaHzehJBLxMK70"
    b .= "GEt7UFGJ6DtI1bQIvmiMyOz5KLfAcNfbFDMliDeUV0kPgnKguh6CUcW5IwZNN0B+DPoPbuRY5y9JJk06Oy+D/GhF0y2Pfw2lvmmUJrSywgrhMxEgtAN2Fh1r"
    b .= "ANeBdD8IBWYEameW4QLh8jJOEfJpxXg/uLYhcue/rbVaR6hqLtn+9XQ/3zVZdXf1uvh9yG98CV/wOyhpCc+RaG1of9igajpEqhFagZ1Dey4iVIE2A+X5WoEw"
    b .= "FKapcB2LkR7Ij32dHY88SdNd1ahimHPb+6Za/qN1Fi5u95qv3kRF/Xeomr6CUAxMSyGEQiuB1pe0YvTFjoEGDJRnUMjA2NmjZIcfpuupV95/8d9yTNph+Fit"
    b .= "jwtVl481f/dFwrGthKpbiFSDLwji4o11YR2lQJagkIbC2HGcwnOMHn2aQ525S2wJSImpivaPBwgXrp/3jfn4xFfXCX9wA5Z/pTasRgwjWubTGTz3nPCcfYZn"
    b .= "v+b1791Fz65yIjBJIFxriQuttA/KIHF7hMRv22+X6ffSfvvg3GTSYLhF0Ia6xLNlpVIGOzGoW6wvfL5+p47rNW4BX6Y/eAv4jwL4P9S8gkUc6ImGAAAAAElF"
    b .= "TkSuQmCCiVBORw0KGgoAAAANSUhEUgAAADAAAAAwCAYAAABXAvmHAAAO+0lEQVR4nO2ZeZAd1XXGf7e73zrvzaqZ0WjfhSRg0II2FEtsFhjbmEVyeSkveEsR"
    b .= "gss4qUoZKk8TtjiY2BYxRXACdhzjWBOvQAykEFKE0chYlkZCWJI10kizaPb1Tffr7rvkj54hwGiEhOzKP5yqrpnqfvfe7zv33HPP/S68Z+/ZBZn40/Zt3jyM"
    b .= "OctvL2SQP5LlchY7NlgA7NigEOKtgHPGYscOC3bATjTU6T/a2Bdkm7bZ5IwFkTfGHpZ/MUb1V4uo+WIasN/ybazdpm32hQ7/7mcgl7Oo22IEkafN+741n3h6"
    b .= "A4nEGpLOIjsRq7ZsKwkYFcoR7Qcd+Oo1guBldH6n2P7VtqihEWzZIqh7dzPy7ghs2mZTv1kJwGx8/EYSqS8lK4qvqpgzI1E6dRKp0gxOKg6OjTAGHSoC18fr"
    b .= "yzPQ2klfc+tQ0J9/Hhn8s3ju8y+a/+tTk8udF5nzJGBE1EgYc+3WK4iX3l8ye9r6aUvnUjx9Ejqblr6BUCKUQhiNEICwMbaNiTsYRyEYytuDzV207DuC2971"
    b .= "HOHgPbzw5b3nh+W8CeQsqNMCMNd85954zZS7F167RpQsrFauA4UCVjCCQEosC4RlvYk3GK3BsrFSAsvBpFPoeB7Rufeo1fK7wyG+uyXob3+M7s5q9v3DYc4x"
    b .= "a50jgQh85frbMz3la56qunjJh2avmKbbWlpNx6sHbDvmkFm0iPLFi4mXJNESlA9GKRACO27hJEHmQ3oOHmTk9UOIdJZsbS3TLpqhera/Yje/0ICwRjpTxaWV"
    b .= "7kD/nez6u0dZn7PZWSfPhsx5Z/BGYDCVmyszvSrzq0Rp8Tpr8Gh48Lv/7cyZnLVSOkS7iuI/DHP4xefRU2ZQUltL6YIFOJk4aPDaO+j5zauEh19nwdQsBT/E"
    b .= "623F6jnJwfoRu6YsbT70gQVm3fuXV+9uaObnW5+aZoNR5+DadyIg2FRvITbr7ivv3QbuuhLTEV46Y27s8htvYfn6uTyx9XmMgc99eSOv7TlF4+6D7Pv1CzT/"
    b .= "6hlSCxciBwZJdLWzqnY2K79yM8s2zOd7jzxP3Bbc8ulraDrYxuTZU0Qqa4tUGrm7ockmlVkpjRFic70hipIJw+nsBDZts6jfrMR137o3LtT1n/7E2rD2isti"
    b .= "2fIkhQLkXUOh4GNM9H/V3Bl8+JIZbPzkDbQfO86/PryN+ZfM5ZbcnaTLMvg+jLgGz/ORtsA4FlULphOG0H/ao6o66eiwoCidfFX81ifv5Se33TOW8SaCaE30"
    b .= "Yaxh7KZHlplk2dfSSeTF71vpyESS7l7F8IhEGoExYBCECPKupKdPMVTQzFkxh6mLZjPrskUkKzL09EiG85IQgRFRm4KEIND84Nnfs2t/B05SIENpkY4rXVR2"
    b .= "N+vvW039ZnW2DW9iAos3GQBpkt9gynRLY0TvgCvc0BBg4WuBq0AaUMbgSfCNIDAWvoK+IYNf8MnnC+QLhpDo/UhokBoCZfCkYbBgONk5wsL5VQwVQCslyGYw"
    b .= "0+dCuuTbkLNYfGjCEDozgU3bbOqEdq586H2UVF1JeZkyStuBEXgqAu5KGJEgdQQoL6N3roR8aHAlaGERCgtXCUakQTsOIi7QCEJtiGUFx9uGCKXGSSUYCkAZ"
    b .= "IJQ25WWKiikruTZzA3V1eqJZOOsaUKnk7VRNMzgxY1SIpwRKRulBa3AkhBqEAG8UfDwucBI2JCHwA1wvxJUGY9scPNzJkRP9tBztRguLf/luIyfbhlmzbgHG"
    b .= "tskHUX9oBU4MKqcYetvvBJ4ei4hzIGAE9UKx+ivlJpHaKDJpQViwjTH4CpSKCBgN9ugMCBGBD7Ho6XbZ/+pxiicVMWn+fCbNmIy0BC9sP8rJU31cvHQmCz/1"
    b .= "YcJQsv/VZiwL5syrYtBTFCVsQm2izsPQIpOGVGY9a++eS51oiuqvt5YZ40NoU70FYKerV5GdVIrjKKQUGI2nIk8XJHihwQ00odRIZXBDQ76geO6F1xCpJAPD"
    b .= "kia3lMYmjx8+sZeW9gFuuPlyLl1ZQ/uh39Nx6BA3fX41Jp5gX+NpiNm4YeQQtAYpBU5MUVoVs1LFVwOwYzze8TPQVRmdPiz7coqKDWBQCmMMvgQZGozUCNsh"
    b .= "mQQRT2AQkBJ0Nbn4gWLZ2nlYMTj2ygGGfM3MRVOZMauKQMPgsKK7rQMhbHwBVZPL6OgYYN5FkzFKoDTRDKjRzFmUxdj2WuDxM4XQGRbxjiiQbHsRsbhARnFj"
    b .= "jCYIFcoS2Bkbf6if1j0H6Ws6ylBLM11HWjjQeIoZ86fhuooR33BidwNZu8C82skUwihlOlmbRCZN6Ln0tfTS1z3ApKlVKFvgBwY1OgNGKZBKEIthLGtBBG3L"
    b .= "uP1g/AxsQLMTENYUhIBQCpTCKIWVzjLS1cWRX/6SrrZ+glgpIjUZEUieeeg/UP4wF312EyI5HSMMWDaeF5IfMSgDibTDgfqXOL7j19goXrqvib4+Fw5Pp+SW"
    b .= "D1FVOxMpdbTIlIrCCECIKthkI4TibTvzeAJbthjq6gBThDFRR6HETiRo3b2Txme3I2atQk5bgB7qwQpdtBXHmbOCbDrBzu/9nLm1B1j2pU9gtMFgMAIsS7Hz"
    b .= "4Ueht5vrP38L6ZnzUMLBKQzS/D+v8NL9X2fVHV8gWVwEoQSlo0drQKRZXpZgL+47z8CYaa1RCiMl2DZeTw+//cWLpNfcgne4gSUlLpctnUN5xTQ81+O1g6/T"
    b .= "0Jgne8XNHN39Xzjf/wnxdBIpFbG0YNd3fkDMG+aGf8xxYMCiawC0gUSsiEUfvZWbay/hF1ufpHJyOSQSEIaR85QCo89jI9syVmKrYZSMPBAGaMuhaPVNFPY+"
    b .= "y21XT+fvH/0Kyzes46UdjZRPnUndI39B3V03EO76IdmV13OssYmO3+whUVpB1+Eeuhv3c81dd/Byu8WJ9hAlFUZpPE/x8qGAkfkLWXfTRpr3NCJiTuQ4rUAq"
    b .= "hFEue/v9cyOwY0v0Tqk2Ah+EY2h9nfSCyxk4/Ds+cd0SbrztA/T1GYSBNeuWU1ldRtupAiaW4K4v30r+N0+TXLKBke5+nFSSln2NzF4yj/6iLN0DklTCxiAw"
    b .= "gBCCVMLmUIuhatkKUtXlGN+PHKeNQQYgZSfUK3I5i7dVphPWQkKGB/E98F2skT78WAlzEv3c8PEb6e+P0mn1tApu/Ng6+nv6+eoX7ufA/mNc8+FlrL2ojOG+"
    b .= "fuwps1GBT2FoiHRFBQOBwcKgNVERaCKMAH4IhViaTHEGghChFWhtCHxQ8kjk3PF4xxOoWmIALDmyG28Q8v2WHU8g88NcctFUZOgx1N1HIiU4faqDv/rSN9ly"
    b .= "57dIZou4+aMbee1AK5deMhcz3I1VUoWSEjuRxB3KYxPleWPMm56IiBCgg4CCV4jyjNagJLhDCOXvnsjR4wnUb9YAsrXjt3iDLQSuZYSjUQFFRSm2Pvg9Xnr2"
    b .= "JRJxwcMPPMHK1bXULJjCp277CHk34PFv/piYY5EQGmPFkUFIybxFtB05SkYZHFuMpsoIOAa8QsikYsHwiSaGWzsQMRsDhrBgM9wdaLwXgVFB7J0IgGF9zuHk"
    b .= "9wsiLPyMggsq0Ojo8PLBW69h7dWref7pPTQ3NrFr517WXHEptSsuQmnDlR9Yi1SGIJCgJaHrUbpoFh5xmn5Wz+JZDlpYeL6k4Es8X1FWlmSK5fG7//wpk+ZN"
    b .= "BxmCsDSeiwhGXmbXwyei+B8vt5x5DWyImJpg5DHcQanzfRZOzBz+QzsXr5hPPJ3liUd/xMKlC/jIR69j82duxi0YHCfONR9Zw6mWTqSJoYe60Ag0MHvzZzn4"
    b .= "9PO0/dsPWJjOM7MqwdTKBPOq49T0HaPhoW/Q03KaRCYVKRihD4Ndwkj/n4Azxj+cTZUYE6/e/9CTJt/7Gat6ttQDvc7dd2xEpItoPtLMxpuupLO1i2xZBbF4"
    b .= "nHSxzemmdu75m614s9aiG37M4tv/mpJLLwMNxxv20vnTp0hnBGXTpxKLO7i9vfSc7kXnhxGzl2HaDkO2TDF7lc2p/fupfG0FixebicSuiU9k9YcMGGE8/2vE"
    b .= "U/2m5aAlJs/TWx+pJ6Z8PnnHRgqB4EeP/Tt93d1MmmLTdbKNb9+7lZGa5ZiWfcScKJEYrZG+Yd765Uy/awtuuoq24x00h9V0lS9FX/05xJI1mJYDiJmXGvJ9"
    b .= "gqaGAons56ivV7z++oSOPrsuNHagvnLLx5DqKRHmQzNrtWO1NYqrLp/O8tVL6TjVQkVNDadbWnn2uX0MVS9D9J5g1vwKZKhILVhKzdUrKbQNkz/SSM/eBrqP"
    b .= "HsM4MZg0FSqmYbLVUFYDe5+B7lZFzWJDxxHJQNuNHPvJC2O61PkTAFifc9hZJ8VV9z1sgsJdotAXmunLYowUIBggXRTD9SWYDFRWYXUfRZ86RPXyy/F6eiiv"
    b .= "XQ46oHNPA95AHtLlEXCjYaAD3H5AQ2kVJLOKtqM2lXOhbJqmeU+e/qMzOblzgAnklXNR5sQb8srV9z9hsD9L7/HQSmcdUzRJGBEDC2x/CD3QgUmWQEkN9LRC"
    b .= "MBxVliIB5TVQPgVRVI6JJaKhpQ/eMLj9hsEuCSImCgM/M95AJZUL1zHYup+Otis4/bQ30SXJuWqjYkw1Flfdt9Wkyv4Stxe8QYWWNghIZKCkGoonQzyFCAsY"
    b .= "dwBUiEhlMYkMOIlRP45uAMIG21G4gxZDPUKM9PzIbL/n48z9eDGJ2PX4Hds59lx3JCqLMxZ056NOv0HC+rOv/blOlX6DTFUR8aTGjhmEsHBiAvFm8cBEPhsD"
    b .= "PVo2IITBsjRKgTdk09uiLH/wb/XLDz5wtng/k02chcabGZM39K4HHqO/fZXoO/kMg50WYWCDEBihMFpijBotx83oX40xCiEiTUP6gny/TfcJW3T+YSfDnev0"
    b .= "yw8+MLpZRZTX5xzOwcEXdMEBYK+661odL7rdOMlrKSovIpkBJw6WzRvrzowe1FUAfh7c/gIy2E7oPc4rX//F2/s8H7uAS76cRQ7e2GCW3j7TSmQ2GNu5Asta"
    b .= "hOVUG0RR9Fs9IrTuRJvfCx026MDdyd5HmqJvRpB791dMF26bNtmjdfrbzabmg2lqPpjmTKGay1n/v5d84yxnsX4U6Ab0OI/mctYb9cwf8Zr1T3zR/Rb7k1x0"
    b .= "v2fv2QXa/wJUsKpInjg+ygAAAABJRU5ErkJggolQTkcNChoKAAAADUlIRFIAAABAAAAAQAgGAAAAqmlx3gAAF1VJREFUeJztm3d0XdWd7z97n9uLerEsS7IF"
    b .= "Nu402xgckDHdoeYhB/IIYZKBeTOZTEiGNwkTElnM4wFJgEwBJo2MCdWCQEIx1dg0A3IB23LDgLtllXvVbjll7z1/nCsZyLjQZrJW+K1119HVOXfv/fv++m/v"
    b .= "A5/T5/Q5fU5/xiT+hOY2fwqL+IyoRdI8RdBVKajqNrR9Wf0Rv8YIFrTJ/c80axCfOSiBz25oI2haaDF3oaZVaNr2oy2A/9XcEtrJgAVwVtdq95+E8AwoeB80"
    b .= "zYstANoWaD4jDfkMNKDA+PJWb3iCkgtur0sTnoUJzkSbKUhRhxAlIAIIaTDKRpte0DsQrLOkeq0m2L9yd9vfpz4AxmcAxKcLgL9IBVDafFNx2hv9JbS4FGmd"
    b .= "aBUVJxLlxSRLYsSKwoSiIWTAAgOe45LPOGQG8mT6smRSfZihwW6MfsEKqPvHZR9csvWpp+wPz/Fp0KcEgBG0IGgVuviL3y/tD0/+JjpwlSwqqauqL6d6bDnF"
    b .= "Y8pVsChhvEBAKIPwDOjCAqQAS2AsDZbrGDvVL9O7U3Lfe7307u6BzNBGaak7Ru957Ne7XmvL0WIkrZhPw0d8cgDeJxH5pV9doXVsoVVS1tAwoYLa6fXKqqgk"
    b .= "o5FZB+G4oLUBY/ZP/L4/BCAtQSgI0SAmoj1td3axa+1Oa/fWbsgNbAyR+ZHzyFUPAdDUEmB5q0dLi6S1VX+c5X8yAAoLiJ31jzXZ2MQ7CSQvGD2hiiNPnuox"
    b .= "qshKDSFyQwa0QloCKeWhJzQGpTVGWMiwIBqCBGh352699dXNgdTOXjD5+zD9fycf/VYvAvQn0IOPD0DTCwGWn+oFzvnxHC806r5geXX9MadN9oqnjpG7tvXJ"
    b .= "9NZ3idfWEqutxghQDmhX+9IXAsSHpja+QciQxAqDybhkdmxHxBKEa0YRjUGpQHev3GQ2t2+z3O73NpmuXa8Qip2IdJewvPX/QouAj6YJHw+AguStM396oSoa"
    b .= "c3/F2NGRaXOP8np6egIdT7+Cfvcd3zyFQFSPouL4YymZMpVQRfkIGMbd79CFZWGFwRJgd3bS/UY76ZVrIDMIwRCyupryWbOIVlVgNq9n54vtCmlZ446qpygZ"
    b .= "Y+2aLSYqMqOzy3/aCUZ8FN/w0QEYZv6cf7nQJKsejkaErKqSakfHVkvt62bq9HHMPOUYHnhgKXObjkbls7z+4jr684pAQz0Vxx1L0aTJBMtK0MZ3gOQdBjZ1"
    b .= "0PnKa7jvvEdVWZx5557A6re24QzlaKgr5/VXN2K7HjXVpcyYM5XpMybp6TPHq9df3Wjdct2vMhMmJBu33L+wt8DWYQPw0RKh5maLtlYv8IVr53hGP8iet0XG"
    b .= "GdSDPUnr7DlTOfG0y2iYOAbPhvvuXsL4aUdy6hencN4757H5zc28sWw16x9/jM5H/0DoiEYqjz+GXFc3qRXtBO0s044+gpOv/d9MPG4iNQ1hNl/9H1SUxPj7"
    b .= "H1/Oxrd6yQ9lqW2sJRSTuC4yb5CZTF5jhaPbewLTQSz1nTKHHSY/AgAtksmY+LwbqrPQFrLToaOPHaNOPPVca9JxE0mURrBtyOTAyWRACOy8TV+/JhBPMPPM"
    b .= "45l1xvH07u2jo72D119YQ8cDbZSVJfjSuTOYOW8mNeN8f5EZMvSlNUopHAx9/YbiqnLKastxHMAGO+8hkwGEFCBEwI1V/ZZ5NxzH4uYuRIs8XF8gD5v/5imC"
    b .= "1lZtl476pSFSM+O4Ru87N/6lNfWUY1DBCOk+RS6nfKsWEozxr0LieYqBAUXfoCZSVsKJ58/hH372t1SNqeCML5/JJd89l+LR1QwMaQYHFEprkBKDwBQcZt5W"
    b .= "5POavOPRvm4fOdegBWhtJMpWxEpHi3j5XQhhaJ5y2KZ9eAAUYr0869YFOl55HnbGk+FwIJ0zpPs8XM+ghMRD4hrwChboGXANuEagkGgEeVuT7tMMZA0IsF1F"
    b .= "Oq3J5Tw0wh/HCBztu0hjwNH+ODIoaXtmK/c+tQXHU7gGlDIQDFmUl3gmXjlfnn3r12hboEbqiE8BAMHiZs3s70RNKHEzyaShuEh6jodrBJ6QOBocJQpXcLQA"
    b .= "DJ425BU4yuDown0jCkAJP+YbM/Ld0f5vHQW2Am38MWwFrhYM5WHD9j7OmXsksaIIWcfPJvFcGFUrSSa0DsVv5gvfL/WrSXNITTg0AE0tFkIYWTbuL0yiYiyj"
    b .= "RimkJbXW2MpnOK8FeQV5BbnCFWPwNIX/i5GrXbg/LGFPC/IabO0znXcNOc9gGzAIPG3IKXAoAOR4GCHJuv7znhFgFAYkNaM18fJqWVT7LRCGpoWH1IJDO8Hl"
    b .= "CxXH7w0aK/htknFDskji2ij2L9pH0UAhrCnl24BrfGZtPRxvDcYYtAFh+batjD+GrQRoCIcFASxytsZTftrsGhABwRPPbMbzNGPGlDKQN0RiAnc4DfRcSJZK"
    b .= "knGjB+Q3mdXyM5a3DuBPfcCweHAAmhdbtAllVd56qooUTaC0VGOQaIUuqKajhwEQhSwPlJ/w4RUAcgo5j5CCcFggAU9ALpvH9hR5Zch7hmhMsuntHt5o3073"
    b .= "gEt2expPaW69s53AUJohE+HC+ZMJxkLk8goRsfD0fvDRRlJeqejrq5LKuVjDXTS1jJTmH08DAC0Dl5AoNiSLNZ4nwbdPW/vMiWGYDUgFatgECnZtewYrBK7t"
    b .= "8dabe3Fsj6OmjmLi8ZOJJePktcCKWix78V1effUdJk4ZzUnTGig7czyu0rz7borVz7/NtJOn03BkBYNDBguxH1w9jLgLsSTEE8YMyq8CdzF3oWZ56wF5OxgA"
    b .= "wvemLSGy1qlEowIhZYE7lDEjzkqa/VIQgOcBaFwNeQ9sLTA5j8cfWUnfoEM0GuDl9u1MmTiNeH0Ve3dn2Lh2Nyvb3+OCi2dQ31iOlrBj5UZyAwM0zT+B0WOr"
    b .= "eOzhlYwdX0ttfSn5vAIlUdr4c2vtq55EEosKIwInMO8fa2kVu+HAecGBAWhpEbS2mmDaOsqNBxuIhA1KSaQErVHa+Mx5YFkFEzMgMAXbxY8CHhhLsnVLFz19"
    b .= "OS69/GRC0QA73+th7Vu72PzYOoynCAUlZ55/LJV15fSkPeIlFquefA6tof7kWVTWlFJeU8LmLZ3UNJTiKJAa/JJCg1b+VRlBLKGIJqKWVzJbwcM0IVnORwRg"
    b .= "GRLQSkSOJpwQhKIeSgWwLDAGbQyu9u3cX4M/vpQWWEEQoIWFrSAoobt7kERRDBkKMJiB6voKJu3YSHRKI6HSUuLxGFZQkskakBJPQyASAQ2uArQhmYwwMJDF"
    b .= "LXh/V/lCxxi/JjZ+6U0oagjH0ENyJvDwQbT8YGFwri9UaU0kGAZhgedilAaj0fjMO57GNQIrbhGM+89kUz0YpfHyOUJh6NyXY3PHHsbUleNpg9IG1zOseOhJ"
    b .= "ura+Q3FNAseDXN6PEK6rIeD3D6QliCQEVkgwkFUUV5Tiav8ZV4MyHzIBpcCyIBAErScBUDXl40SBZf7F6AasQjhVBQ+nNWiN6xmsaADheex48XW2v/Y6qZ17"
    b .= "ydkerqtYcfe9bHrqCXqcYhpPPonjmo4k0w9GGzSCcCyK0gbb9kERUmAQhJIBMnu6GeruIbVrH3/43k9wlSTVb5hw0VyEbESGg3iuQQ9rgCqYgdYgjcCSgBgD"
    b .= "wOJmfaC698AA7PeelUgJRgt/EuNrgBEE44IdL6xk3eLFpPoVkQkziM+eS2miCCkF2rHJde7A2rqKPY/dy5uDOznqootQoSBKGbRSmELCozRYAYElPdbe9zvW"
    b .= "P/Y8yfJiJkwbRyQSxfNcok4nr93+72x9so5ZX7+MsmlHoIZjri6szReOz66ghKamAEJ4HCAfOHQY1CZUiLEFNVOgDYGgxYbFS1h194PEv/AlaqacQGbvdlKb"
    b .= "12D6unxpRIuIj51I5Tlfx+7tZO1Ti9izroOTrv42kaoyjPaLJ6XBWAKhcrz4k39j34YtnH1lM5PmnoQbS2ADAQERZeh7522e/eVinrz2es66/nuEk/H9kh8G"
    b .= "QRUSD0MIuyoIfJI8wBiMGpnEeB7Eomx7YxW2gopLrwXPZu/9P6U6aTjpuKM4cuIshLTYt3svb61+mc2vPEpy9jnUfeN69rT9M8tuuJEzb2jBCobQWuPXM5L2"
    b .= "OxbRvXkrX7/tBwSOGMtL2yG1U6MKTdRoUDKhZgKX3foDHrv55zz7kzuZee5cRCjkr0sV1okEbTAY2Bs7aHPkwE5wQ1shezUZ37log1KFMldg53JUnP+3ON07"
    b .= "ST9yG1dcegr/sugGrvqHK7G1JJZIcPoFZ3Hbf1zP96+7guDap+h8chGjF3yHAdui/ee/whIGrTSBKHSuWsOOZS9zwTV/BePGsmSdS9eQn2cHLIllCfLK0L7d"
    b .= "45VdMP+7V1JZW8mqR59FBIN+8jGiBb6vEoY8s7LuxwOgq6PgNkwPyi2kd4BjQ3oviRPOw80MkV12D9fd+F2+fNV5YIVJpzO88coa7vr5w+za2U02D6ddOItb"
    b .= "F91I2cBWupc9QvX5f8329VtIb9uFFQ6Dhs3PPU/15PHUzz6OV95WCMsiaImCJpth3ImFJFt7PLbZFqdcPB/P1Rjj+yU/H9B+7115gErT1qYw5oD1wCGrQYF6"
    b .= "D9cBz/bje+fbSCkJjTuW/md/yxV//RVmz5tGd5eH1oZgIMBfXNnMNT+4ivrG0USj8Lu7l9O5ex8/vOX7uOuX4mYzxCefiMllEVaQ/BD0btvBhFnH0OnAQN5g"
    b .= "iUKGi690wx9tIBiQbO2G8vETiJYXYVwPYfY7aJQyeC4YvQuABW0H5PPQALhqPW4OHFtggD1bCI87hoHtm6mrCnPGBafR06OwAhKjwQqGqJtYxzGzx5Hp66Pl"
    b .= "2//KPYseJ1lcwriJNcw760RS7c8SbTzGr5+EwMlpjGMTr6ig334f0+9nHkYqSYAh26AjCRLFyQ+pv/GF5TqA2fhBbf5jOrATLKSOAZFdo/NDjnHtEG7ekO0T"
    b .= "VuVYcptWMefUGZRUWqR6/J94riEaE6T29vLLe5fw3Atr8Lr7+VbLNxg3oRLPwLz583j2pTswgSgkStCe5+u2MbiuImR8Rk1B9f+Y/HsAntIoz69NRmwfwM4L"
    b .= "3BzSc9sVHDQROogGtGowwl5+83a03YHjgGtrjMIEI5DvZ3TdaFa9tJENr62kZ08XyRJBx+qNfO+bP+a5pavwbMWEEyZy+vxZdLy5g9/f+RCWUZSXRLAzGUSi"
    b .= "FO04iIggmEiwb9t24iG/qW0KYjcf+oCv4Ykw2P1pBlNpCFiYYRPAGHKDFvnBbFj3vw7gd4c+MgBQ6KgYtHocJw9OziBEIflQhCIR7r/3GX5z54N4nkK7httu"
    b .= "/A1z5s3kN3dfD06WS74yn2jSYsuW7ax4dS3RRIxIKIBnO4hACK1cCEPFlMm8s6KdsO1RGpPkXT0s8A8wrzUoT9FQIXh35Wrc3n6/M2zwUx2tNXbOCOO9ln3p"
    b .= "Z3tpaZEH2yc4OABzC2aQ61tMJqXJDVp+WuACgtzgEJdcdjYXfuV8yiqKefKRF+nr6mdtx3vctPDfOeXM2RwzazKpXkPjEXVMP24SQ4MZ8nnHz61cG4PAcaB6"
    b .= "zmnkuntZ++hjTK63iEpDNu/hKu07daVxXEXedjlydBjZ3cOaR56kpKEaSxSKICEhN2TIZ4XQ3n3AcFF3QDo4AK2tmpYW6a64Zb1ws8txXR/+TB9ESti1Yw9T"
    b .= "Zx7FKeeejFKG++95AoQk1dnN1GMn8H+u/iqZvMFxoL5xLJdcfSnKSHpTGaxgEIZSYAVxsxCvH0fZ3DNZd98DvPuHp5neEGJMZZiQZWGMQSAoioWY3hihJLOP"
    b .= "pT+9jXx/P0c1zfbVRHlg0Az2WuT6e7W373cALG896CbJoTPBDX6PXTqZm5SbPxUrhLdnM4yeyIqXlnLeZRcTjkl+ffu9qIEhFlx+NuctOJvymjDd+wBdEEze"
    b .= "IxILsGzJUkhU4w2lYCiFERYaUI6m/txm+vb1svrXv2HfurU0nnU25bWN6FAcaRQM7aP7idfY9OTT2LZBVNTy1hPPoV0XrADkBjT5bEAY++fm5TvTI9vnnwiA"
    b .= "tgWKlhapWlufEaff+JwprTtd7epQ1hEnWHtShqcfepwLv3YRZeXF/P87f8QRk0exrv091q3qY+rMo30VtxXF5QE6Vm9l2TOvIudcjrftTVDeiJ9XniaWjNG4"
    b .= "4HK2Lqlk96Y32L32FqIlRUSiIZTSZHtTeCYEoSAiaGGqxpPvfBv634P8oIZcgGw6ZQb23AZGsBwFB26HHR4AABs2CDDCZK75DslRq5EBqTa9aOTx88WDi35L"
    b .= "WVUF3/zBl+nugnTa5eWnl9LXk6Jx8pFEEkmKywPs2LKbf77uZlTjSQg0ZvsaZCTq1xeFaZycR0VVOXzxfHYeezLOc/eSG+wjVzkN346KEZV1GCeHeWER7FwL"
    b .= "dUeDk4VNLxpqpiipnWv0ql/00Hz6YR2lObydobY2RXObZMUt62U23cqoiRa71nomtRMz42Juv/kX/OzaX5Du7CKWCDJ1xjTKaqqJxmMI7fDcQ8+y8G+uo7d4"
    b .= "ErLxWPTLD1A3axbJ2lq8fN537cIimAhghQWVkRxlu9/A7NuB0A4iFkGMmwz1UzDBGCSrYMZ5kNoJXe9A1XhDJCnp3NCvu3f/3l9zx2HtEH+U7XFB82JJ2wIt"
    b .= "Tr3+aYM4g91rPaacERBl9Zi1zxOnjylTG6muqSYSCdHb28eGt7bQ2ZOHafOQJdXoFQ9SVBRizv/7MS8t/CGjms6i7rzTyO0eYmjLm3S/8Qq9Gzfg2QqKK0C5"
    b .= "BWcpoagCqsZBRQNUN8Lbr8HapYZREzXVR8KudRaD+5bRl5vPNybbtLYW2kWfDgBAi8QsNEy6qEzUzlphPGc8ezs8qscHZOMJvjPq2gXZNBgFoQRU1SPLqjFd"
    b .= "72DefhmQBEIBimtHMbBjD6NPbsIKW3S+8hLZ3j4IJaG0GhJlEIz4K3TzkEn7QOQHwHiQLIdg2DCQFiBgzHRFOKHY0xGSme6v6Y577qapKcDy5Z/QCX6AWjUL"
    b .= "kWx6tDcUTcx3yqcuNQ0z69i3ydPtDwZESS2ivB5R2gjSAjePTr2L3rIUvDyUNkC0GC/XT+/2bjCG7c8/A1pCcRU0NCAiCUwkCZEkhCK+jFzbV3snA/kM2BnI"
    b .= "pBWetEQ42Uk2tcr0bPsi8TILDEK7uwGoqjqkGXy8IzLNzRZtbSo0/asT3IrJS0ysuJFsr8tgV5DcgF+RicJ2SSgK8XKIlUGsGCIJcHIIJ4PJDYBWiHDMt+1w"
    b .= "AqJJX/LAiPaKgqvShYbHQJdHPhMQbj5l5VLzvZdvel1Mu+IOYwWPl+7QIt1x/x0H2wv45AC8DwSOumS0qJn0oIlXfAHl+MfBjJJoD0TA784GwgXmkwVmDHiO"
    b .= "r9pagQz40pYBRnLfkdx2GAQLQDPUoxnqC5BNbwqmtjW7a+9a/z93TG4YBAiJU350swnFryaShHixRzAmwUiELOwTiJGTYP4OyvCGGgWm9R/xDICU/gNOVjHQ"
    b .= "EyA/iLAHHzDp1X/DuifSI+cUm5st2hZrmhfIwpr+GwAAfFW7XoPBmn3N2TqcvMlEi48mHIdYUhGKgxCy0JXZX9UMM86Hvg4foRPCYLTGHoLcoIWdQ+QHtgkn"
    b .= "80P96s33+FN/fMkP06d1Vng4RCogJOdce6Wxwn9nQrEJhBMQCkMoqglENFZAFMxAfIB/gfG7OZ7BywucnIXrgJNFOJmdQrm/1H1r/o11T6QLjB8yxB3ewj9N"
    b .= "2m8SMGZ2VNbPPd/IwKVI6xQTipYSjPnmYFm+TQ+XsSP9POXv8Lo5hJsbwOhXhVIP6KH1v+et3/f5c/xJHpb+0Jj7tQGA+NRvVOeTZTO1CMwCMXxcvsxoEwYQ"
    b .= "QuTBpNBqF9LqkNpbFcoNtefW3L5nZNTP6Lj8Z0mC5sUWLeYA6XazRUNThIamCPBfH2VpaZGFw06f2Zst/02vzBhBc5ukq0NQNeUAr8MczjOfPv3ZvzT1OX1O"
    b .= "n9Pn9GdN/wmgdWuYj6iWiwAAAABJRU5ErkJggolQTkcNChoKAAAADUlIRFIAAACAAAAAgAgGAAAAwz5hywAARJVJREFUeJztvXmcXEd57/2tOuf0PtOzS6Nd"
    b .= "Gu275X2VF2xsDAYuyFyWcAOE5RJIbrhZcJKLLC55IZANkvBmYzMJEA/GBENsbAMWxras1ZItWfsujTSarffus1S9f9Q53T1jZ7MkL7x6Pp+e7j5z+pw69fzq"
    b .= "2asKLtAFukAX6AJdoAt0gS7QBbpAF+gCXaALdIEu0AW6QBfoAl2gC3SBLtAvLYlXugGvEL3Yc+uXvRWvAvolBoAWrL1b8BgSrjeHrr9ecTcaKQ2ztQZEoxc+"
    b .= "pSS7+gWD3QIeg54lmv6dGtZpfkkB8ksEAC1Y0y8Z7BZcf71inVAvdlb0wArE3eHXdaBFCId/k9bcazG4U3A9inXrXvTar0V6rQNAsOZeCUD/nUHjILTOfHNb"
    b .= "edaSWSTbF2o7uUBLZ5aw5BRtOx1aiwwIiRACrTVaayQV/GBUKH8I5R0Xbu2IdIv7RGFk9x2b/+JIPwSNuwq47qc21z/2mgfDaxMAa9dKHkOyfp0fHcrOuL29"
    b .= "OPuKi8l0rNax5NU4iSXYsR7iabR00EKACkBp0CoU6JEKCF9SgpQIzDnCq4JbdPG8Q8KrbRFe+XExdPhxf9Nf7KxLC60F199tsf7uAMRrTk28tgCwZo3F4nt1"
    b .= "JN47O69qGVv5llvItL1dxVI3iERmko6l0VqD50KtCr4KINDYEjtmCccWwnIcLNsK1b8gUAq/5uL7WvteoLWvjFIQUmLbkngc7BhCBYjyqMKvPSPKuQfl6Knv"
    b .= "eRv+n62N9t1rhTbDa0YqvDYAsHathLuJGO9ceddS1TH9fSqZXUMqOx0njvZqUKkqAk9ZMUu0tCVkS1dWtHa30tLZSqo1RTydxIk7YDsIywJMByilUZ6Hcj3c"
    b .= "Wo1KrkhprER+qEBhuKCLo0VdKboKJcCxbZJJhOVAaQRqpadEeeyfkvse7y8dvH8QeE0B4VUOgNCwC/W7fe3a64KO6f+LRMsbSbc7OvCgUgnwPVKtcdk5rUv0"
    b .= "zJ5E+9RO0u2tyIQDErwAfB+CADwFgTKaICKJkf6WBbYEyw7fAR2AXyxRGBxl6PgQg4cH9ejAmA48pYjFbVJphNJQGhmUpbF/tE7u/hv3mS/tA0Ig3Kl4FXsQ"
    b .= "r14ArF5rRzrevvp3rwi65v8BqfY3kmpBV8tQqfp2XFqTZnWLaYum0zWrF7s1hRJQdaFSg6qnqAXga8NwFT7uv8UNAUi0eRfgSIjbkqQDiTjEbBC+pnRmlMF9"
    b .= "xzm++wSjA7kAYUE6ZQnLgeJoSVZHvmEf2fUntR1/dQiIgBD8G7d9RelVCIC1En23RgidWPT+mV7fpZ9Sqfb3kekQulbSlKsqlU3IWUuni2nLZ5Ps6SAAimUo"
    b .= "1jRVX+OGzDYmnkAIjSR82OhPZASKpi7Q5nvkD2pAawMIC40tIWlL0glIJ0C4AaOHT3Bo20EGDpzSyhcB6aQt7ATkh3IUhr7UseWfvzA8/GTBgGCNerUZiq8u"
    b .= "ADSP+ps++/EgO/VuspM6tFfRlKoqmY1bfavmMP2iucSzKYpVyJU0ZV9T0wLDbm2M+vpFBY0xb/6vm46JJqkgIkA0sSg6UxM6EGik1sQEpOOStgzEJORPDHLw"
    b .= "6T0c33Vca0RAKmUL6UB+cL8YPvoH6uefuhd41UmDVwsAjD/ff2cQW/b+Bd7My79M+9QbkRpdKvuWhd23ajbzrlyE05ZhpABjFUVFCRQgEch/c2AZFjbDoAGE"
    b .= "F3ZA8zFNAwCi6QpGMhhA2EKTtgTZjCAdg9yRAXavf5bBg4OaRDwQ8aStfQ+RP/2d5I6HP1E+ev+AATqK1Uh6lmgWr9E8drdk/bqAl9leeBUAoCHyndWffo/f"
    b .= "MfOvyPZktVf2KVWt3r4eseSmFWSmdjOc14yUfCpKIITAsgRCSECP49wLGBu5++H7xB4W404VofIYT81gQOv6y0gHiQBSNnS1SpKWZmD7XnY+tpNKvqJEOqm1"
    b .= "lbBEfvCEPL3nI8FTn/vhuei5c0GvLADWrpVhJM2ybv7TPw+6Zn9cODa6Ug4cS1hLVi9h9mULKXoWpwpQsUFYYIVxm6AG+Aq0RkgxXnyPH/LjqXmITzisxfhT"
    b .= "mkmrEGiORMYa91AuaE8Ze0FAiyOZ1C7QxSI7H9rE0R1HIRn3iSdtfB85cmStc3zbt7z2KTeJePompXUP1dIv9MEff5bTO8ov3rrzQ68cAEJdmJn/xq7SvNu/"
    b .= "rTtmvE7oWqCLZdk5tU1cdNulpKf1MFiC0QD8YoHK3l2U9+1H+wGZeXNIzV+I3d5l9HMNtB+aflKOu9WLifqJx+t4EROUhdaG8dJCJkBaEIyOUty7G/fMGWKd"
    b .= "XSTnzsPp6kZrCKqgPIWDoqfFpjMLJ7cfZPtPtlMtlZX2K5JqCVnLeSLV7igE2nPBTiHGjnxHP/G5dzYNjPNOrwwAQubHl7y3z5199Q/omLYYr+LpYsmZvXIW"
    b .= "y998LW5ccGbIY/DQQUrPPkNpz35qIwVjoWsNKOKtSVIzptG6dDHJeYuR7R1GN9dA+6GdFYLhPwJAnepWn4kGCkdiJQDXo3JwD/mtWyjsPYibK6MDBQKc1jSZ"
    b .= "vpm0LF1Cet5iZGsrXmBcyW43jxw4wLMPPcXY8dMICx1ga5SQlEo+Ugs7ndS+jCOU56eG9s4s7fjHwTAUed6lwMsPgNDSdxa+Z6k/f/VDunXSVKoFH9+3L779"
    b .= "UuZct4iTh0c4unkbI9u2Uxs4g68kCNtEcpIOQgq0F0DFNb0sfOKtSdJzZtKyZAmJvoVY2SxKGTDgB0TO/TgNPyEbTDjahWUh4yYgFIycofjMVsae2UF5YJhA"
    b .= "ScMbKRBJB60ANwDlIwiIt6XJLFpAsm8W1T37Kew9QHWkZAIJCKh5IBXTJmf08iWzxDU3ruRH/7pRP/GLQ8LOOF6qdHpxfsOX98Na+XJEEu3zfYNxtGaNRf86"
    b .= "31n03iX+nCsf1S1dk3DLfiph25ffuopYC2z4i69xeu8R3HINZAyUA4HHpB6Hiy9exJOb9jE2VGbevB56ult4ZutBSmVBLedRe2Yfo9v3EM+mSffNomXpYpKz"
    b .= "FyBaWkweyAUdhGAIE0ACQCk0IB0LOxzt1f17yG/eTH7vIWrFsC2BBOGzaEEvnZ1ZfvH0PoTt0Nud4NRwCVWzqOZ8qk9thw3PhIPYBmmD5zKjt4WVyxdw0RXL"
    b .= "mLVwjnCyaZJpeOiRLUbiqEAgrZfVC3j5ALBmjUV/fxBb+Cvzvb4rHtFtvZOEWwzwA7srq9n78COc2HMcpBMqWkHS8Vm+bBpXr17JksuXkshk2PrBP4KqS9+c"
    b .= "yXzkD97J0eeOs3Pr82x4ahfP7z+NWxFUx1yqW3Yzsm0n8bYWMvPm0LJkKfGZc7EyKQOGGqggAGlhJS0sC4LRIfIbtjG2bQelk0MoJQEJStCRlVy6aiGXX7dC"
    b .= "L75yqXhu815+8YvnIVD8+v98m453tIonHt7Elq0HOHoyB77p3Zm9CVau7GPVZUv0jEVzRDybwlXgVqGU99BYxsZAAwHC0oqXUTK/TABYK+n/dJBe/p6e8owr"
    b .= "f6RT7b2MHvF1rWRL5XF0KAzSCwe0z5zeFq68ahEXX7OSSX0zCCyo1mAsV0QpBVJS9XzGyprY1GlcM28a17zldZw+cITtG3bw9NN72H9kGOVbVEdrVJ9+jpHN"
    b .= "O4i3t5KZ30fL0qUkZ/RBSwJd86jt201u8yby+47gFmsGhIEEW7F4TifXXLeClVevIDu1i6qPKGsoFath1FBR01LMXDqb/zZvNm8qVNi/Yx+Dp4aYMXMKMxbO"
    b .= "wmlN4AaIWhUq+cBoLSGQUiKljFxLjZbSz42lAQ275H/QqeeEXg4ACNYsERxc5ZRb59+n/epccXKHL2zbVsJCuQG4LtlsjItXzOaK61cxb8VCYtkE5Rrkyhqh"
    b .= "FJYjsWQUqTcRO1sKAten4JpcftvcWbx+8SxueofHiT0H2fzEDrZs2c/RgRzKt6iMVqk8tZ3hp7cR724nPWMKtdNDlI6dQikLM9o1nW2SSy9ewJU3XsyMJfOw"
    b .= "kjblKozmAtCKVKuDkITtMO+1iqaS95HxJHOvWs5Cy5gelQqUcoEpNxASacmm6KKOklICrQNlxa1y19L/F1bfwJo1mv7+f8+ZPSd0/gGweq1F/52+uOYPvqzt"
    b .= "xDWUhj0tHUcXq2DD4r4errpmKSuuvoj26T14GqoVKI8FSCmQUoCQxtgjCt2LekhfCIllGcPOqypqFY2QDpOXL+BtqxbwxlyFIzv3s/mJHWzbtp+BMzWUsqic"
    b .= "KVAZeM5Yer5A2orFc7u4ZvVKll29kmxvB7UAymUNuQBpCSxLokKzTDflEDQgpcCyJUJrqkUVupQNpkOYaqARSaxz1sSuLfxqoLsXXSNed9tf6/47P9wcGj9f"
    b .= "dH4BYNw931m99j1e65QPicJxHyGdtBWw+rYVXL76ImYsnodI2VSqMJZXJnEjX6TTog5rSuLoMDavovCeFCYmpzW1kqKiQTpJZl2+jHlXLuMtQ3n2bnteb3ry"
    b .= "ObH1uWOUXJtUTHDdFfO4/PpVpi1Ji3IFRnONtmDJOrM0ze2AMINQDw1Lg4bm2kPjUYYZJkuKcSCom/nhv/FKvu6Y9SF55e/8Qq1f983znTs4j3pmraR/jYov"
    b .= "e9ccv2PmlxEEAi11pcavfeA23vuH72LS8kUUApvcWEDgKYRlRHk9+fKCd92I4NfDsA1w1CO0gI5ApDTlYsBoTuGlWllww+XiY5/9AJevmoUazjFjVje/8nvv"
    b .= "YvKKhRR8ST4XoHyFtASiqS31ZFCUWo5ShkIQaPHCNofMDRQIS5BKSpIJiRKCILoGJpdhwBFeTwUSSwa6e/6XYys/PI/vviMwLuH5ofMHgDVLBAjt9l78dzrT"
    b .= "1ULgopESCS3dXQzlFOWiD2iwJAoZdiwE4ct0tqgfV1qMG37RMUWjw+uv8BoKgRYSIQUqUBTyPmNFjZLmWgrI5RWVYmC8QynRYVvqjNJRJrBx/UbiwTCv0XZR"
    b .= "v68fgHQExVyJr//zDr51/058z0OJ8WASIXKFEIh4XOJW0JmOjDdp/tfRWpq+PD+ewfkBQCi25Orf/1XdOfMmvIqPkFaUial6HlpIlBT4WqB0Y1QETUwPtCnF"
    b .= "DZqYYUijtMan6XxE2PkTRljTSFPaSBgR5fwjPEkJQjadq8eBqLlt9c/RmBeE9x5/nq8MyKrFGn/+j9t5fMcwP33yGAMDBYQt8JUm0OY+OjQkkRJmzQXLtvDK"
    b .= "vu6YdZVc/anfpP/OoF79fI7pPFxUCxbv1K2L13To1hl/DCi0ktiNWwVIfG3EY6C1+awblTsNBhpRWx+BodgHk7VTKmKKDn9rgNEAga7/P1AQRIxqtNV437r5"
    b .= "pUMAigaAdPjb8LsfSaNQFflqQrs1eIEmFoPHNx3n1JkqqWyMm2+cTU9vllrN1CQYoNDIQPkuOtsOU2aA71loX6m2aesSS351OveuUedDFZx7AKzpl6xbp0q9"
    b .= "F/2+zvb24FUU6YwUvb3owK8bb3VxqUSDSU0jOKgDpOl71FEhGCIJ4CthmK0mMFMJ/PpxQaBMhweRGtGAUiGDG9LErwOncV9zPY0ffm5YICHQoC7JghAwvg9H"
    b .= "h8oIBfOntfDWNyygpqU5D3NdYwOo0KYR4NYMADKtglpZk+luqU1Z+AWE0KEqOKd0jgFgDL/ERe+fqVomfRTlKVRgiZlzwIkR+VC+MiPWvJoYpJuPhy9l3r3w"
    b .= "e5MdXv+fr00cyQ/BYMRrdG1Rv08zY+s9KUT9PpHoNkDR4TEDiOiadRDVzXeBFzTdv7nN4Xka4zYWKpogaFw7enYZuZTNqmDGHEBb+OVAt/a+w77yE1cZVbDG"
    b .= "OpccO7cACA0/r3vRXTrTncSrKto6hG7vNjX6IWlMJ6l6B4edpkT4bjrIU+BFnRUe1yEIVKQ6VEMKeOFv6tdsflfmFTT9xtgAoqGCFPURHr38OtNFA3CKhuup"
    b .= "FK4fNNqox0sb1zNFPqbWQNRBEjQBpZ7hVMrEBHwPsh3QPdn0WzxD0DrlMwAsvldP7PazoXMIgLWS/jtV4qKPzlTJ9vcSVDVoiynTaVRZmqcNmkWsauroJpHb"
    b .= "/L3eseMM4bCTm0ZvJKrHg4kXMNTXDTdeNf+e6BxjnAbqRdRK/fwoIgleE4gj6aGkoFL2ODVUAkuSSsYIaPzWb2qvaUtTH0WzmKbMBNu2cEtKZ3pusC/7nWtZ"
    b .= "J9S5lALnDgCrkYCudU7/sE53JnGrAdl2QUubQbQGUKAVqmm0NERmKP7Hjfjx5wRNxfyaZubr8ee+qBppSAxPNY06dBNomkCpIiAYve8FGjcwEskTDbvNuJKG"
    b .= "oV6gcX2FjyCdhMeePMhY0QML+mZ1UgsMyCLVEKm8ZnsiNHDMRIZU2kgBt6aJpwjauu8CzqkUOFcAEKz/tN+54I4Wkm3vQ/sakEyaUh/9OmQ+aGMgTRhVSjWN"
    b .= "6HESQowbvbppvETX8EL7odkjaB65BjwNEe7phiegeaGx1xDTuq7frbggkRTEbAFVD9/16yXmbtnF0ppYwiKRkTjK5UcPPM/j2wZAaebOzDJjTielim64iU2g"
    b .= "GxdejFgrBAQ+TJoKji1xS5pE2y2xlR9ezDqhzGyps6dzEwpevdZi/To/37PsDp3qmIxbDmhptWhpg8AL59XpuiaoM0uNL8sPo/1hrG8CyDUI3ajZV01MNhPG"
    b .= "RL1+pt6H4+r8zVWj++qoEkQ39LJEN4Z2yKB4QmApzalDw+w7MMTx0wXGSj7lM6cQ8QRCax54/AhPHpPMmZIh5QRs3jXG6ZEqCOjOOtx280IqvnEZg9B1FDQM"
    b .= "SqVp1DM2a7kggGQaOnoEgyd9nWqzva4ZHwZ+06x70Igkv1Q6NwC4/m7F+nX4qY73YttGVnZNNtas18RIrUGrJlfJxM7rDBt30UYFf71yRzVOjow3X4OlG32n"
    b .= "m64S5QqEMFXESkEQNPx2aVloEYl8gWpqgNKaZFJw4sAgTzx1mIMDRZQvDFMcGwo1KBbRWlMsuBRPuxw5egwGDkFbF/GuTub0prnxpkXIdArP00jZAKmgIW0Q"
    b .= "ui4dQ7+wEdMOAujuhTMDksCDePYdnQvu+MPh9esK9Uc+CzoHAFgrWSdUYsk7ptfimWvxqoJYXJJtN7q/KfkZ6TcV6uxAYTp9IvLrj9Q4KHSYaAl9ZkIpUq+l"
    b .= "mPBTpTR2TBC3wK8pdKCJxSwCxyKwwA8UKlfAq9ZCl00jhZE7gdJkUoINP9/Hz544gpYWCEF7u8OUyR109bTS4kxHFPtwyxVyooVTBTi2b4hAgqwV6Yq3cceb"
    b .= "V1JUFm5NY0kDwEhtCHTdS1HR8hS60Uf1UGXgQyoDmVZJsRDoVPuk0a6Ft7HnB/dGkvdsuHf2AFiNZD3K7Vpwq062JfHKPl09NnYMfNec08wkIeqhU1+DjITY"
    b .= "C3DchIq6BGiMcEVDj1pNKQKNYX48IRgeGGXH1qOcHq0SeB5t2SQzZ3Qwf8lkrvrvb0JpC19A1Td+vjEIBZkWwdO/OMBjjx+GmE1Xq8Mlq2Ywo6+HeDqBjmL5"
    b .= "dh9OHIIqaFczcnIqTz+8hUNjcCKneeSRXVx78zLK4fPXpRnmeZQ29oWqN76Z+eExpc0kxfZOyI9qLFvrVMedwL30LDlrY/DsARA2Qsda3oC0NFpBtpNxizAo"
    b .= "VTfeCBfkiHS4xqjdF4S4ItGIqA8MUc+aKaMCokBLE04CpYklBAeeP8FDD+7CU1bY01UGh2rsPVrg6W0nuPSSGbzuY+8FaWpLhWMa0eLArs1HeOyJQ2BLZvem"
    b .= "uOX2FVjpBJUquGXDIDsusYolTh8/QWLyNGQiRcvUHm77wK38a/9GDp8ss/W508yd10vHjC78mpm7EFk4aBO91M3MD/tnXEwAbaRASztIaeHXBHbi+vY5a7Kj"
    b .= "/XfmOEs1cLYAEPTfGfT2vjF1Kp66nKBmqiJSadPoJlQLrU3IE9XkS48X4ZHWrxuAuoGhugQIQaCbrxFKEa012IL8YIGHfvw8nrTJpC365nZhSxgeqXDsZIF8"
    b .= "WfGT9QfZse0oixf00D05SyzmUKm5HN47yPY9gyAk7RmLG9+wEteJExRMihhAxgTV08d5+Itf5cyhE7zpk/+TSRevpJr38RM2V92wlIF7N1JzLZ557gQ3zegy"
    b .= "nkQkv0JRoFSUV4ieN4yOjS9+MH0ZT0C6RVAsKJ3Idua7ey/jII+wZo2kv/8l1wucHQDCm49N6VuGk+zFq2pashLLMcbLhEkWEcobrpn5LkRkxQkDlPAdwtHd"
    b .= "GPjhdczx6Doy7NAgMNXXu3aewPM0iaTmtluX0jGzA9czxuLwySG2Pn2IIydynBnxWf/EEbAFQmK8V2WulW2xuOWNK1GxeDh6Zbi6jMKyJSPHTzF45AwkMo2Q"
    b .= "r5S4NU26Pc3s2Z3sfn6IEwN5yvkaJOIEgR7n9agw5tHwUl5MDdBQA5ks5EcV8Ywk2X4D8AiDi88qP3B2vmR4cy+TWaWdJCgVkGox/2v217Qyla/h078g7Brl"
    b .= "AsJ4u1JGRfg0PhsHoOEcRtnA5jRtgImfDI6UQQumTW8nO62DsTFTKlaqQMvkLm684xJef+sSZs7IkkwKM88gAGFJ2rIOy5dO4vY1l5PoyOLWNEhRN84VJs6A"
    b .= "bSMcC5Rfx2Y0cF0FvVM7QUKp7DE8kjeFzrqpvqEpTqGbrf46CEJkRMEvpSDTGhpBChVruRIwHthZ0DlxA7WdubQ+2tOZhhhTjQcThCpAq0aRhYrK4SaCOFQD"
    b .= "OjL6zGepw3NDOyIK3UYLwgUIXFdRqrggIJ5M4PnU5wAAuFWNloKuSRlumbmcmrIYHcyhfIUds2jJpoll4tQ8E4CTUtR5oAGtwmwmInwe0M0gDd3KRDpmhpcW"
    b .= "VEqeAUnEY0xMo7nQpE7NSKp3MKazEimwbYnvgm0t6ey8qmV4nTgrd/DsJMBjdwcAyo4tRvkgpMBJhACIHiQ0AiMxHiK+UWkTuXPRMTGuBiDK8SulCXRoTIZ4"
    b .= "iaSDxvj3QkK1WKaQq4KU2I6sN6MhLTSxFGz59nfo/9hdnNy2kY5ZnbRN7yYzqQPfiVMqa5RvVFFzRVCjRiHy2EI1RaOApYH7qF6g8dtAMb7QhDCrGNo4pnMC"
    b .= "xnVWxFelwI5BImmCazLWlZ+xaLb559qXrAbOBgACIfSkSTensZ2ZBD44jjTzqYIJBk3TwwjqhRWqXnzR8Okjy1gphR8oYysg0bYAJ0HdMhRCK2lSv54fEEhJ"
    b .= "3IFnNh4wox7F5N52vLA/A8arVy0kYwM5dvz4cQJXU6sqPFeHvnqjGGScIGtipiEdSiOFCgJUEOD7AaAoFSuhHaRJJJ26x6NUBEZdB6WR/JGYEeNvVG9EKC7j"
    b .= "SYHvB9pJCRFrnQdEeZiXRGehAtYKWKcrUyb1okU3gQcJs/4iYeGHEUzmKU0oOOwwGs8mdCN2pwln4loWsaRFzAYZgC6XcEdKlMdGCMIJmUGtIuxamVQyBQnw"
    b .= "iz5PPvgc+/YPgYI58zrpmt5NtWYCPFGQrd7pGkTMxkkl0LpR2Wva0XBLm8MUQhjpFQSKoO56KGLJJPGshbQtFBB34PixUcAiEYNMNoMX5sOkbixM0QBXXTS+"
    b .= "uBHYbCDGE0bnSAvlpPpeOv8MvXQArNkl6AfXbp2CE7NQgcKJhbXcirpwCQ2a8Q/ZUHNaG4tfKYUVt0hkQFZr5Pbs49Rzuxg8eIzcmVFKpSqu6xPIGKIlxe6t"
    b .= "uzn525+hY1InPXNnsnfQYagcx25JM2taCxdfu5iaF1oTTSp1HKO1RvtBY5CFQJmoUEX4yyDQIC1SrZBMOibSGUtw4pltjB05iJ+v4LS14Gqbo8/nwUqzaPlc"
    b .= "Mr1JckMgtKrPVq6rpnECUtMc6RwPxfBkJ24+C0HgOLNfMv9CeukAiNyPWHIyVgyCqjJKt6nx4zyB6Luq2wDaKG+0ZZHIWqjhIQ48+HMObNzO6RND6GpjVq9Z"
    b .= "xRPARWuFrwUjhTIjJ8bYv2UfpBLIRIa+ixZw9eveRjkWI8hrs3RMyNjxIDAdrdBNYriRk2kmrYw9kGgRUCxy8qGN7H1sAzKeQMTiPPPQk4R6x7RXCGQyjsQi"
    b .= "5+3mtH05ncsuIojFqBYabdKhutONVo3vr/rxyOgJwHYALdAKYdmTNXA2EcGz9gJ8K96lhWUaatkNBDd3d/PD6IahG/iKWNbBrhbZf+8P2fWzjRRGKmBJcAR2"
    b .= "Vyt2tgunfRJWSztWIg3CQQc1VKVAkD+DN3wKLz9KUKmhygF7n9jA0O5drLjjZqZcdwNVX+BX1LiJJrpJ7EajXekwntAEFKPBFFZckrQDjjz8CLse/CnDp3Jg"
    b .= "hSOxNBa2VyIsadYM8BWqUAHH5uDW3Rzc8hy9M7pYesfrmXzVaio1gXaDulsrdBP/VJMUaB79UeNFuN6ZVmhNOwCL17xyAJDS6jJRFCMe68pdNjW6LuKICmlR"
    b .= "SpNoc8jt2MLmb36XMydGwXGQmRixybNIzllBfOoirNZeZDzSv+FNQwMbBbrq448coXp4G+X923FHRxg+U+anf9vP7Cc3supX3028dzrVvAFBMzSb21aXwKJx"
    b .= "iyBQxFok6swpfvF3X+Xwc4chmQFhE48pZs6ZwvRFfXTPnEYi04p2EuBVKeXGOH3wCMeeP8CxQ6cJAoeBkyUGvvgNFjy9mYs/8D78dAd+3gOsuuqpW4nNegoR"
    b .= "ZgtpCg+bIIiwnTYAva6eUfkv01kDIDArJjTQ2RzTjurmJqgFJSxSLYLd/3QvW7//E5SVRKQcEtPmkl52PU7vCmQMdKWMP7ALf/gIKncG5VVQyqz5J5OtWO1T"
    b .= "iPXMwenqIza1j/TyW6nue4LC9vW4ec2hXQOcXvsnXPn+NUy66hpKOdNPuv7HGJ5111vU0w+oQBFvkZT37mL9X/w9hWIAqQwxXePy169i+a03kJkxB5moPxbR"
    b .= "xG5Lwjyuxa8EjO7bw9Yf/pTtTz1LkM6yZ9M+hg79ETf+3seITZqNDiI5UG9QA5h115AmQESkQRE/W/6dg0CQJZqZO96CjayryNk1b+m44Nmvf5vt33sUWlqx"
    b .= "Ezatl72ZWN9qhCUJzuyjtP8p3JMHcPNjqKrbqJzQoaK2BDgSJ5kk1tlDas5KnL6rSK18PYm+yyhsup/izi2U/SQ/+dI9XHF6iDlveQv5ER+0pDHD4EUwGyic"
    b .= "tKS893ke/eyXqFppwGPm5BZu/eiHaFuyEN+DShVKxYC8C5XAuI22gLStaY1BKmbRvngxNy9dzIrNW3nwb77DKd9nOOfz4//7J9z8B79DfN6sRt6EZiMwypXT"
    b .= "cBmQ49CrtRK6YbO+pGDQWQNAqSgdHTU+eslGw6OeVQEy1cKmb97LwLEzkE4R7+qg9bpfwe6chcqdoLTth1QOP49froGrwZKk21K0tyRJZzPEUnGq+TKFfJEz"
    b .= "o2W8sTJe7gilE0eI7/g5rctXE190M9nr309s0ixGHrsflc6y4Vs/BDQz73grvm+KRJrNr7oNoDQiJmF0kMe++LdUZQqqFZZcPI83/s6HcRMpSmMBg1XBkaJg"
    b .= "qCpNjSGNASsQxG1NZ0IzJ6PpTkL7Jat49+dn88PP/TV79gyQr1j87At/xdv+8jNgx0PxQRPzdUPV6eb+bUbr2dNZA8CxpHLr1n49ykGjPqtJOmACPAMnRkFq"
    b .= "ElOmkn3dhxHxdtz9j1PY8C+4xQp4gkxbiqsvXcAVVy1jRt9MpkztJbAENQ9aklAYK3P6+AC7n9vLY49tY8euk9RGigw//n2SR54le+17SCy6ka5UlqGHvoFu"
    b .= "bWfDt39IPNvK9NtvQvlRhze/Ga8g7cCGf/gGxZwHlmDBspncftfHKSubWl6xfVRyoqDr6wnH5IThp02S52RRc6IIs1sFS4MAK93OW9b+Fvd+6k84dHiEkYFR"
    b .= "tn79O2SSViMtWvcNo+qRJkNQiEZwzfxLNZlGLwkRZw0AEfjD9dy/Chr6SjSV+9QfCGMo4hHrnkTrjR9ExNqp7LifwsYfo3QCISze/MaLuOPO1+ue2VOEF/7s"
    b .= "W1+7n1WXLGfBqj6++sVv61VXXyYWXdLHtCV93PSWW3jm8Y36nm88KA4cGaV09AjuD/6czlt+DWfmxXTdohj616+h0208+ZXv8LYli3DSqXoeuY7fQBFvtTj1"
    b .= "xOMc2bYbkWmnLaV5w299iJq2qVQUTw4KCjVNwhJ1NaJCyzGKF0TkhKGQAzkYcyVXdgfIdJrbP/ERvvG7f0RRtLB9/WbaWpOQSpr1iwLFeC+gaSBJHfax1miB"
    b .= "EJTCFghe4opiZ11ZKoJaXuhwhVM/qgFQ4xGtNYiwlD0IsJIxstf/D0Sik/Iz91LY8CBKJenJxvjsul/lQ3e9j8yUKWIsF1DM+1hK89gTz7L2d/+K0ukh1m/Y"
    b .= "JQ7sOwZKMzbiUnQlK193pfj8lz/JW26/CLwAr1Rj6MG/wTt1AGfmpbRf8ybwS3hBjI1f/0difjl0qXRDwgqJrPnsevBhSGbQ5Rw3vuet0NmOWwnYeEZQdCFu"
    b .= "mwmkDW83kh+GadHxKO6ftDUjVdg4JPHLAanpk7j53XdoXSoSWHGGRqtgWeHvmvMoasILE3xSYard8wsaYO0L62n+s/TSAdCzSwNIyVCISoHvNtyZevA8RHO1"
    b .= "ZEa/XyZzxR2I9llU9zxMYdNPUDrF3Clp/uSLn2DRtasYHgnwXYVlSaRlEWhBV6dxeT/xib/GUpBKJ9AILNvCElDMBdRkig9+8v185AOvB7dGUFWMPvo1gvwQ"
    b .= "8SWvJ9W3GCzNod3HObB1N6QSqHCFMKUUdlIwsmcXQ0dOgdJMnzeNmVdfiV9S7M1LhitG3KswctRku9c/RQtBNA/eQEFcagbLmj0FgVvU9N2wWkyZOxldc5GO"
    b .= "NV5VvuBFQ0yZOksNIIQ/BMCu/lckGWQoqJ7Gr4GUEq+mxzU8XNCJyhgM7AOliM2Yjz3zKvyhAxSf/hGaJL1dce7+498gPWUyhVEfx5ahkWb60ZIweHqI933w"
    b .= "Dj13zjSObztotnxp6p/o3LILb/7Am/nA/7hF65qLPzZGYcO9aAWZS96MTDhoLMo1mmISoYst4fT27Wglwa2y/PortUha5KqaQ3mIWyYz2Sxr67wZj4YJtoWR"
    b .= "BDEJB3OQrypIOSy79nKzHk60sukLLhY+XHNSzXepm5y+fxyAwZ2vAAD6F2uARHXoFEGtgrQEXs2Ip2b3z4rByT1QLYJtkVjyOpCS8tYfoqoeMenze3e9n8yU"
    b .= "HsoFH8u2XxiKBfqmtNPS0c4n176PK25aRtyx66trBApa2ixwK+zbuIPhYZ+3vf+t4qbrFqI9QWX/DtyDT2N3zSS18BKoFhG2PeEeAuXC8JETIC3imRi9y5YK"
    b .= "vwYnSoJa0GhL8/uLue8T8RB9FgJqAZwsCwIPpi5fip20UfXZqk22UuSaNFv9ArO+HBp0gPDdYy+ZfyGdhQRYp0Fw0/b+UwT+CaQDnquNTxsBUoBfgzOHIQhw"
    b .= "Js/GmrQI79g23GN70C68/a3XMf/SBeRzAbZtES0C09xp5YrmN//Pb7D00mViuCL55J99kmWXLiefUyQzNq0pwdZHN/B7H1zHPV/5HpkYjJYVv/bx99DdGUcH"
    b .= "FuUdP0HVXBLzrkLEwpR1GKjSGrSUBOUqlbEx0Jq2rnYSnT24LozUBFKMl8rjpM+LcPtFB3PIw+GaGSupSVNo62oDzw8LXWiIo7oUjWyB8H+1MggpROAh/dLB"
    b .= "l84/Q2ejAjRrleyHgMDbF66GqXGrpuHhIozkh6CUNxU6s1aAtHH3b0BVfbonZ3jTnbcxltfY4Upf5o8Y15EAVS1RwoJAkSv5aMeivU1yfOce/uh3/pS7P/1P"
    b .= "HD2d48MffzcqZuNVAzK97ax5+01oN6B2ZgD32A6srtnEemeh3WqjOFODFuC7JdxqBZQmnU1D3KbmmQ0pGjZ/9PDjP49/NRrefDyqiit5UPM1TipOtjMLnhdG"
    b .= "eJuMvUgS1K+lTcDIq2mkZeGWFUFpDwDrX/oMobOtCJIA0qs8A5ishlsOA/ehpZobAL+GSGUQ3fNR+QGCwaPgaW69+VKd6WnBd0Ofd4J8jZ5bh5cOggAtJO0d"
    b .= "Nu7IGf7hc1/nt3/rL3n62RMgLG699WLmXzSPUkHhODaFguaa119L95RWVNWldmgrSIkzdRFoP/QCGiNZ+aC0CWc78SRKmAkjYQnCOF40aIK+fsHxCZ+0mUTq"
    b .= "hRNFpR1rEvOMF/mqyQNAgOeB62osB3z3VM/pPUfMyesmas3/NJ0dAMI0pOXmnhZ+DZCCSqnxIEpBYRgCH9najch0EQzuxyvmsTMJLrvmUlGuKrMWINQt8kaH"
    b .= "iTDxZSqGWrIWCV3hga//C7/1kc/xLw9sIkhmsOIxMhnBO95zhy5UNUKY4hPPDch0Zbj6ymXgKfwzx1GlEk5Pn7EBzKS8BlMlSIz49fzAGIbRRBTdGNka3Ujl"
    b .= "1l9N1xl3nKYv4zFiimPNQKkrvolVVNHvhYRaCZRnAKBqO48f31BhrZaMv+x/ic4OAP1mA00rN7IJt1DBdiyqJW3qAwUELlTyoDUy2w2Wgxo9DlWXGdO7mDxz"
    b .= "WrgeL2gEqRarDobIjlCBmYTRkhRsfeQp7vrY5/n7v3vI6OW2FqQUBGN53v7W6+me3SPciinujCUliZSNtmHFqsXg2HilMYL8KWTrZKxkBpRXZ6RSYDkJbNuE"
    b .= "9Wr5AoFnpnTFpG6ENcapghcqgvH/JzzW9E1rYpZZWNKvKar5oolBT5QeE40NAZTzIKRGayy3/AugLoVfKp1lJHCdAi0qe8RJMXXJdpLtV1ArKtyqRTwFXtW8"
    b .= "hECmO0ArVGEUvIBZMyfjpG3GDp+ic+pkymWPZx7bTt/SRTjpNDowLlcsLsmfOMnff/FbbNxyAISD7Ggz6w0phfICpkxv4w1vfR25vClKqg4Pkx8epuYGtHS2"
    b .= "MqNvBsnWFJVymWBsALttKjLdCsOjZqcRDNBUPInT0gpnyuSGRyiP5Ym3ZcnYMFIFOyx7qFNTHLaekQnxq5uONX8PlJl9JG2ojoyQGxoxF44mh46rCBIN5geB"
    b .= "AYC0pPAqUB5bD9TjMS+Vzj4OsPpuE+KrFR422SqtKefMEwaeCVxIC2IptFdD1Uqm3T1dJJLw+c98mQe+9QPaEpI/X/clPTZw2kg4pUCC5Vb57N1/ozdu2E+i"
    b .= "Pc38BV3oajncxUOiK2Xe+57bdaw9jVcLSKcF3/iHf+aPP/VlvveVfn74nQdp62inI5sCL0CX8whpIxIZUKYow8xFUGhH0jqlF1AUcyWGDx9E25quZGgETuxq"
    b .= "/cKPzZb/i3kBAJ1xjbY1wwf2Ux4rIWyroSrCdD8QxntC8e+WoVZWWDGJWzrd7o5tAaC//6zmBZw9ANYbBNr50z8QblFj2RalHA19Zsq6tLAIAs+MXCCWSJgy"
    b .= "6XiGr33xu3zvm9+nrWdSfR3VINC0tkj+9b6HObh/UCQ70/zub9zJl75yFx99/xsQrouq1Fi+cjZX3XKlyOcVMtwOtuILslOnsvjyxVxz22pk3CKRMuXq2nNB"
    b .= "SIQVw1jdDQNPKehYuAjwQQmOPvUUAYLWmKQtDm64nku0XF1zzzfslkalbzMohDa/b49Da8yshrb/yU2A1VQP0DTigXp1ipRQzIHWCsvRuMWfndnVX2TNvRNl"
    b .= "0n+ZzsEqE/0BaOE9+41nRK2wEycpqJWVCf3KcQbhOIMoMIkjoX1uv3O1/uZ9jzMwVCTm2CgFTtxi6MgQ933vMUQqQypps/LKi6nFHC66bBm2pZHa573/4w48"
    b .= "KcclHy3bwvd9cqOFhu8VIksHPioIQoOtyb2TAq8KLQtXkshmwIlzYON2SkdPoh3J7FbDeBUacyoM0uho4QsdGobRcd30jq7P/5vdAiIuyR86yoFNzyLSKZTv"
    b .= "j9f3zdYkmOBacQSkJQg8ISu57wJnFQGM6NwsEWPUQCAquftCy12RHwozf4BWaK+KRpiiRh1Qq1W0bUFxZJSLr75EfHrdr2GV8wSBmTmUSgq++60fkBupIJM2"
    b .= "I6NlvvO173Js227u+cr9eCNlbrp+BfMvWUixoOrr7gsBgVejODzK2MlhNq1/Gr/qUy2b5I+2HALfD/cUEvWRrLVAeQGyPUvXqovALVOrKnb092vhQMKC+e2S"
    b .= "qhcZhLphsIcgaFbfkWEZSZZqAHPbJQnb7FH8zHe+g+eaNUljMqypiC4C1OcHSAsqBaiWFU7cEuXRwezYgUcAwn0Gz4rODQDCQIQ1dvyfRGXUw3IsisMa3zcM"
    b .= "VwpdzhnRm8iAEJw4eYZqGf7X7/wak2dMZ/4lS/nc396tkx2d2A4c3LGfRx/ZjMy2oDwfHU9w7/1P8LFf/2t+/tBWpszp5l3vezPFijaCRpv19kolePevvJX3"
    b .= "fvTtLL3+Ci6+7mLyw6MMj5pQNLEUyq+haoVGZW69zwV+FbquvRViFiKVYt+Tz4hjP/4xotWiMwYL2iWebxZBQTes/nGufJMVXwvM+oTzOySdjsbKWhx44Acc"
    b .= "ePo5SCSIScWq6y+CWo36g0RX0qH0yp0xg0o64BbuG9n/UJ7Va23OUvzDOVsufp1irZbuOrFPdM55lM7Zt1EZ86kUbGIJKI6i8qeNKGvpAcfi8OEBURhzmbFs"
    b .= "AcqDfF4zecE8UauBreDb9/wLni/Nnr9SGOmhBLGY4Lb/fi1vfdebiHd2msCYlKHRLPA86J45jd6500BDLAWbHtpMNV9GphLoVDu6WkSXciCtuj43Pxf4VUXr"
    b .= "1Cl0XXEdQ489jGjtZMPXv801qSQd11xHO4qlXZKjBUWuZp5eivHb1UZT2xCC1rhgVqsgZYNsszj100fZ8M3vIrPtqNEhLv21d5HsyML3fo5oSaPrYkSZKuta"
    b .= "GYqjYDlSVPM6mT/1lTKctfUf0bnbL2DXnQJAVob+PPAm34aQktKYmc4lBTp3BlUeg7apiFSKk8fPcOLQYaYtnmuCW5ZFpeiTabPZ+rONbN64B7u93cz/K9dA"
    b .= "e6y+ajH/7Z236RlL5opSxUz0jCZvRtVnQkCtpqlWNb4f0C4ctm9+FjwfmcpAugs/dwoVAqA+CbVJ/QY1zfRb7mB43wE4c4wgkeUXf/1VVo2O0vv6NxN3YK4U"
    b .= "FDzFaA2KnsYLDUQhBHFLkIlBR8IYkCJhZswdvf97bP3W91HJVkRoHCshkVo1HqA5mSYkjJ0G5QfEM5LSmZ+Xn/3GlnBfwXOyh8C5A0B/f8DatTJYt+5RsXrt"
    b .= "Jt0y+RL8SoCMWVgOujRKMHQY0TkLK9uNf/QQG9Zv4Fcumk+lrJBaIx0LVarxrX98AJnK4FdqUKtw8YrZvP3db2DBpcup+oixMRM9FHL8Tt8QWeYCIcCJ25SG"
    b .= "Czzx1LMQs9DZXjwZQ53aB14NRAwdRR8jI1xIPFeTbs8y6fY7OfX9byNHTxAkW9l0z33M3Pk88972NmLT59GKpMU1dTB+0yxP25I4jpk6IARUDu3l2fu+y9Et"
    b .= "u8wcf+2ifQGpDE/d88/M6puiSaWFDrymki8JbsXkUqwYeDUhS2c+HwDsOndrBp/bHUNMw5QsnP50kOp8ADCNlzZ4FdTJ3ViTF8KkPjh9jJ8+upE3vv12nI4O"
    b .= "vEpAW4fNQ9/+CYeePwmJGAv6enj7O9/ByuuuwBeC4dHATBAKp3u/wC9vIt9XtHVY/Ot9P2H45ChWJgY98/BrZRjYYzo4LAkbNxGHsNjG1cxa3Ed++I2Ut61H"
    b .= "HNkJqRRHtu3l5K7PMn3lEiZfdgXpWfNxWjpx4pJofoz2NEF+mNzhPQxseJJj23bhewLR2ob2XVMEOnkBVHNwej+H954UxJ3GjBlC42/oKAR+QDJridzxTcGW"
    b .= "v33IjP5zt4PIuQVA/50Ba7UM1okfimt//zGdnXY9Wgc4CQvfRZ/ai8oPInqXYh3eRm5olP577uODd32IEVdSPJPjO9/8gZ4yvVOsedctXHnzdYhkjHwBbBs6"
    b .= "2i3j7tlQKGA6rGks1M0npXCSFiPHzvDd/p9oEbcF2cnozj4YPYYeOoKw4uC7L4jUAWH+AaQTZ97KeTzrKlTXNMTuDQiviqdiHHzqWQ5u2EairYVMZwfx1jac"
    b .= "lhRBqUwll6M0NEJlrAhaGoPSCgzzlQ89SyCeMQaKW0WMHjU2TriEDnYMckNQGNbYDsKvIgun/iAAxa5d53Sx6HO/Z1BoC9hjJ37bi2c3mjntrZpaSVAeQx3e"
    b .= "jFh4A0xfiSyt56F/fYqVlyzjkluvZHggxv/65IfFrIVzyfa0UMiDzgXYMYmbH+EfvngfJ46eYsHyBdzxK28lEA5CN5VihokjJaDVVvzln36F3FhNyDjo2Zeh"
    b .= "LQeObAbPNbaJVgitxqmRSBUjwHcVqc4OFi6byfO+Ql83G3F8J+LoTpAKbaWolgOqYydBHW1cQITzGG2JkBI6JqE7JsOezWZkn9gJM1aYz12z0YEHYwNgOUY6"
    b .= "9cyFsVMm8OOkLEaOPBg885VHzsf+Qed+v4D+/oA191res9/YIooDX0E6FonWADtmrNojW9HDx9BTV6A7ZyAk/NWf3cPBbXtp70my4PKLsFMt5EaDepCmtVXw"
    b .= "g289wOOPbWX1zZfhuVXcmm92/qARMlGBQgnozEq+/mf/wKaN+5BOgJ6+HN0zH4b2oo89F4alvbrIqK/boxmXuhFS4FUV2alTWHTRLKzAQ8+5FHHrB2HJ5VAp"
    b .= "gSUQLUlEawbR1opob0N0T0JMnwsLr0BfvQZ95RpYcSvMvwRqFQhqcOI56gUz3fMglQWUsfh3PAhuSRNLCsojNWf4wG+BFlHy7VzS+dkypn+NYu1a2XJ81ydF"
    b .= "4fQpnIRFqsOYum4F9j8OCPTCGxEtrRTLNT5z11+w5+kdxOPgmY0BUNosrVYoaW64fTXLV87lsR9vwLYtnJhEhWsOKKXxvAArIckmNV/93N/xwPefQiYkumMq"
    b .= "zL0O/Ao8/xPQJm6QaU3StHLjuEROs1cghcCrKRNavmIRiaCE8i3ommVO9Gtw5VvRr/8IevW70avfg772nejL/xssvBbappg8fm4EFl8P0+eZ/EitCAO7jY2k"
    b .= "AuiaA3YiDPsOw9gJhR2Xdu7k/3X39O9hTb88H3sJn6dNo4Rm1y6RP/7wiMwf/yi+J8h0KuJpIwVO7YNDGyDdhVpyKzKVJF+o8Om7vsRD93yPdNwn2WKhkHie"
    b .= "sa737tzHomVzWHXlCv3dr/0LZ06cQtpmdW5hC9o6LcqnjvPH//uz/OBfNiCTFrqlE5a+wRhdux+F0VNQDZh76XImL14AlSoiLAppztxF3406UAit8V3ITu/m"
    b .= "stuvoCeZg8M7DLOUgpFjCKEg0wmJrInilYsmgueG+yQY/xRWvREy7eacwhkY3G/m/AsJXX2GJUIqaiVLnNyx3d/y13/E6rU2/Xeec+ZHz3n+KNz4UFz6sa/o"
    b .= "7gXvp5b3OXPQRisIXMSSm9HTLoL8ScTOh9CFUfA0i5fM5C3//VYWX3oxVjqBdGDPln18/577Ucpn+aUrecM730CAMWJyp87wxEM/4/vfe4xcroqMa3TXLFh0"
    b .= "CzrZjjj4C3j+Z2jipDM2N33hC2z56j2c+NnP6bh4BUt+4w+pVXR9OEQLVghpYyfMZic6P8rYjo0Mbnqa0UNHqJVr4WINGCYnE4iuaejeudA5HVIdgDT2hu81"
    b .= "DLxYCoqn4Wf/aEa/X4XJiyDTbQo+LAkDu6NtzEtW6fSvBvu+/z1Wr7ZZv/6cbyJ5fgEAgjX3ykk//0xicO4bNum2qYvInw4YPWaZpWQ8WHwjTF0B1TwcegI5"
    b .= "eABVMYWlc/omc/GlS5i7ZCHT+2bS1p5FeT5KwMDxU5w8fJRntz7H1q17GTuTh5hlyr5nrELPvAysGOLgk+jdj4GTJm5rLvn4b9C6bDnb/+TznHxyE50Xr2Dx"
    b .= "b/4htbKRNFoLrLg08SvPp3p4J2c2PsHpZ7ZTGhwFYUM81hT2C0vflDbPoxUkEtA+CSbNNqoi02WCAiowYEmk4PBW2PIQJFuNGpm8AGJpSGZBB3DgKWMDBH6F"
    b .= "3MnVHPrhpvOxpfz53jpW079Tn2ZHyUn33enbiQ06051EeYrcgFlQcuejpmpoxqWw4BZU5wHkie3o/CAHD5zg4O5jEHsUOxkjmYghhYWvAsrlGrriGkUds5At"
    b .= "CXTnDPSsS9FtM6BWQOx6GH10OyLRgq6UWPym23XX8uXCt0DG4o2au8BMCoilzexe78wxhn/2FKc3P83IkZNoT0MsjkilTfwhloZUOyTSpk6/WjAvr2KuGSg4"
    b .= "fRwGDptcSEsH9MyESXOgbapp84JroDwK+7YZt+/0Ppi80KyzlOmGqUsFJ59TxNJJkem+PzHtxssrx9edhHOzTHxEL8Pm0esUa+61vP47n7My2fcqO36fbu01"
    b .= "Qzw3IHDicGADjByHvqugcy6qfSaMHUUOHUIUB1HVMr5bo1ArUfe1bAuZzSASrajsFNSkeZCdZm55ahfsWY/OnYFYEq18SKR49kePimMbtzDzhmvxCmMQ7t6d"
    b .= "bJOIwQLFLVsYfPpJBnfvwc1XjIh34ogYaBlDpzqMnncSjXi9k4R0h/nuVaE8ZhjrlqN5fJAfhbFB2L8F0m0GDPGk8fVth3pFwuk9gmSLuU66C7pmS4aPejrZ"
    b .= "NrXqlf8P8BFWr7ZYv/6cAeB8q4AGhfaAXPnB31Y9i76A1B6lEZvcSRPS82vGL568ACYvhmxvPYJINQ/VPMKrGvEopRmFyXZItYGTMrp07DgcfwZO7Qe00bFO"
    b .= "wozSIKxM8gKzNVsqCQpap/bQu3wRJzZspjg4BBgRLyQgbXQ8A+lOI6ojtaUCY8xaMXOf6JgQps2E9ZDVAlRyxuKPVk5XKoz3Y/x+J2b8V+lIgppZmGDmKnMv"
    b .= "IeHEswG+K4Rb2M6z31ilG8tYnBN6+QAAdRBYl3z0j4POeb+LUB5exSF3yjBZ6/oOI2QnQ+csaO2FRGuYVLIbKVMVGNCURwzjhw5D/rSJtFmOsfyzU83oDFwz"
    b .= "KksjCN/MrNHhLqIEyuzxHouDY5mKdjsc1al20xYVGAZKG5ItZhTHUiaxjzD3rJVDhhcazJaWYaIOzP8rY+YcFU2e0cbNsONSeOURbac6CGqKRKtk0nwjRYYO"
    b .= "+dgJS5QHf6Sf+6c3sWaNdTaLQ0+klxcAIKJNDqxLfv3Pgq55v4XyPVA2bklQHDL2ANp0ktaG8U7SGEhOwnR6EBjJ4JaM5ex7jdFnxwzzWieDsAzzhTDHwcQh"
    b .= "yiNGVHsGDMJywLLRiawZ7fGUOddzDfOcJGQ6TLDGjlZlUQ2/UYj6HANj6IVSq1Iw9wiM1MJyqEs7syqIh5N2xMjhn8SOPfNBt3PG93W6azluyQVhIaTCjkm0"
    b .= "sqzcwVuC/Q8+AmssU4V1rhjy8pNgzb2S/jsD65KP/WnQNfcTpuJDWThxU5eVG4BaIXSfgoa+HZexAVPIbxnGx5JmxGa6TEdH/ncqa35XLYbSwQ4ZoQyAvKoB"
    b .= "ViwdJoi8cKFLaeL1mQ5ItBjgNbehHjVqKgNGN8AQbf3mu+betaIBhleLfuthpxwxcvix9r3ff/PIyP58ovfqGbWOOT/Wqa6FoAwG/Aoif/z31P4HPn8+vIBX"
    b .= "AgDmvhEILv71u4OO2WsRWuG7EEtKbMd0lFsyYtCrNlysqNnSMqMxljIMchLmX75rGJhuh+yk8Hiok8v5JgNNheCJVEoolu24AU0qa0a+oJ41HLfW+4s+lWgA"
    b .= "gfBdEwYSNAzshfKYxnICrLgtR4/8cNLTf/6OAShHfn42O6O9NOXKDwTSXolSI1b1dL9/6KePnw/mhz35ilEdBHLFBz+s22d9WceTEr/qI4RtmBMmvupFnaHe"
    b .= "jNbKi9aOCzzzAgOG1h6jq5tr7KKRqbUZibVSw1IXIePj6YZuj2LB9TLtCbHCFwsdjktNhhkKyzF6f/AQeFWFHQdhSWvk8N//4ea//Mg6hIJPRcz9N1y888P8"
    b .= "CS1+hSgyDBe+52bVPfcenemYjF/20dpCSEEsFTLYberwSAyHlrIVMz55Mmv8aKCxxk4TNTO0PoNjgkEdTdCImB6tGzf+pPBdTPgc/k9ro5YEJss3chKE8HGS"
    b .= "tvDKWGPHf9ff+jdfQJt1XpgIpdWrLXp+XTO4U5iy+3On8yfSKw8AqIMgPnP1LHfalV/VLb03oGoa31fEU1ZdlAdeaByKxoi2Y2aU1UvQQ1E+TkdPZHI4Oic6"
    b .= "UxNH8X+VdKRWLCNhho9BOadxEgFOwhaFM8fk6IEPBju//eMwtRuh7RWjVwcAgCb3RtiXfPz/BJmeT+l4xsIr+6AtWroF2ckQSzSWo4+oPgVHvAgTmz/rCR+b"
    b .= "Rm/zrpMvgpkX0gQ9L6UZ9X4NcqdMKZfAx0naaBCFk/cn9//8o+Uzm05FgP/Pd875o1cPAABYK9F3a4TQ9pI7rw7a+v5CZ3ouAQVuxUdIi0yHoKXLGGjNiyeJ"
    b .= "F2N+9P3FuKkbzJ54Xh0cYsLPJ6JDN3x9r2aye8VhU8blxCV2QojS0GkxduL31Y6vfhXgXPvxZ0uvMgCEFI6Q1WA/cdFHPx60dN2lU53dBDXwaz5gkWoTJv3a"
    b .= "Ehp3arxUAF7UeKvTRN3ddOwFAGhiOGEASYZuYa1kpsCXxzQqMH67kxKimteyNPiV2MDmtZVjT55krZasiyb7vXro1QkAwFi+n1agSU67Ymq19/L/TbLjQzqZ"
    b .= "TaNq4Ls+WktiKUmqzYRqY4mGpT8xblCn5lH9IsZcZChGNeZ16RL69loZMV/JQTlnJmwKobBjNnYC4ZahMvYja+TQZ/zd924AOB+lXOeKXsUAAJoihwCx2bfN"
    b .= "97rm/waJ7Lt1qq0NAK+iUX5g0nlJSaLFeAJOMgwdRzWUTWU+zcyOGN1sNEZBpmjiWBR5rBZMUMetKlAa6QhTDmwjajmfauGBWP70X9Z23vMzgFeLoffv0asd"
    b .= "ABHVYwYAyamrp3mTl747SGTfTTyzTDspY/37NQMGpQR2zLycpMk42nETBYzyCVHoti4JwvyCCsJp7W60voHGr2kCX6OFxrYs7LgwxRw1RDV/UFbz35P5gXu8"
    b .= "Pf3PApjSbThfvvu5pNcKAEJaK1mzRERAWAPWA8vee7WXbH+7cjKvJ5aYr2NpTILGi7J0gZnKCwhEGDsQ9eBSJNbNqzn6AwizEqV0ws0wQPgV8CrHpFf5qVUd"
    b .= "va9z21d+MgBl0zwt2XWneDUZef8RvcYAEJEWrL7bYv2n/Ui6LobYocXvXOml2lcHTuYaLHsFMjYNJ2FpyyFaFrYRHZzg9gmBqccLgaEVQnngVQNUcFwEteel"
    b .= "V37CruZ/3vLsg1vPcKZYb87qtbaZIPvqH/ET6TUKgDoJ1qyRDC4WE/3qmZAYWPrOWQhnvrIzfdpJzNKWNRVEp5Yyi9ZJrRrhO2GJMlqNSa2GVOANCL922PbK"
    b .= "B3GDPb17/unIEaiOu/Oaey3oj1boeNXq+P8/kYC1ktVr7XDljH/vxOaP/7n431odXnuN9Z85/bVCvzQP8iIkYK1gzS5R3+GsZ4lm8U7Nuk+/iKhWgrUIdvWL"
    b .= "+sobPbu0WRJ33avOfz9X9MsMgP+I/q0MzwW6QBfoAl2gC3SBLtAFukAX6AJdoAt0gS7QBbpAF+gCXaALdIEu0AW6QL8c9P8BPNG/s9XmZ6cAAAAASUVORK5C"
    b .= "YIKJUE5HDQoaCgAAAA1JSERSAAABAAAAAQAIBgAAAFxyqGYAANK1SURBVHic7P13nJ3JVeCNf089zw19b+duteJoJI0maUaTs+0J9jhhsA22xoCNbQx4CS9p"
    b .= "gV34wSIP7C7vu7C7wMIuLMGsAcNaJHvAARszyZ4cPEEz40mapNRS5+6bnqrz+6OeUM9tGfZ9d7E0po8+rXvvE6tO1cmnTsEarMEarMEarMEarMEarMEarMEa"
    b .= "rMEarMEarMEarMEarMEarMEarMEarMEarMEarMEarMEarMEarMEarMEarMEarMEarMEarMEarMEarMEarMEarMEarMEarMEarMEarMEarMEarMEarMEarMEa"
    b .= "rMEarMEarMEarMEarMEarMEarMEarMEarMEarMEarMEarMEarMEarMEarMEarMEarMEarMEarMEarMEarMEarMEarMEa/L8DOdkNWIP/YyCwV9iz34/p0V3F"
    b .= "2E6dpwDs2qP/6FP270vvfzy4f7+/b98nXDpl/vHnrMGrAtYYwKsPCkI/ukuYOk/Z9bhy883uH7ghp9gTDfj/a2reu9ew/zzh6OPC1H5l3y6Fm/X/y6PW4OTC"
    b .= "GgM49cET/HUYps5T9t1kT3ABu9evb748fNmoGzttx8qKDtVGR8/u9uwojeFRqVRPs1abalVUpIoAJjaIijoUdc4oDlwiIlbQo7q88HIU0a3Gdnr54KGnG8PR"
    b .= "YnX66Rc3d5fmHz3yyPIJKX3PJ6KCKexzrDGEUx7WGMApCXvN1yL4vWD+y85v3bTcnNpJY3CXqw9fYOP62aY6sNOZ6ij15qBGdajU0CiGKCIfZhHA+E9NFYZc"
    b .= "NZBUVbDgAFVELdge2m1hesvQaS2KS+a113s+7i29SKf1OL35rwx0u0/ufPSjLz0AvVI3MoZwGw6+toayBicP1hjAqQJ79xpuxXDbLySh4LwO6l85731nd0a2"
    b .= "XG3rQ9fYysDFWh3cpvWhQWpNNK6kVyqogjqHoDirqKYjLKAq/rnZkKeGgUh+ezAbigYYAyoGEMT4KyTyDCTpId1lpLPcprNywPRaD5nlI3dHS7N3nXnsM/sf"
    b .= "PXIk0BQErvv5mOtx3LxmLpwqsMYATiqkkj4gegGa533XuZ3ayJVucN31NMdeq9Xmdh2aMFod8Lc5C846UIdz/jbnDKKACCKKqnjilpzGIZXymVMgdw5IqhV4"
    b .= "JqIZMyl5DyA9CSJemosoJhKQCGMAA70OsjKLtJdeNJ2F+6OFw5+vLB+/fXn/H+9fxQzWNIOTDmsM4OsPwp5PmNBxJ0Dj4u+5oDey+VuSytA7GRi5SJsTsVYb"
    b .= "/qRLAGdxzktyQXCAeIoWBIymtC/k4lXVf1EFl/6hfbI30ARSC8ETs4CR7BU5cyB/RPoQ1fw/xCgiipgIiT3n6bSQxWPWdJceNq2lz9XnXrzlLY/+7n37wKb3"
    b .= "C9d/JOK2j1g8B1uDryOsMYCvG6hw3Ucibrs5AY/4oV17drbHz3p7Uh36Dh2avERH1huiKrgeOGtRp16yF+q3iKSEntKiAxILPQtJkhK5AwNR1VCNhQhDXK9Q"
    b .= "qVWIqxGREVABUU/gqlindLsJnVYX20tIEkcvUdRmNGkgjiCO/WfkmU3IGFQz1uPZDxiHMYoxMaYCTpH5g5ilmcdNe+4vqvPT+5Yf/e+P5ija84kI9sG+fasc"
    b .= "nWvwTwNrDOCfHPYa9pwnmTPv0o0bG09t//a3tusbP+iaIze64Q114pTo1SY4l9rbUhC8kcKMdxY6CXQTEIgrQqNRZXh0gJF1QzRGmjQmmzQGG1SaTSoDFcQY"
    b .= "qFTRKEIiQSL/GP98/3jnwFmFbhdNLK6bkCy36XSXac93WD4+z+KxJRbnWizPt2l1utiuQmQgrkAlgth4PmUVnCu0kMyuMMYRRRGmKiQJsnDUsXzsrurS7Meb"
    b .= "xx/+1Mwzn33Zt0qFPfsM+25aiyT8E8MaA/ingr17DXwEbvb28th57zlteXDbe+3ohu/RkU073cAw4MD2EpwNiN4LezFey6dnodODXoKJlJGRGuMbRxndOM7w"
    b .= "xnEG1w1THWxiGjXUeEK2NnMTpNq/C7R/l5n76n0DCppOAxGQ1JQX8bRtouDP+ftcq013fpmlY/MsHZll7tAcc0cXmJ9vYXt4hlCNoRp5DcM51OWmvm+JMQ6J"
    b .= "YqIYum3M/OEZszR9S/3os7+//MTHbs+pfs8nojVG8E8Hawzg/zjsNez9SE74jd0fvKQ7cdYP2aHJd+nQuhHiKl7EWkBNZnz7CJ1BRb10byeAY2S4ztSWMdZt"
    b .= "G2fstCnqE2OYRo0E6CVgexnBK6KZCa8YEUwWAcBr/CEFZQOfug1z61vzizR3HagqNmMU4jWIyEBU9YK/IuDaPbrHZ5h/cZqjB45x9OAcc7Mtz3iqVahFvo8O"
    b .= "1IVmAoqJFBNHIMjCNPHy8VtZePG3Tr/n1/7qGegAa4zgnwjWGMD/MShUfQFqF33wmt7I9h9zwxvfpWNbDFhwqYovGH+PIJFBRTzRt7qYyDI12WTdzk2sP3sT"
    b .= "g5smMY0aVqHXhV7HE5BBiUQwBkzq+HPqtW+vgStWhY71xJuG9gkpKPTxG7wpkP1FCBUDRpTY+PfkPkLAqXq/olMcApEQV6BW86kH2u6xcuQ4x545wqGnDzL9"
    b .= "yiy9jkK9BvWKV3acRQteoIhxRJHBVERW5pHZV56ozL7ym83nPvWHMzPPLABrjOD/MKwxgP998F791MYf2P2Bq3qTZ/+0Hdn4Dh2eAk0yh57JVXzxBKMOWOmA"
    b .= "tUxONDjtvE1sOncrjY3r6FYM3YzgrcMAUSREqbfeWqXroOM8kXcc9Jwn/kxy94f6+4N62bEMNPxM78+ihka8VhEbqIpQjZSqEWoGYqN5oCBxilPPRaIa1KpQ"
    b .= "AbrHjjP99EFeevRFjr48T4KBRg2JI7CZiZA1GJt6MSO6bczcoefjhRd/Y/DJv/hdzwgE9rw7WnMW/u/DGgP43wEvjSzAxPnfcc786Bk/bcdP/y4d22KwXUWt"
    b .= "Q9V7xtQhqVGtnR6stGkMCFvO2cTWi3cwvHUDWq/QaUG34/N54kiIjCBAotCx0LbKSgIdqyQqeTjfE6nkeT+iWsT2kVzVD8OA+TGVVZxAUDS3E4rQYvgnKEag"
    b .= "KlCNhEYENZNqDJJqCQ6cCCaGegMqKK2DRzn4yAFefOwVZmdWoFqDAZ+hrM6m9koa44hjRSqeEcy8+Gzl+IFfPuOBX/vofuiyVw03f4S1XIL/77DGAP4/wV4D"
    b .= "H1EQ3TR0zsT07nf9lB3b8sNubEsDcYqzDtUoE71iDBoJrHSh3WHd+iF2XrKVDbu3oWOjdHrQWQFxSiWCyAjWQVdhpaesWGhbzwSUQg03UqbaPJkv/xIa96HV"
    b .= "n8laCbSC7FcR40/DEOWuB5oBCiqpKaD+SUYgFqgbGIihHnlTQtNQoyJENaHegKjVYebJAxy491leenEOJxE0qz6XwWapygqqjihyRNVY2m3Mseceqs49+4vt"
    b .= "B3/7LxXWzIL/DVhjAP/vQLhub8RtNycCVC//4e9Nxnf8Gzu5Y6sXeYnNJT7qCd8YWO5A0mHr6WOccfVZTJy7jaQS016GXkeJDcSRoAotqyz1YCmBTjqlTZqo"
    b .= "Z4JmaOatyx19AdEWqnRuAiihFzCjYk35QzENVBRR8fwi0yLyt/p7c1aR2QqhFpEyKZsmDRqgFkEjgmYs1CJvLvSsosZQH4SagYWXDvLCl5/iwP6D9KyBwbpn"
    b .= "BEkm3FNGEEcOU4tleQaZfu6z9YOP/P9Wnvnzh4CSRrYG/2uwxgD+V2HPnoh9f2ZBGT777Zctb7zsP7p1Z12r9UGwnQR1kSd88YRfMbDcRTpdtp0xwRnXnsPw"
    b .= "zq10LbSXQdRRiTxJty0sJuqJPk0T8s69TIBrHqojDd9pqr8XRoC/LodM+1ANzhTX5dI9ZyQSELT4N6ae/zxcmLYncC+UmELRhkKzyPIEM62ibmCwIjRjqBhv"
    b .= "IiQKUV1oDEBv+jjP3fkkzz30It1EYWjAmyMljQBHXFFMJZLjL3fNzCv/pfH4vl9aXHzyuDcL0LWswv81WGMA/zjkUn8jNI5d+ZM/Z8e3/aSbOL0CicVaQcSQ"
    b .= "2d9xhLYTaLXZumOMs19/PsM7T2OlA90VJRaoRELXKYs9WOxBy3qCi0QwGRFnUjUnLi9381+aJgmVyLFocvG1IOSy+l98k3BBUKA5hAuFtPzUXFM4MTsIQbNm"
    b .= "AD4K4VLFYjCGkSoMxIKzStcpUc3QaELv2CwHbn+Mpx94gUQiaNYQ530jQfsscRxhwRz96gvR8ed+Onnot/7UmwV71pyE/wuwxgD+Qdhr4BccKLUL3vf63sTu"
    b .= "X3UbztpNJGATC0Q+cwYkNn5yLraZmmpw/hvOZ2L3Gax0oLPi1fwoElqJMt9VFnqCVZ92H4UquGpJo4ZQpma/+gkyIGkl1Mb7IGMkBQOQ/qBgzniCt6VORU01"
    b .= "howRle8vWFSmWZTfXzCJ7G6b0nI9huGK1wxEnU9yrBoGh6Bz8AhPfvYrHHjqMAzUkVocaAPgY6LGEtViaS0RTT/5p5Xn7vzJ1stffGXNN/CPwxoD+Fpw3d6Y"
    b .= "225OLoXKI5f9yN5k/Tk/q+Nb+9R9vIPfGFhYYbAunH/DLjZfvYuOxnQWlWoEJhIWuspsR1lOPMojUyjK3j5PSTJQ7ynZ+f6L5OI4JPHA+C5dHzr7tO/q1RpB"
    b .= "P0NZzSQ89GsDiOSMq9QeTkx5GZPKrszyF2oGmjGMVIVIlF4CcVNo1GH2iQM8+bdf4cjLczAyiESpfyBTh1S9WSBRZKafOxK98uhPJI/9/h+vaQP/MKwxgNWQ"
    b .= "q/yTO248c3bzaz/qNp3/Go0jh+15l35mX1citNNFWh12XbKVs990McngECsLEKNEkbDYU453lJUeGCNE4lV3L8MKz3tIKiVCymz4QCM4AQWSrf3PiTm4pmQk"
    b .= "aMA7gmesemR6IIwNhKdWt/XE5/SEJwufgQTXOrxWEBkYiWGkJsSidC3EDaEZWQ7e/SiPfOFxWlaQoQG0F5RP8HaRJa5FsjyPOfTEHwze/cf/cp4XZzOG3tdc"
    b .= "Yc8eU66f+M+rmtEaAyjBXoN+RBHR+qX/4jt642f+hl1/5jjaS7AuzpbJigE1Ecwus359g4veeTmDZ2xmaRG0q1RjL/Gn20rbpjn1BCKv9KWgyIJ4U1s/uHaV"
    b .= "K2+VUU5ZlBeOfn+63yzou1+ynIL8huK+fvU9vH91M06gmYTvDH4okpoW/v0hw7Lqw4mjVRit+bBggtAYFXR2jsdvuY8D+w/CUNNnUyaBgFerxFULUSwHn3gy"
    b .= "OnDPB5Ln/+pebxI8rr5w6h7+4YjBXvPPIb9gjQFkkKqJe8H8+6t+4peTjRf8S20Mg+1ZRApbvyJoJ8GstLnwtTvZ+cbLWKFCe8lRjw0dpxxtKQs9iAQi1C+g"
    b .= "IU3UMaHMS/8vEVKmHwfUmx7OroOyhA81hX8QAh5UurzfZMiYR/Dq7EvuMOxjBKEWEt4Tah6ld7m08IhIahKU8ZGZCYmDqihjVWG46jMgtWIYGoLjDz7J/Z96"
    b .= "kJUEpFlPmUBqCqkFYxLigVhmXmnLy/f9S/fIR/9biI7169c3lze+/rJu1Liy1+tNGq2sREnrnp954uOfuxncPwcmsMYAILf3m80LpjoXv/2P7KYL3qiVisV2"
    b .= "DBJ5UhDxKv/8MhPDVS7dcyXNM05jaVapCGCE4y3HsY535BmnfgldRTAVEJMuwe0Aznp+kq3t17Jw7BfspWNlOvuHQYKLT2iMc+IXBwwgizZoYGIUbSt8D6vz"
    b .= "hfo8DYpfFagKEvnEKMHHAJ2vXyBZAZK+5mQ+goEIpgZ8KLFjlcaIwazM85U/vZMDTx6FiWEke4d3EPqXVhuGbhd5+eH/XjvywL91zakrbG30Ha428joaw9uo"
    b .= "NtKKaQ5pLSHzh+6N5p78nt5zn3+MPPj5jQlrDCAl/oHtb7m8c8Yb/tStP2sHrpfgkhjxi/X8gh1gdolzL97K+e+8ipap01l01KqGFascXlZWuo7IGEzdIA0w"
    b .= "vQR75CU600dgpUO8fj0DW7ch9Tq9NtgWiEsw2QqcUMRDmUCLtbsnOF+EB4sT5Dd/Lfo/0YtCYe5f2+fnz5ogfcQftlPxYUIAVdQ5VCLMgGDqQNeRLM0BQmVw"
    b .= "GKlG9NqQtCFKktRDGrAC9VXOrHpGNFGDibqQJA6pGkYG4cUv3s/9n3uUpF73SxQBTOzb0+so1irLx40sHlqhNtzQ2hDgIOk5701U74SIYogGYjl+YKZ66LEr"
    b .= "Oi999jnYK9+omsA/bwaQEf8F3/NtnU0X/g83uW2QpJUAcTaRpRKjrS517XLlOy9n3aXnsDAPxilxBEeWHcdWHKZSoToIUQXc4ZeYue8uFh/cT+vYPK5nAZ9Q"
    b .= "U58cZGTXTgYvvZiB085GGwMkbXAtvIpgMqKTkgBfRZl9cCIvfvl82ZnX7zII78slfr8u0pcslDONlCmE5oE6hzrBVA1xE0QdyfNPMvvAAyw/9RztuSUAahND"
    b .= "NE/bTPOSi2iccS7UG9gOJCsgmoCY3GzyqxD9oqeBSNnUNNSM0k2UwXHD4rMv8dCn7uP4koNY0NYirMxAexGSLkRVR61pUHVpA6M8HpGrKQIm7lIdrEaHHvlD"
    b .= "++Bvv/8bOYrwz5UB5Cv44t3f94N266W/qaMbIGlZX8/OAIpUKujCCuvGalzz/uuI1k2yOOuIjbdFD3UMixWfwcbiHCuPP8zcAw+z+NQL2I5AYxCqFU/UeNOA"
    b .= "Tg9aK0CbxuQww+efxfDFl1LffiZUB+i2wbbJzQQx5mv61P5RT/7XOJYdJziXO+LQktIb0nyOvJJjMHyook5RiYgGIa6CPfoKKw/ex7EHHmH5wBFUq1AfgErs"
    b .= "n9Hr+dVPdGlOjTBywdkMX3wZldN34uIKyQq4tiI4XyRF/Fpq69cis6kRMTIsxL4SOsceepg7/8dt9BZnUdv1tpeJvTmWNTLogRgDxuCSJO1P5K+pNDBL08dH"
    b .= "2vfvnH3gC/Mn7vCrH/45MgBhrwo3i6tc+kMfSTZftlcHhy1JVzDpqncRL/mPz7PjnCkufu8NdLROdzHBIvRMxHwFNOnRPvAUC/few+wjX6Uz24L6IDQGvNng"
    b .= "nHdGhRQkxqcKK9DtwfIyaI/BDYOM7D6bocsup7rlTGxcwbbBttXbpiavEtbnyV8d489PBd+hL2kndPT9Y1P7BOcLrQSfmKOCqXtpH3faLD/5CLN338Xs48+T"
    b .= "LCUwOOITeUT9ij/ncseBmAjF+JoIKysIXQY3jzJy8fkMX3wJtQ1n0AbsErieRQXiWkTUgIqDqfkXOHb//bx018Mcm24hjbqP0khUdDJgaMYY1Aiu52BlBTor"
    b .= "VIYH6VUGSKssK9WGmJUZney+fNHRez72CHv3mn9o96VXK/xzYwA58UeX/+hvuq1X/qBWqwlJN8IYQdIQHwKzC1z6+nM54y1XMTsHTg1JHZYEWseOsHT/3czd"
    b .= "+xALr8wBMTSHoBojzublryTNqc8LZ2bMhVQbMOInvwLtLrSWEdOhsWmSsYt2MXjRJVQ37cBFEb0VzwxELRKlpQVST3noaBNZHWMvuQ20fCyX8PRPhoCFhG6w"
    b .= "4GVqHcQxcRMqVbCHX2b+njuZve8RFg8tQTwAg02ftKMuJ3pR/O/SyKS4iVJ8tDrQWiaqOka2b2L4qssZOO8CZHgSVYiPv0zr0YeY/8p+jj97GNcVaAzAQD0l"
    b .= "4oLiBcFEgkrkJf3yCnSXGR2qceGZG/W6118kiTH80n/6axgZR20CcU1Nd1kGu4euXLj79+79RjUD4pPdgK8jCHtV5GZx5qIf+D277eoPUYl79Lqx98J5L7Qm"
    b .= "lnh5kav2XMn6Ky9gfgEGRqDV6jH7xGMcufseZh95mu6S9UQ/ts5LYF9V00cAIl9Ez3W7nnIyKvNeMf+1EnubNkkL91UNMjCKKiwf77J8yz2Yz3yZwS3jDF9w"
    b .= "HoMXX0pj/TZsFJMsg+s6BOfLiIXxPTIGUzCHkJZLx8qnVqErh4CD+BIHgqkZaiOGOPHSfvr2LzHz2AGSJPJ4mVyPqEOdRa33K5g49mE8l3inZ+DPMCkDcL3E"
    b .= "46tWQRoTWAczBxaYeeKTVEc+x9AFZ6HdHguPfJVkJYHGMAxOeGFvXYn5GiOoiXGJw84vQa/FutEKl166kSuvfgPbL9mtwxs3SDQK933uPtR20+pKmS/EENcq"
    b .= "xSLMb0D458IAvM1/s1hzyf/1+27Ha76byPTodSp+lxv1Uqrbpd5a4cbvfyOjl2yjPQ+y8BLPf+5uXrz3ceYPz4GpwuAoMunjemoTT0RGMCby5beWV6C1yPoN"
    b .= "oyz2fBagN+gBtTRxujw7J9ZVYHgQU4l9GYEsjl2LkYExnFMWjnRYuOVOos/eTnPrekYv3k3jggupT52OYugtg3YdiAMxhbMvoN8wRJf79kKesRpbuZQXvPRW"
    b .= "VdTExEMRlRrokRdZ+OKXOXb/YywdXoSo5gkx9iWHNekCEEURTgza6WJn5qk1hMpAXZd6aT0zfATEtdueOzUbRJJubJT4rQKkUUObA3R7luP3fNV3qDGCDPod"
    b .= "itRZNPFtjSKDisElPey8l/STo1Uuv3I7l129m3Mu2019wwQdYLGNvLLYY0gNNq2ynNcoU+f3Y/AFDL9h4Z8DA8gdfnLxD/2uPeM1342RHkm3kjv7RNB2l+EY"
    b .= "vukj76E22uSFz32JA7ffzcv7XybpKAwOw/iUz1yznvBFwgnewy7OUqsmXLFrI699w+u58OqL+Vc/9Wu8eLCDDNQgilSPzcjP/Px3YgYb+uVP3yEPPPw8h452"
    b .= "oNaEZsPXxnQWTfyElHoFmhNYqyy8ssLCs7cSfepWhratZ/SiXTTOv5B43VYSZ0haoF3r74sCKoecqE+Yx9N/WTblnU9iMtWIeBCiTpvl/Q8z/aW7mXn8Be+f"
    b .= "GBmBiSkVdaLWoTbxBUkrFWyi2MUl6KywY/MgN7z1Um54x/X6x3/6RfnMLQ8SjY/6JKl2l0vOXAe2qw8+9orYqA7NQaRWwaA4az0xGpDhQfIoQ5IgRoiiCDUG"
    b .= "10mwy0vQbbNhrMLl12zlkivOZ+elu3Vw8zppAUsrMD+XIEBkDJXIYOLIayChcyVnBObECtI3CHyjM4Cc+KPd3/ff7I6rvwchJX4BHBL5LJ3JyQZvfcN2PfD3"
    b .= "X5BHP3cvc8dbUG1AcwIZwiexJD0Un9MvUYy1Dju/AEmHnVtGeP03X85VN1zO+M4dLMfQXnZequdUJQIOadRl2/UXctZVF/KBo8d56q6H9c67HpH7Hn+J49PW"
    b .= "185qDBDFPgXWmwkg9So0B7CJY+6FOea++ndEn/o7hnecxthluxnYdQFmfAPWgl0B7Tm/i1dkStGu0PHXT/xZHXGJvLSPa+COvsL8bV9m5r5HWDy0CHEdBseQ"
    b .= "YZPixa9wiiKDM4Jb6cDSPMNNw9WXb9fX3ngZZ15xsdjBBpUBJDJWw9oJLK1w/eWn8dYP38Qjtz+i93/pIbnnvqd47uBxtdGAMNjEVCqpieUQMkeewXW72IUl"
    b .= "xXZkw1idK685TS+5+gLOunS31NaP64oiSy1kYdZi8IVX4jgqOp1ufKJ9Jkm6zyLxNziFfGN377q9EftuSqKLP/xrbvtrvp9IethuhajiEz4ATTrQbdFNWnzi"
    b .= "N+6XznwLRkaQyWGvXlqLWm9TRnGMBdxKG5aOMzIoXHP1Tq6/8Up2XHY+MjzAXBteWbQgwlDkgoBTBobEOl1ecnJsPqE6OMH2d76BXe98A+97+Yg+fNfDcvft"
    b .= "D/HAk4dptYDmIAzUiIyg1uJ6PUC9R73ZxDpl9pnjzD7211SG/pahndsYvvg8Gmefjxlfh7PGM4PEpnX/U80gKBQi4KW9A1OPqDQNke3SeuoRjt7xJWYfe55e"
    b .= "N4LBIZhYl9r2XgIbYzCVjBkug2tx3umjvOE7Xs+F112ho9s2yYpDjy1B91iXDVMVTL7JaBZ3Nywvd5hOYPjiC+Td11zA22dWeP6hR7jrjoe59/6nOXK0B/Um"
    b .= "RLH3onTbkPTYMlnj0mu3ycVXXaA7L91NY2pUWorOrYCdSSQyXtKb2OT9zUCz30KRPVgCBXVrGsCrEtIkn/jCD/9re/rVP6KVagJUqNYh6cDiDNKaQ3ttQFhI"
    b .= "LFQHMOub3tGV+J2ujRGIIlwvwc7MYehy4c5J3nDDG/XC11xMc/tmWbQwvQw6kxAbQyUSnDGos159DfVuAUQwkSGOI8Q55udUZhHi8fVy0Z43c823vZm5517k"
    b .= "gTsf1C/d+Yjsf/4o3V6UMoM6kSou9T8ASLMGgw161jKz/2VmvvI0lcFbGD5rB6OX7Gbg7N2YiXG/c9gykFhPREbQBDSKqAz5uD2HDzD3xXs4/sBjLB+cSz35"
    b .= "E8iQ+PBd0oPA9HErLVhaYmTI8NrX7OSNb72KLRefT69ZZX4FOTTriEQlNgKVKF0UlUVG0vCC+gzKSKC11OPQikHiBpuuvUo++Iar+M6jM3zl9ge47+7HeXFh"
    b .= "mZq1nLvtdC655iLdduE5UpkY0rZDFldgbs5hcGKMoZJmBJ4oyhFGQXKN3+crF+o/hrgx1fZrAvb/U8zSkw7fmAzguutibrs5qZy157uS0y/7v7Ux1KO9ENNZ"
    b .= "hvY8dFd80kpU8bvYqPGYUK9ui0mlvVXv0GsvsWXdAK956zlcc+NVbDn/HO3UI1lcRudnrN8dyxiIU+mUzS7NfPIZSM4MTH6JITLqfyeO+VnHrBhqp23l2g9t"
    b .= "5fXf/s06/fSz3HPHA3LXl/fz5IuHsaYGg0OYaoyot5GVHmCQoQbIIL2e4/gjL3P8/q9SG/s0Q2dvZ+jiCxg+ZzcMD9HrebM6rkGl12Hp8Qc5eseXmX3yRZ+I"
    b .= "NDQMExsQUmlvFWMMUomxicXOL4LtcN72MW58/eu56PrLGDxtEwsWDi8rzFjiSKjEgmqxmtHL/HRTwgI16kTFqVftK7FBVVlZUhadEjfGOe/b3sil3/pGWi2n"
    b .= "kTHUm8hKgsyvgJ2xvtK6MX6zYqJwCE4YDj0hlPwAOIeJjh58/gb444c4et03JK1843XKx2uT+lnf9pruGdf8vopzHHw0ptfxo2tin6+bx8U81xdVjIlwImin"
    b .= "gz0+Q60Ol52zmWvfeCMXXH0JlalRFrpweEWF5YQoEoljk8a1IZw9XrA4deWkdlAlDXSlznjNKn8B3qEVA67jONZSUWOonXM2b7nobN763T0OPbpfv/zF+7n7"
    b .= "gWfkhcPHvZ+iMYCpVBB1OKeo+jCbDDdBBun0enQefI5j9z5JbfwWhs/azsgFu4hHJ1l8ej8zX37A2/bVVNoPe3ODpJtKe4OVCNfqwNIi48MVfc3rzuC6N13J"
    b .= "aZdcIEkjZnEFFmcLZqiRL24WmtUuFfqqVoIdQQBEVfIARnbUiGBigUSZn3XMAcbvbIprOV+B2Bji2OQKRQ59ORLhEITvKDY8DjKFRECdUdTZdef/P9HlP/gV"
    b .= "e9t//btvxFyAbywGsHev4eZfsGO7vnnr/OT5f+6cjZh+VomqQlwNit8VYMQgUeRt2MVl6C6xc/Mg13/TFXrJDVfK5Fln0I1hdhF1xxKJIvETPE5DWFAq1pGF"
    b .= "2fK0n1JOffrp/MGQXRSLZ9LJaYQ4dUzZlmV6SZG4wvBlF/Luqy+Ubz2+zFcfeETvufNhuf+hZzlyrAvVJjQHMJU43Y/P5s+S4UEQQ6ebMH3fc0zf9bhfr+wE"
    b .= "GkOwbipdSefQxJcqk0oFay12bgmRNru3T3DD69/IxddeTnPrelmy6JFFhVZCJTJUY7/Lkap+Tcnr+VzfMAirpbN4xGpqNkUpo80gyhgMAZPR4tacv/e3IXiu"
    b .= "BMdXTQwRIemorpuKHZWPNyZfd9HKvn2HvtGWCH8jMQBh/37ZidaeHz7zz1ylsZ7WvKUykLp8VTJ272P2BmcMrt2BpSWaA5bXXrKd173pW3TnFReJjDRkvg1H"
    b .= "Fh0RShQZiSoRIdGu/ubnjaSTNq+Nm9YSyN4f5Tv/Zvdo7h4IFRMVyLYDrwggSnvRyZKCiZuc/vqrZdcbr+a9R2d56p6HueuOR7nvsReZnel6h1mzQRSJ33TY"
    b .= "WvwaeZDhBkjTe9TTdcra64J4DcRmtv3yLBOjFV77+p1c/9ZrdOP5u8Q2YhaWvVc9EqRiTLoXGGG0o5R2XFQg8nsIkMdeC7ypZFqRFjjNERtGMLQk1kuMIzym"
    b .= "BEVTCdrn29G/BFsznSzL2hQAY+i2rU6dPtU669q/2Hns0PXP7NmfsK/EO17V8I3DAK7bG7Hv5uSFK3/8v7rR7ZfTnk0wUUyWcqr4FNo4wvVcasO2OHfbBG/e"
    b .= "8zouuPYyhrdvZVGRY8ugxy2VSKhEkq6OK0u0XHJoNnk0n6bFeQ2pvKQIZGr/KulIcXn4ntxMiAyVVOwtLTgWFKLGGDvfdoNe+M03yHe8eIQn7/0Kd93+IA88"
    b .= "8TLLrTQzb6BGZNKtC4JUWcX5rLlKBdez2LkFxHW4YOcEb3zDm9h97WUMnLae+S4cXVFM2xIboRKbElHlZNtXNzxrt2Tn894RcoZckq+S2BlWsx2OAsme8Zv8"
    b .= "KX11EsNnZEy2z1LLcVzmyKXvEa6X6KZdVz1/2Tf9F/b9+oe/RnmxVyV8YzCAdEDqF7zv2zsbL/ywLh/p4XoVTEw+NSNBewl67BhT4w29+oYzeN3rL5PTL7mA"
    b .= "XrOq8yvIK3OOSByR8dvfhnYiFLai6ZvOmT4fptn6yexLXpXWAvhdPvyOmqvkiJdAoboaqqhZVd5sEpvUc44NIgmT6zn/3W/i8ne+SReefV4e+NJDeueXH+Xx"
    b .= "Z45IYtNIQjUu2iP4/Ibj02wYH+Cq15+l1735Stl8wXl0BmIWlmHOOzollnTlHEW788pESlHROD8vOfI8gStl4ycwFDSXzQHOi7Ii+X0h8fYzjJLpoX3IC+6j"
    b .= "/D3frFi04Cr5fQ5sL0bintu4+/sq59x0Z++2mz8G18Vw26ueCbz6GcDevYZf+IVk3a437ZyZPPe3tD7omH8pyiWu4heYLC5x5lSVb/3w29l1xSU0N03KsoVD"
    b .= "SwrHEqLIUI0F1ajsTILSPM2U25LkCCZe/+Q6kclAWlK/cA9kP7R0L0iZqKSwXPOS/V70+Y1DAe055mccMyJS27qd15yzneu+4+0cfOoZHrn7K9x+51d59ni7"
    b .= "tBx351SD93z/G9h22YUMbpqQhR4cXFZkJSGODZWKyYktjGgq5e9h//MS4VkbA0lfdFLK0jZjtKs0Iw34BDlTKGkPaPDuPrNM+8chuDajdZHUS0lwd/Bpu7E2"
    b .= "R12y8eL/MtQ9fNfic7c9/Y2wQvDVzgCE/fsF1Whm/LKP2fVnj2DbvoZfSk8mTdPdtbHJL/76j+nyulGZn0fmjjsio8SRQWNfn8oFEicnwb7ZFMzlssqenyvu"
    b .= "VdXU35ff6ZmFZgW2sjP9hbszQZRJz1DPLiQquVURhNlEkDiiAtiu5VhLxUUR1bPP4Zteew7nXfggP/ETv4tMbcCg2HaHsy49nyve+3qeeRmWZi2x+P38kCjt"
    b .= "Z9invu6ERUACLJVV6wIvCjjnsoqgZJZ/l3yBYx+OC7xo6Z0BPhHyvQjU+1gFsgWenomKZ94u/R4yMFWwpc71fQcQI9gVpxvOHF7uLP3Rzuduv/aZ/ecl4dC/"
    b .= "GuHVvdLpur0R+/bZ6kUf+jm7affVuE6Cinf6Sab6R+jCMtdfu5vuhlGZPtTFWKUS+3X5LqUkzSZfqsNnkzA/3ie9yqT6D9mwWmIgqfSWUItQhWAHPE8k2aPz"
    b .= "o1I6n83PdE1gSQKS3U9ElDKDpJVweNqy2O35mhdZG0XodnrMzlmM9d58TBG7z9VvSI95B0ZWtzTz+Pf3PU+l1+Jc1ke/7lqAzI+gfhFV/oxsPAqXYLHiUdK+"
    b .= "ShD682sWEgdSFYYHDYNDBiK/yaqPTEj+fFUf/FAJ8allos9subQsnO+YRLhO4rbsvuL5i77vF9l3k+W664K84lcfvHoZwJ49EbfdnDTO+dZLehsv/DmiiiVJ"
    b .= "Ir/CLJ8ZfvCM0O2h3R4aRZEvMommhOMlv5fWfpdbl84MhfQYuf3qUmINJ3U+sfCEmB1L1EudEjUg6YQsGEuulgbPIXhH/p4+RuOywIYWTETz9oJD8/YiPgde"
    b .= "RPIXZaa4MQYTRSkuAklLQeA5caqm+Ar6nWkqQVvy+/v+0kFJe1TgJUp1Ii3hWsv4J+ibZnj2OOg6GBkS3PFF7vzis3rnZ57CzS9TqQrWafqswEGbvTr9GueM"
    b .= "P+tEmhHobOq3SZueJDFGErfxwp+qnXnTjdx2W8KePa9aJvBqNQEE9nAd++I7Js//bR3dEpOsWEwkJ1jdkv/yhKTBYSl5sTKJEzr3+vTY4kTg7fKqpQTyquA/"
    b .= "Lifw7KECPu0+27eTMMSgpVdIufXFD9LZq1lB/czh6MKm9TW5dLMEYfUwIldiQuml+cP6NZzV6n/ZmClhMle1T7QZipJpY31MMPjMdxTK8gPS9vUcTA4JX/rb"
    b .= "J/mT215kyUWCtUzddYCf/5FrkMFBXOLfm+MoZzYZ4wwwFLTdbNyIW2h7TUDV39hri46u1976s//7uqd3XTC9a9dKGduvHnh1agDXXRex7yZ716Uf/lG3cddl"
    b .= "uG7iDdYMSi4gUMXiSCRVmbWQP17ia0nKZ9INApURcolTfC+kc/9n9m4pTSx/NlEVhycG3xbJP/N3pppJLidTldy/OxPiKhpoAS5lBC5Tj116XybUIIt35ywN"
    b .= "Cm0oVJFD7SN8b66J9OFL03cruloDCdvowEpWJi1Dk+TWQDY25fsUVcHiv/t2ePz0LIwNC3/z10/wO599gaVGk2ioTmVymKMrwn0PHaZWFxKnxbj1jZ3PUIzK"
    b .= "M0cEbIKevgPG1vk1EFFWYsxE2I51m3dvn7nkul/i5psde/a8KmnpVdjovYbbbrVjO16z1Y5u20tcdTibFvJMnUFBoq0Hzdac+DJ9BBMUzQku0wDyP5XieDoJ"
    b .= "Q2lGKvnzSUpIjKFcTEGKD28VhO/zJz3xlO3v0qTV1J4NzuXEmraD/P3S93kCSZf2IzQryPtcEKX2/RXMTgP89DEDTc0rSa/PHadCP4QmBfl4ZP+y0mpSMDmF"
    b .= "xEKjKRx45DD7bn2RaMMwYhWXZIMMAwMVejZ8HgWeS2Md6B2hwtbrwRln+6KiSpoiKeBcjMG69Wf/X/Wz33UN+/bZV6Mp8OpjAHv2C4gurr/mP9t1Zw35QnlB"
    b .= "3ejMduubYxZIQDKb8mv9FQQnJdszm3RlItfgX1lTQIum5BMrnWMZ0ygkZPaXSbagPfhKu5mG4NuT7TYkAbFnx/1zoSB2l1Kyzetwpnekk754VyFhswhGvyZQ"
    b .= "LOwJ/BE58RfEmrUFxBfXSaV/xpAKJu0fYp2vEphtApLtppQ7OVNc5HhSJQGqTvmzLzwLzTratajxuO1NL3Du1iYXXbyZ5WXNK5CVfBeuwLOfQSZwBqajbi0M"
    b .= "DCA7zoJuyzOCrO1JCx3dQndy168BlXSqreZupzC8uhhAuhijed5NN9jJnd+GOL9FN5DWikZqVWSgCjZcsyGFJKNvUmmmfmeEXkzmXAXvI5BQOmfSzhN92SOe"
    b .= "zn9KMcNUy8/eXVwfqPspAYaqeM5DRIJFNYX9mjswCdRnkcJZlj0iuzlHjeTN0+C5ZUlcJv6C8DN8FoStWTs0NAeUkGGgrCITp0VkJNeMMmdsxiDzsRCcg0pV"
    b .= "OPjyPE8db0Ot4pM+rWOyJnznW7fzPR+8nAUqSIaPnKkX7S7Rez8ovlBIp42u3wzj66GX+gO8LyLCtq3bcPZl8e7v/nCqBbyqaOrV1Fhh1y7dA1F79Mxf0eEp"
    b .= "sN1A5TeI7SG7dgGpChjEqCVQaXOJntvZUvIFhN5np5JKpILQbHZtZrun5y1F+Mz6Fue5/GkzQBUnBUGW1HgtTI3Q41/4K8Bq2SufEXhJSqd9tX33ejU8aAt4"
    b .= "tcC5VeaEpUwghd8k0z4o2pjiL7sn9xdo0f4MpzmEdgVaaEzZvX3tDv0vimKB2MCh6SWc9cupTWSg3eWbrt7MjW87kxVXwSWa4z9j2IUPoGBoFkhLgpc5oEu5"
    b .= "Va8DO89NvYepcBEBaw2VunNTZ/5CY+vrNrJvl/oFQ68OeNU01Bf1vNndctH3vM9tOPcSbC91/Im3y7pt2HwaOrYBOu206iyABk7zUIpoeQ5STLLckRZMkMLx"
    b .= "VNiSJZs4kI6ZuqsOX1MybEfamJwoIGcquVNQgzBY3t5QYxEKRiUlBpbF03NHoQrOFZIv72zaJCgWSeaEHr6HUPvJzJfANxFI1KKdWiY2QmYBecpt1gYx2Gw8"
    b .= "CLSN3Bwpax0ZfgGWe1ncI322MTgxzMz6i7MxtEHf8r5SMAHJVI1+VSAzJ62Dag1OPxM6rWKjETGCbaub3DHeWX/Jv4ObnTdTXx3wamEAwr49bsuWLQO9se17"
    b .= "td5UbDffxAN1UKvB6Wf5wclCe/kKL3DOkgDqVEsSniAK4AJToU8bsDmBhdqBJ1CrXoJYxXubtdAI/NwMNwfxkTubSuhMShcMITsXaCZ5G5WQcRVaQJmh2ZwR"
    b .= "lInK4VcA5wQopE4t+qR3puGoX1Wsmf2e9jftq0ujDN47X9jmVoM+pNfZDFfO4zkntjQokeEicWCdpH0INLP0/TZlela9FuBCzyGAc377ASMlvBRmnnqlJ8Cp"
    b .= "34rcBEIjGysKRpUJmU2nwchEagpk2pQ1CNZNnPH+xpnvuIh9f2bh1eEQfHUwgOv2RiA6PfXGD7nJHduxXYsYk0/gbhs5faffnUIthY2bcXXBifjS/X5dWKBu"
    b .= "F6p0TkwURJVnqGlm2xaSpJAqgdMslXoZQWXNyLQQ1KEUa4QImE1JAlNM2uxdlkIFDplGYdr49hFECsoRhEDI5RM9lbRudR9TKSm5fySX7ho4MIvfhRlTqNth"
    b .= "1l4ugbWgrowveiaRvTMYl1zzKtR2F/Sj182wHHABE5hYeH+B90cU2YDOaamfOVJWye6+nAWbwI6zvY8pOyVGsF10bHPUndjxb0Fhz55/dFqfCvBqYADCbR+x"
    b .= "ExNnD/VGzvxprdQV2zPpHk9+QIZHYWoj2lpJZ54tz3YtlqbYTJqnE7OQEEKiZVUxU4UzCZ8Rm5eAfjJZlzEJyW30nEFk4jOfVH4SWYJrckmXmgG5pEzfmxFG"
    b .= "5sNwgcmw6rNgFiGBhkzN+yZCJ2BhWxdaQ6qJuMLXkWkV2Z/m+RDB+4GEAId59KIgPgc4k2UeZWESS6/b830la4+U8Br6IXKno5BXXZZgrE1K9Jn/JuxbPpaU"
    b .= "GbnN84Iz7uVtuCJhItUoez0YGYUNp0G7BZHxg+pchOtYO3nW22pnv+d69t30qggLnvoMIJX+i9tv/JCb3LEF206rWOC9sUkX2bKDPL7tPLF4SPXcwPFVtnEz"
    b .= "G7HIhCskb+Hd9/Mi8KarlyiFlCvs8ZIUJRB2WXv8/FJltW3s39MXIszenU1WSLfJBrRsi7tQ6geEE/657EWBYJNAU8ijGqqoaCHRwzYSSFLNrilHLcrtkFIf"
    b .= "ivBfhpaC+Za0oOwzwFOhbfmnHF/spGXPi2dValHKNEPGEYylK2ty2XWFf6RAUFEtOP0UgXYbTt/p60m6POccki46NElvfNvP/wMz+pSCU50BCLd9xO5at2vQ"
    b .= "Dm/6SSqx4pxk+f30usjIKEysg06XLIHFQ0Zi/rvDSZL/KhJMwonQ/9fv/V91PQXhZ4zBkmkXoBR7+AWgfC3pltrKXkKFTsVAeoa2a6iaBz0umElIiKkUzHAX"
    b .= "tMk6RxL0tVDbpbD38/YWYVNff7BQ7/sZTaGBFM5Olw5rIFrTcTOp6h5qUmk/+80TwIlBEuWlVxZ87YaATusDVbJcoIKJhsxAS05eq3icmCLRq2AGWWSA3F+B"
    b .= "OqhWYct2aK8UYUGIcF2rE9tvqJ/7nte9GpKDTm0GkEr/A5uu+U43unULruPI62v5VE1OOwPVYvON8jI7CjOgZIcK/ap+7m3vu7VwrmVqZXhPH5GiJWIOhV0h"
    b .= "odI1CeE7wzak15aPB6m6GSPKCaVo94n8CKqp4w3SPHotJnfaeJXC+enyfgaJQBpoOmE7cjMgiEbk5zMGWzCNXAMJ7ey0LTYl9BAP5UhMGNXwW4EfP7jAgcMr"
    b .= "SK3i32eVWl0YGR+k66u6F36SbIxy3BSLgzItqxgkDXw2RRvz8yJ+S/ONW2FgwM/DTNtMeujgBN2RzT8NwK5dZfZ/isGpzQCuxwGmM7L5B7U64BO/My6cdGFs"
    b .= "HB0Zg3YnvSGdNhqSMeAszlktqcsE9iGFel1y/qUS1hKE6EqOtcwuDr3fWjwr4xgSziYh3a+HIq8gVPOFRPs1jX9cU3EuCC0G9rpLJXrmT8iZAEq2PCqzSVyA"
    b .= "D83uT/uaPy9zqCHY7Lm5DyHoOwXhZUSWFG3VnNOl5pkL2ptrVVruj6Y461hlqAqf/vtnSIxB0u3T6SRsnxpicGyAbi8j+jRq4LJ+iZ8HGbNJmaMlGKKcWQfm"
    b .= "IwHHzpAVGa8F9NopU1NQjXBdp+Pb3jpw5juvSNcJnLJawKnLAPbsibj5Zle7+AM3uJFNF+K6ihAVnDaBTdvK3tgctBioXHczkhGaT68tVMSyjVvY8pkEI7M7"
    b .= "Wa01ZHkD/rIiCuACIZvbjikIZYILpVAmPcsqf1kY5ZI4tN3zdklpjhaqO6V2BY1BJJTQQdoxgf2f4y4gVgqtx18T+kyKEF6WEUjRfqHPMnJKnjqdm1rZ8bQd"
    b .= "1ildB+snDLd9/qs8/Ows0qzirPPxzW7ClZdspp33JZT4/vkWvxCr9BciNsVJaR71TS3AmwvdDkxt9gVYsw1g/CIip8PrpTt6+o/3z8xTDU7d5cCp6tRrbP5J"
    b .= "HZyAZEXzhRg29cSOjvmknzw1syD3sjIPTkQtiM0EH5nnuLwEOAft+8zsVtXU65y90EvDosyd5rclKmkmYMZaspaJOkUcpP9lr0mX0qoEnu2ifZrmN5RLjRf3"
    b .= "eqGu3s4v9aXQNHpZu7N7UkleMMGC6AVN6xBm/cr8Xakzk6J9/dqzhXQNg2ecIoZE/AYsJtdCskd6/FkDXSfYxBdMNMbvDWCd4izUBoTJqvJ3n3ycz9z1Cma0"
    b .= "gUucr/DcSTh9c4Od521gZkmJjddITPoOq5mQDkPE/pt1aZ9K5lof8StlcZnhJDKw+XR4Zj/UB1Iu5iJcom508zvq277p9Pa+fS+kdztOMThFNQBfa23o7Lef"
    b .= "zfDUG9CeoimVG7zNtel0ikEMuHegXWa/U5Dcls2lbF/2nlJ4tDMpTbDAJaWMflMCzaRfkSV3ojmUgSKSax5SaBK5BM81hEz6Z0kvmR0ufZpDIeWyBUOh9A/t"
    b .= "96JRoUbSZ99nz6TQJsKISOYjCMOoWX+tKl3n21sZEIaHDRNDhtGaMpS0qbY7eRZf1hxESNqOuNVlfAAmhgy1hmBF6FrFVITJMUFm5/jD372Hz9xzCDPWxNki"
    b .= "TBe1O7ztLeewlJhUY5O+cQ18E0Gbs7EsmBwZtw0nUeETKB0zqRawyWcJOktuo9rE6simATe+9YMAXHdqpgefmhrAdRhuw3VHT3+/G5qqYJMEkdiLlgQGmjA6"
    b .= "AZ1OtowrHGG/hXfKFLJ6diHR2kyK5hUmIJTB/Z67TNLlg59PhKKwr4oX6S7XFHxMvFhdlh4UxaqqAwk1h+ySLJyZS1+8tpFPu2y25gJL8iYVrxJKTZbiXkWK"
    b .= "NNb0xaKFjW8yya7Fs4vHlBdCZdcIkCQOZwzNQaFhIFnscPiZWV5+eZZDh5c5Nt9ifrFFUhug9VwLGvUii68Wcd/z8zzx63ezvgmnbRrjjO1jbDh9HdXhGgtH"
    b .= "5rn1bw/w9w8dpUWEGa7heonfg6GCuiMLctPbzmH8tHEW5pU4yrQSKbU7pOOsBigKsfP+idQeSi8IhEqWUZozhgCcg2odNm2FA1+FWgPUgrOGSlWTofXft27d"
    b .= "rv84fdvNy+VJdGrAqckAbvuI3bnz5trz9dH3YGJIEpMPQq8Hp+3wSUC5eJVcNS+jN5+l6mPaqTKuxRiXQfLJER7Ln6WZOp++D12lUYZzR/P7/fVe8y2kbUZE"
    b .= "4X1ZtKKoe1mYDnlzc0FVNgOKW7I2puey96h3Fpa73LdKTgvGU3S7YKaSUlFW1dw7H4XmkGHAOo4+dZg7Hj3M4y/OMb2UZmXGUbpmswIurUYcMidVunGVGVNj"
    b .= "ZrbFE9PH4KEjbBh7jnEWePpQm15tHJp1DIrrOUzky5Pr0UV56w3bOPuaHRybddRiX1nIBASs6bj5VxYCIcdJPoYB0RccNtAO+jhqqAVs2AyvHCDdShpUDbZr"
    b .= "dXTz5sXTrvwmpvd/4lTcT+DUYwB79kTsE/ti/YNvcMNbzkB7xZJf57yqNbkB0p1sPGiG9LQ0QKqsFmJRnHNBXB+yMlipwuYnCQUhSlqCO5fQ6bXeoM3Se8LN"
    b .= "7HwbQtqzTkvhpTxHQUWy3PYc+ux9p4X8DYRxyhwk717ovAisHS/z0uqjhTlDvrdAcBel1XcEz87VDgk0kwKtiVUGmsKgUZ59+EXu/PIBnjmy4lOyB6rIcC0N"
    b .= "NGTePYdUIogjNIp8hR1RNDK5cJU4gnqEmojDrQ6HnzsIjRqmWkN11KvrcYTrdKl1urzzm87izGt2cmxeqaT5AIg3fUItrZDmQZ9SvPg8gOyiLO6ftTmcNNmg"
    b .= "5JPIX+sdFN4UeOWA/w7gEnRghKS56XuBT3A9jts4peDUYwDsAfZhhza8RwdGFNfT3Lva68KG1N5qrZRFdUmXppjBKvnpjAjysQZPrK4Q7plEz7aFL2gqI0Qp"
    b .= "vaakLKSEY/LEoFy2F23KfGr4SVpspBOo+WUBXnpfTpx93e6HTE3PmYgWkQOCZ4E/EUY3QloptA4pJL+DnlPGRoT5F6b55Gee4smDKzBYR8aGvQnm1FdfEV+X"
    b .= "QJ36lT7tBJZaML8ItXSbVJd4fBvjGbj1jFO6LaQe+3bNHoNuFxlfhy61OGdzgze95WIaG8Y4OqtUI8kjroXwl9xHkDFfk3LNjIX7cQhwURoyKY4HY1zCXXZd"
    b .= "rwPrNnoGUNgaBpeobUxeN7T9rWct3nzzV0+1vQVPNQYg7LvJ7thx6cgLjdG3YhB6NspWrIGDiQ2+PtuJIHXwSCB1Mw+8Q9Wlp2x2WFjFN/r3jMsht70zCan5"
    b .= "lmFZ04tLvRotIoQ56j6R34Xuiq8ZZcrbEUxoDS7Kv7tiEZLfl9C/3y/4SzWiVOhHCh1Vv0WakZQjOFCbhtnI06y8mixht3LhmKgyPio8cttT/M3fPkNvYAAz"
    b .= "1kCt8+EwY9BY0HYCnQSM0qxHjIzETIzWqAxsgS1AXKWz0mJhYYHlOGJhZYWk3YFKBZoDSK+d+lR8iW9pLcK08u1vv4Bdrz2LI/MwN++oREGkhExLCn8XTNiF"
    b .= "XUnz/32EJLP/0+CgSvGgfsTn9pkUv5PEb7I6PArLy2n9QBVsL9HByWpr/PT38Dy/mPm3TjTFTgacWgxgzx7Dvn32UO3s693g5DrU+k0+EO/8awzB0AgknVzl"
    b .= "L3PqjOeHs1byz4zbhztThRMng0B7LJ3IgteZdCk5jfPPoupw5sEvHpASoxR+gLClubDJtPTUmtFgDuYKjnpPfKUmDNWESipg1foNMYih54R2B5Ked1BaB/V6"
    b .= "DV1eQkchqsaYKN0fgSIuXiCh/D4R6Fllw6jwpb9+jM9/6WWYGMao4hKLiSKfHrzYJo4c2zYOsn3bJjZsGWN4fJBKo46JBMylefxJFFyidBdbLC12mD4yy7NP"
    b .= "HOTpQ0u44/NQjby87nVheBwGR7jj7gO64cyN4upDaQ6DlEy2EsPsG0vJfAEpsvP9AvJwQHB9vyjoV9EIf6cnJzfA4lMQp9uvOWeo1NCB0Zuug1+67daPWORm"
    b .= "ThU4tRhAqv53h9e9S2tNsF1P4dkqrE1bPd6tBnnbJU9NeqRfhgtOJMt7w2hBfP0mccb4CwWicMIVTwuV5OzSNB8AnxyD+toA+b257ZiG8VwfMypdkxGf/96v"
    b .= "hVqnRBVhpCksvjLLo08d5uXDi8yvJCTdHvVYmJwcYuvmETZsX8fY5BAtG7G8pAzt3MXbvucd3HnLHczPW5hbot3tklAk+GTvSkkqx2zSUybHDV/63H4+/6WX"
    b .= "MJODfrNRI1AxuIUWg7WISy9dz3m7N9PYME4i0On5v1Y7HaHMwZEJWDFIpUFlssH2zWPsumQHc4dneOS2Kg/dvZ9etYZMrkfrw0gkvLKkcssn7ufbvud1zCUR"
    b .= "UaatBLNBVHPfjnjbJaBrCcbar4PopU6/InfRN1DUkacOZjUD/ODk1/jL/cI0RteB+aq/3j/L4HrODU6dd+9Z33oxIvdlpe04BeBUYgDCvpvs+vXrm8ca469P"
    b .= "4zQmr+ZoTFGeOZT+OXX4gZBgApcU50CKuoz7i6Q2YUCoJVWAMvEH9/kzIXOQkHYL2zIELZ/LGEBJSGm4Z2hB/Nl8s4mj3jBErWX+7pb9PPTVGXpEfnGKEa+C"
    b .= "93o8Pd3jrv3HqVef56zNQ1x08SY2n7mZRVfhrPe8i7PeeD2HHn+K5x59knU7tmkvpYBC4pdZaSdRxscMT9x7gM/fmRJ/z/pNV61ilpd43SWbuPCqnZjRJstt"
    b .= "OLYIos5rJJJqJopX58lWEDpw1oc6nbDSVZbEUJ0c5zXfdS1nv3YnX/iz+zjUrXnWmghmqM6z0yvc+9nHuOKbL+L4nFKJiymRFT0P+EyA4WC8tRAIwSz01+Z0"
    b .= "XppQfdJfy/PFWqjXYXgM5mYgrvprnHU6uC7uDm/6FuA+ju4qS5STCKdOckJaTHFp8g1XuIHJzb62MyZzEtEY9PH/xBISfElcq+fopdC+gvdyuTz32/Pmom5e"
    b .= "trw2TBrJ/rLlp1mEyL+y8B6XKgdR3G/TnPm8jUE7S+sJCHLv0wSbUrWg7A/o9pRq07B89Bj/47fu4N4nZ+kNNTFDdUxVMLEP8ZuqYJo1zNAA7VqdR15u8bE/"
    b .= "389f/OFdLL90FGPRlaEJxq+5htf88Ic488bXy/ICvpyWpqE9LVKa24ljbMww/fRhbvmbJzAjdU/8RlDnGEnafHDPbi5764UsVZrMzSm2q0TG7zqUeiPSvHtP"
    b .= "eNZapSrUhyMaIxGm6j34JjLEBpK2cnzaUd+4iW///jexfkDRns/5d70EM9LgjvtfYeb5aZ80lPpWSNtcrCAsFnMpRR2HbJwyyDMjsmM5oa/W4IoJkk86chvJ"
    b .= "OV881CYFn3DWIAatj38zYLj1I6eE9IdTiQGkXLE7uP5GHRglT/MSPDJHJ0+gr4dUSU5kq9hrFvZVT5RlAqcIkZGeJ5PSxQq08Hf/6rbSsyBfPFNInuKjkCwU"
    b .= "kj18DlKaX9lkTaxSGRCSY3N8/KP3MSNVzEgdrEWd5tWCnXXFSkSniFVMPUbGhnhqxvLR//kod/z1Q1Kdn2VIoLUIi8tK4pTEKtY5bPq9myhWYGrCcPypg/zP"
    b .= "P30I2xzwHn48N212O3z7B66ivmMLR447xKX+L068hkGdYo0wOhExOPMK03fcwQuf+zvax17GVNJoAeC3MjN0lxyL0QBvfc+V1JMuaDq+zuHqdb50x9M0IzQp"
    b .= "lXNj1fe8DRkTCo+VCDmbNMFAhd7acHBK16eQdL0GEFeCuaqCS9Da0HlDO248wxelOjUyA08dE+B6nNwGrjZ0LZUKdLuSc1Sn3ruadP21ITGFDEFCSg6lrkpG"
    b .= "oNYJatIc8dTu86piOphZ9l36nrJpUKj+GWREnn3mWXvi1wL4uaVBWxWnotYiVjU3AfJnueB5WtjfVmDI9fj4Jx6gValgKpGXwpUYbXsju1Y3RGLptDvYRNFK"
    b .= "FQZi7xTrWh9jrza496l5Hv3qfVyxax27LjyNiQ3jaGzoKXn405m00P3yCl/59DN8/u6XsINNv0OWAxNHuJlF3n7ThcjkqC7MOcm3EQ+y5Qqfivp5H8GgLul9"
    b .= "v/Vn8tAX7vOpu7MzXPOeG7j0+7+P+WOOKPZagwPEGNpLjpH1o1zz2jP44m3PpWsAFGnU+Ooryxx7ZUYqk+P0Oup3BM7GIvfgaz5q2VqL3DmbTpkkYwL5YDj/"
    b .= "V6gSII7SCsGMAWRjK3gzoDYAQ6OwOJftJiSoJgxNVrvDW64Dnj5VogGnCgMQbr7ZTe1449R0begCX3ZZ0woR1i+yaAz6UEvoms8X5JzAfhctMQgnoSQQn/2l"
    b .= "RXZYPmk1C++FDwvfRzlKkNqynpd4B2D22v4QXwb5Cr4gqpA/LpisaXOwFoZGhMdufZqjxzuYidT+jg261OaMTQ0uvPpchiaGUYRuq8fi8QVeeOoQTzw7i42q"
    b .= "0KyB82q0aVRoUeG2x2a449FptkzU2bh+iPGxBs3hKiDMz60wPb3Msy/Ms9hyMDToHWIOokqMPb7Ada/dxuQ5Wzg+66Qam5JAzIgtTJ1NEmV0NOLxj31K7viT"
    b .= "O2Db6cSR4KQKUTUt1unzKELMR7GwMO8457LtPPSVV5jtOSTy7kknMU8+cZjL3zBOu12OxORBIi2OF3y8eEdmwpWFSdCC/nHsH1jt/1QYGYe5Y6kmkIZaKwPY"
    b .= "SvNG4HeZOu9rzI6vL5waDCAN/y02112qAyPDaOKz/wRv849NeidgL/XEZtSS/QWOmXznG69vAnGm3al1SLZLTrAnaPZfmgjkPcYSZAp6KDsDCw2hkCRFDELz"
    b .= "feyK2af5exCR0LFcUmiyZwU2pxofU3/gscPI0ADas0hk0OUOF+4Y4cb3XMFcR+i0/f3xCExNjrDj/NO47PCM3nv7M7L/uVm0MeBt7cT6NfSNCk4rvDhneXH6"
    b .= "ONgj5DXvMVCJoRpjBmNcuuzaVGLssQUuPG8dF96wi2Nz5Qy8Mi7Sn+lxh2dmy+0OZnQIcT1vsiRdH8IMmGGJkahgE8U2K5x/4SbuuOMFjwenUDE8/+w0V7zO"
    b .= "oiYiW7LsE4KKVkgYbgk4Veas9zph8Pa8cnFwzyrjsv88fkBt4s0AMUUWJGrAofWxq08/nfoL+25qh0N+suCUsEMy+79XGblGq01KlTTVweBoumYzmBqpWlkE"
    b .= "00MOHg6U5oyiWOeeVbGV4g9Jx1zza6GQ5Jp/73MYUlTnKZUYJ5DyeYMBSS0bgmvUv7e0th7/rqwc/ZFXjjO7ZKHi0yLUOkbrwnVvu5gj80JryZtK4nxlnO6K"
    b .= "Mj2ruNFxueGmK3j3u3ezue5wM0s+YceY1EfgkBjMYBUz0sSMDmFGhjAjDcxANeVdiokjrzlNL3DZRRt47Tsv59h8Vo5PC/zko1SsQiTEm4AxEc5mBc384IS1"
    b .= "EZTC3wIez8YIK204/cwNRJXMvleoREzPdVg8tpCW6AOCMU1ZO0VlIikcnAH+y8ScNUuCsNKJWNPXAGthoOEjAi6vVyG4RLU2vGU6fvMuf+Hekx4NODUYQKYO"
    b .= "VQcuwUSQWMkJWgSagz4SEBJTqKJl1EjqsS/JVM9ks8zUvHinK4g1P54qDnnhkGw9u1IsgU1nZVElKHtnRgCSE0RWnCOXHurNhDDqUDis/KR1FG1xeL4XRTBz"
    b .= "dBF/t3hbvtXj/N2b6NSrJD3nNQK8fSrpZxRD0lGOzSqDWzfxjg+8hrfcuJ3J2KLzS7hW17c7MinGcmnlVSZJz/UcbmGFUdflbW89lyvffikzy5LKzP7CIQX+"
    b .= "c6cr/eST2tc5d/BcPPsZVhLKiNMB3a7SHB1iarQBPYsgGPGJRIcOzngG4DQorhIu6Q5ItsRkKRdKKTn7XF/DswFbJRVW/5kIBkd87Qok5YDWusFJY0e3Xwn4"
    b .= "Va8nGU4FE0DYd5PdsmXLwKFq4/wUq5J7m2p1qDdSB6AJ7yJFbHEsF6l9GsCJxkoKm9s/p/ABZFJD8/PBddn0Tom6JAeyZ2bLUAN/UaEBeHXUlZ4YTvb03Zn0"
    b .= "QzEizMy1vLgl0yqUiU1jtHv4cFw+QYteZZ2MImgvKy1TYfOlZ7P1vG0cfPYgz+w/xMHDCywsWZSCgeSTHaVWgfUTDc45+zS2XbgFN9Dg2JwvuKHpYqMQfRmj"
    b .= "y8coaE9GbFoat4LCsvoFhjAXohgLdYqLDOPrBjk0cxyppjv2RhEzMytsTTW3KL83cNYFTcoStfKRyZEftEn65lCAz9J1oWkQRqnUwdAYHHk5wIWDygA2blwF"
    b .= "/LdTwQ9w8hnA3r3CzTfrcvPSnVod3oLrKqpeJNkEhkcgiv2SSxPMrHAChWOQyZwspzsjWgU1kG1ZLY7SstfCryfFWvHwXEoY+WIThSKNL2yPFMQs5Ntu5eAc"
    b .= "1kk+SV15LhaX5V0TkgTm59vptj6pahwJca1KYikRStiX0oONJ9aVZTC1GlO7trPpnO24lRWWZhZZWGyzPN/GWR8GrNcrDI01GB8fpDY+TGKEhRawoMSm6FPO"
    b .= "d0ot6Ht/ypfyY/mOTS4nNHGa4kSLAh1SPDtjxg5hcKiaLlxIT8SGlVYvDQKlyV35ugi8PEkbZvuQnScLZdvL9zGNfKzDjoQdzbh+yMFFvBnQHPZ+gMzZ75xB"
    b .= "FVdrXHYdxLft23PS8wFOPgO49VYDuG5tbJfWRwyqCULsqdBCYzjgqtlNWua22bnMAaSZlKF0Tai1ZbNR0gHMJli+ii4Y6+ze3JeXq6tZO7JzxeTINQ4UKDx9"
    b .= "2e2arVlaJaT8gWxlG3gH2OJy1y+yUU0nlaQ1EYK2Ze8OCDJ9u7fjI0Hb83RefInG5q3o8DCtgQbRhgZTp6U7X2vRHut8Cu/Kij8QGcm7knvYCWhCg1oCWrQl"
    b .= "7J/LGUAgKdN3ZVpRzlACnBUaEdTiqOhsirNe2wabiwb9kHDcQhxnPqAUXy4wf3KsURwLibs0YBnCS1LIz91a3RcLsYkfq4wNRrWt+9ddPsm0HCYYupMBJ58B"
    b .= "cD1wG92BsQu0OuANOoV8PfZA88Sr/8JZHh4D+vKBPWNIQ1iZnZ7PipTSi+ErRE+RlpsSZSb9w6V6mSmQSZysXaaQ4kAxN/zklzAVuGhnuUuqShQLurLMwlwL"
    b .= "qjV8LSGQSHwsPjBTQxSE73XpBJdGROurT/BXP/efmdy6iS1nbee8d7yReOu5LC+klXW16L+IpOXyJdBkpIi+EqAxxVPIGEr90TD8qX58s7OZQpA+ywXPDpGT"
    b .= "41PLx8H7c0JaTEeFTOPIGEpmtBW6YepkzO23YLBUPSGvel/x3qIPgemT+Q8qETSasDBDmmuYOgKHBhcHN53JNIezCBgnCU66E4Kp/Qpgo8q5nku6ooKDiX2J"
    b .= "JZcOV2jEnyiFIh35wqZLQTLvf/kRRc357JFCZl+HC8P8n7+p5PAifYZoPpHyFX8QLEvuo4TA4RW+P3tP9tsmSr0BLz1zhG7bpkkunqIHKkKjWU9NgEKSUXoW"
    b .= "OT6ya5wYqI9wrFXj4S9/lU/8xC8x88Cd1IYMgvrVgZFg0rX52crFrPku/S93XvbhKf9+AgUt1Fb6qJusmEofPyzjOWXIrV5edSe/UrI8BA37X1Q7QtM2ZWOs"
    b .= "9EVdNFBBihZohtBcHdGgg2EDwx8BNIaCytUCqNVKAx0cPgfgZK8LONkMQNj3CXfdddfFEtXOxESpOxxP9JVKuv1SsNdflqH1tSq2BHZlaDrk4Tay3H7/Fxbe"
    b .= "9JpCHlAI0ny1mDjpAGdONz/2xWTU4L4kn2wBaajiNM0Q6DMVVCCshy8Vg7S63HfvC9Cs+0QGAdo9Nkw0qDRr2KRolUK+t2Bh7mje55w5ugQTCfH4CL1omBe+"
    b .= "8iTVqk83DjXe8Hsepgtx2XdtSAc5g9BComfEL0KBZNSPL5rXIigxgYCx+QkDi3Mr5IvEAHoJQ0NV7+PJ7k9vDJkSzhO968eRI607EBA5PklDJCoP6onmWz/3"
    b .= "zVrqnE9gy67J+hpXcXHj/K9NFl8/ONkMABB9+OG5Qa3WN6cTwdeHcmkEwERFtgaUmWzZsKPw5OciOH2F5Grgqr+UwCELZ/nvmapaSJ/V0iV04PlXZqEnh3PO"
    b .= "J8+E07l4YTo5AwmkhQR0VlEjjA4qt9/yEPMtl0o49ZGAbodzLziNVhLQQWmmE6jpQqH44nMA0sv8xppKVK2kxUbD/pX/SoSuAar7cdn3Pbuqf6jKN2fl0E88"
    b .= "zLm2YARNHNPHV6ASkWdrWmVsrJnvG0M2ZmmHCgaWMsH+/qRjvapt5dGj/5Lid3hxwJiytGDJkowEnBNMhFZqZwKc7EjASWYAPhHCbNh0GlFtCO1prio569X/"
    b .= "VVw25LTZuXL82u8AkM7STGsQLQ94djnF41RDDUDy88VfoZ5n73LWYq3FWnAiSFWIGxGVIUPUHNT82kxzwCG1GhoJ1kKSWJy1OPWr2axVKk1htNbl7/7nPXz1"
    b .= "wDymWUOt8zb/cpstpw2z/qxNtJaV0Oem+QSkT2gFjKakHRUdVPqkfIq2Iqmp2Nwjuz/cELSfoMLnhiW6/bOkbAII5DuFZOafFjkXqN+HsFKBxSMzzMysIJUo"
    b .= "ldxgYmVi4zjtbuGTyPtAVvtP8zZmgx5eq/m7KS5Q9cInMzdO+FeaQEHH03urtTTpKp/D4v0D9dP2XnddzL73WMrY+LrCyXUC7tkv7INOEm/WuBajalGJUre1"
    b .= "1wDypW0ErnktO11y0OL/TI3LXHuByZaPkZBL/JK2kD+lEK+SFdjUdLVdFBHXhGYdapEvLc3CIp2VFVYOH6fTXaJju5JYk7Y7dYFFMcnMESa3rMMNjUAVVqyv"
    b .= "cG67MD4iLL1ylFv++jEOL3Yxww1cz2KqMa6dMBg5rn3bRSy2ja98G0j3EA0ZLyi+BJKuX9gJ5SmYC7S0IIimBFpghf41lyH9hFrwCQVrVsMseJpDsVaL0lxp"
    b .= "m5wDnJD0HCPDcO9DB1AxGNRHJLoJk2MDNCdGmG0rlbxYdDZ+RcOy6sAhjjRs4iqNso+o8w70YzzQOEPEZ2ZspZrWsUjLhImiJt70q7fdNgjMcRLh5DKA1AEi"
    b .= "Ext2ElUp2DSA+h0gMy6bV88Mbeq+GabhABCMsCIuTaLRgGAyfkL5MXm9kXSyiKrf5y+OqA9GNCpgFtvaOviizDz9pB594SWZeekwM0dnWez2aC8maC/x5svQ"
    b .= "qFddnQPtwkCTP/+1P5KRmmN843o2bt/A+jN2ML7tDCqnn87Ddz7HPbc/SVKtYeoVtJN44l9aYTRS3vadV2AHBrErShTWwgvRkGEgQGU2j01OYJmN4MC5UmKe"
    b .= "S3GZbRnWD2GpQNVUCwmSn3J0lu5NjRHnUJeQRwEUsI5KNWJwTNQtdiWyPUStGhCNatCooQ3D4uEVnjiwgowM43o9HwVdaXPOZdtxVYNp+chN3kgChneCcQ61"
    b .= "Fn99mnwWSgkopLf0P6jP1xR+F/yzxEB1ALptn8+CgEtUq80hc8G3buGRv5zLcmFWY/qfHk6BMCAknc4UUYUyJsUzgGwbmVUzPRDj2WyH0gKQ4rr0M2PipUkg"
    b .= "Raw4uMWvRHY4hMqAYawJlaVljj/4CI/edz8vPv60HDmy6HehNTVf/aVaB9OEYU9ggqI2KU9AwFYGmekpM8/M8cwTR8HdT62qjKwb52jtdJjajDTqOFOBbhs9"
    b .= "dIwzzp7gtW+/lG48SGe5IP5SfwLeGGIpJYOUF/YhoY/nFtN+tYTPj/YpEaqZTiCr3p/Jd2cVh6E+LNQbA7k9oM7CYINn732S6X+5V5aOLdFbbOGsE1SpNBpU"
    b .= "xpo06sLM0gBJPImMjiPNUVx1mMnNdc668hxm0upDoiaNXIS9CJy0lJSAYmpkpiJBw3PVP0B0ZqJmCCu8+2VshZlPtRosOIhT6aQ4rQxUVtpuPfAY+/f/MzUB"
    b .= "uBUBTHN8kxoDtpuy7TTLK4opVqdRRnqoaoVpvPnyLiWc5KquTABk96fng5c459DI0BiOaEaw/MwT7L/jdp6593EOHZoHqfr8hOYUYtKlfWQVadIFwVk9QBMV"
    b .= "4jcQxxIpNGqI1FGEjnMcne0iPIUefAIGhpCpbUyedjo3fNcVOnz2Fjl+XJGew6QOQQmXzZYmabGcOSOAjHC9IyyoqiRg0dxfUKA3zYMIpmY/k0TSNmTmVa41"
    b .= "ZePiC43EjYjRJsTLy8zf8TAvPfCYSLOBOl/MhCji2MwSxw5ZqEYQVYG0EvSSg/l5vyrUKJgXUJcuTqoOsu68nXQPjurE5rOkG0UsL4AmPmRamD6at7eYRhlT"
    b .= "DFhV6AMIBTmSOhvCzvdzEYJ3SKHhOOeFQ+7HcqBWNYox1cFhTjKcXAZw/a1ObxMs0dZ06aTkO/6YyDOAYpUGBeelOFbKKut/QXHABXI4LHcdKNGginXCwEjE"
    b .= "YOyYf+guvnzL53jykefp2ToMDiETG71kdxY0QTVK00izcJHzC0BsUlAUgdptIjARamJPqNkkcWlxD/HF7bTXRp5/hM7hR5gefIlK480Mb97OwqLgOpY4Nn3W"
    b .= "TsYQMiksJQxkny7ElWQYCK7NhZ7kClduLUj4ngCPSmG3p09MEkc8EDE+DPrSCzzzic/y9J1f4dChRZ8iO1Av0h1VkUrsbWUCjQ98Mk0lym2LPErjLCQtnrj7"
    b .= "Hp760h2y49wtnPvGa9lw1WtIRkZYmAd6FhMZik0fAnxlncoSqUoaQMBYC92p4LIhV9TS5YUwCi+oVPoHQiWuIY3BM4CTmgtw0k0AAazVauj4waVL4IzxxNRP"
    b .= "2CX9MpRLISMoawGCXw2YeYUzSecEDEpiHZVmxLoBmLn3dv7+Lz+jT+9/WagOw/BGL8it9Sp9FKES+ba1ltIVXw4zUCWqVIlGRzC1ikpUF4lrft17Z9mvfV9e"
    b .= "IWkv4VZ6aKIgsfcUV30cOxfFUQVtVlnoJfz9n98rzc/czUU3XsnZ73oXyeQUi7Ng1KUppr6HOZr6XSPpwVJmYjHzvTMxnYIhv83oO8+XV69LFJKz2Hgj48W+"
    b .= "5JdheCrCvfg8X/n9v+TxOx+ltQIMjiDrNoLaVFNL5avJdlEWROJcQucDh1+ZmTHY3GNvKsjQGA7hmWcWeOaxP2Fq3V9w4Vtex7a3fQvt8XGWZh1RvgkEuXDP"
    b .= "mGRG3ibdw6G0blApCjaG4YMSZkNky+rTzpGat8Fxh0pMu91rcpLhZDIA4WZxP38d8b+XxjqbFWvLCDpK95HuZTMLCr0s0ARKhR5YPUYppbtQHcxbIOAcPTGM"
    b .= "rovghSf50kc/zuP3Pg3NdcLEZgwWZ3s4Kj4zsdNBlxfAKNWRQaItO6hu3E59w+nEo1NQHcRUmr6Mjfqcfd8j62vXuw7aWcQtHCOZfYn2S8/TPfoC3WNzuHYa"
    b .= "+qwP+H5ZC5HBrJtk2SpfuuVBHr/9Ia5694269W3vkHlXo7NgifLc+AAPJVQECTGhTZsPxNeGfg2iuNXf5VJnoQgkPcfAqGHYLfPYH/wJD37ydlpJHUbGMQ3j"
    b .= "VX7bQxBMFIEYb251E7Tb9Z7yJPGqdiChUfHFSeIKVCtQiTHpWhGXpupKsw5DTY62e3z+D77A5Gfu4Or3vpNNb/xmZpbBtixRxax2akoxL3JRUdJoVuMr9wWc"
    b .= "0HnUhyjnypuxZvcbQUw08A+g/usCJ10D+MOXdjTZylTqZU03ioe8VI6mxleoaoaephLzDcUXwQn/V4rvCyQ9S204YpwVnvnDP+Gev7qNlhtA1m/1XNr2cJHx"
    b .= "zKi1DLZLdWyEgYuuoXHGRcQTW3FmzKvQCWhi0U6CW0lQ7Xmho8ECGRHEREg0CcMbqEycT/VsMNrCLbxC68X9rDxxL52XD+NcDM0hiI1P2MFh1o0z17N89nf+"
    b .= "RrZ/8S6u/sEPML7rImanQdUh5mukdah4H4imeO1Xh50WS9/7GckJNNoS/039HYkqoxsMnUce4K9/4/d55aVlmJjCGIOzCS6x3gKKKz7RaX4Jem3iimXduhE2"
    b .= "rZ/S8dM3ymijAbVBjYaa4pzC0jJJsqzHpudl9tA0B185yvGZ4ziNYGAQGgMYXKqdWSQWZP16jnW63PKf/ogL7ryLy37oB0imtrB03BJFJhUGaQ+yfkuUzrlg"
    b .= "QqkiLi1colrGRa5lpteeiFlkzDaKCi1C0wEB4sHBLQ7Q2/avEltfLzjpDKB5PDGcRhSaWlm8fJWtBeT634nEVj5hTzBrw1ICAj3rGFkXoc8/zhf+8+9w4Pk5"
    b .= "mFzvczaSnt/ZJYpheR4jjtr2s2mcdzW1zecj8TCu5+iudBG3TFbQQqIYiWKoN4rFM0Ke1gDejHDWQncZVlI12MSY6g4a5++kccFbsdNPsvzol1l5/CF6S9ZX"
    b .= "RIpiXJJ4dXnDRp4/tMxL//qXec2738DZ7/0uji1XsG1HlBf3IGd0ueEZ4o+gUX1Llr+GQrvqUv9ohzWG8Qnhpf/5p9z2h39Drz6OWb8e1/Mlv/w23hGu3UVn"
    b .= "p2k2lXMv3s55V1zE1DlnMbB5K/FIU2xEWrgVsRlqBCKDiIPIQjIzy9wLB3jh0cf46v2P8/RXD+G0CsPDmBhfaSjpIbGBDafxyFeOcOCHf5Y3/+j7Gb/uDRw7"
    b .= "4ojFK5uBeZibhaWO5/RaXJULoX4IGUSJk4bzNbhGIlTMxAlQ/HWFk84A5udfxGUSPne2uMJ7HrqmAzvuRIPlba5+ey3jvOkO4+roWcPo+ogjn/lLbvvtP6dT"
    b .= "GcNs2OAnrBPvjFpexJDQ3LWLwYvfiIyeje0KdqUNbt5L86hKVGti6t4ylmQZ15tF52YgWcKme+VZDFEkGFNBBieQgWFojCJR7F0cXYt2Wti2Z3zS3M3w63cz"
    b .= "ctXLLD30dyw+dDe9ZQdDo15V7fWQZp1k8DRu+9PbeeXxp7nmx3+Q3sRprMx4kyBTdrLJmy17ztGc481HTsLc+BxtUrawSrg2+LUJVcO6gS73/PKv8ujnH4MN"
    b .= "GxG1uJ6vhGNi4yX+4cNs2TKk1+55E2def42YTafTBlodaHXBzfpdeLK2laxrxddoFMEMjFG9cIzdl1/MFe9zLDz5CA9++nbuveMrLLaAsTEMPhWbpIsZG2Gh"
    b .= "a9n3C7/F6973Aud/4ENMz6Sl06TYYF3yjgUIKLmXAuJXAsQEjIHg2vyeVGVaxVVAE/UVLvZ+Qrn55PgBTzoDcCAqfRUmcqSxeiZknDvHZ/8szSC4H7CiqFWc"
    b .= "RGyYVB7/rf/KXX/xJVi/2Qcgej3vrEl6sDhN48yzGLzq7cQTZ2FXLDqfSnpTIWoMY+qC6c6QzDxB+5X9dA6/hD0+Ta+1hF3peVvbSOBVs76qdK1GXKtQGZug"
    b .= "OrWF2mnnUF1/FoxsxFlwrR6utUjSAlPZwOA1H6B50Y3M33ULSw/di6sMIo0GmqSOx/UbeOarixz9sY9w40//C4YvvIL5o6lfgMJiyiRckSWnBZr6JZqWv+aB"
    b .= "lowpCF5M1wzj0Ty3/vQv8cyT05hNG3G9Hkrq1Itj3Owc403lrT/wNs5521ukOzLC7BL0ZhWD8843I96ml6gwvYVAYw4Ep1V6S0rHKXMmonbORbzuoou47MAL"
    b .= "PPAnf8XtX3iQbtzEDDZxSReX+ArCbNzGHR/7PL2ZaS7+8Z/i8HHBqAaJYJprciUGGfqfShlQAVJWmQbBl1UaV2m+VvxTPrJ6+n6d4BRgAEO+SmO2xjTHa2B3"
    b .= "hWp/KdNE8PdlXFjT3O1wxqQXW4epCOOjlrv/06/w2N89itm0FbVdXws/rsLiHJWBiNG3v5fqjmvprSjJzCIiisR14uYAqgvYQ19i6en76bz0PN35FV/NolKH"
    b .= "uAZmGAaDPeQySCebOqVrLd0jcyy/fBjuv5uoMUBj8xYGz72Y+rbLcIPr6C1btNcimQXi9Yy+6fsZvugajn3mj2kfPOY3SnEJrtfFjDRY6FT51M//F974A+9m"
    b .= "6q3vYOao89V6Q5FKRuuheNeCOQSoDvlDhu6cJ6fVeCeiWb7wMzfrgedXxKyfTKU+vj6hVThyiOtv2K3Xff97pbdhE4dmQY760JwRSe3uNPSfErzTrCajf7cR"
    b .= "b0LHaRe6VkjE21WRQLLkOLIA0fjpvOanf5RL3/Yof/ObH+OxJ47CuilvwzuFpIfZspW7P/0wPfvvufInfobDx4s5EikU1Rw1mFNBXkk4/4pJWOBy1RroDJmh"
    b .= "2poJMMEmNn3CR4Cb/wEq+aeDk84ANGOrJcQWZ8uB6PRwf75+wG19NlrgzFHAOeJ6nbFqwt/+7C/y9MMvYDaehut1QCI/w2aP0DzrbEbe+EEc6+jOLiE41MSY"
    b .= "wSbGHqXzyCdZfPReOsdmIBqAehOa42kJcec3pERBsk/oV/1UFI0E4joMNFDAWsvic6+w+NTT1EY+xeD5l1A//0bMyHbccgJJm94xQQYvYOoDZ7J8558yc+dt"
    b .= "aHMdRJH3DVQMyehGPvOrf8p1xxfZ+b73cfSIJU59AqEmm03mIhTWt56gTwMIhZmgWFEmBxNu/df/gQPPLYmZnMB1e6k7I8K1ujSTeb79X72XHd/yZjm6AN2j"
    b .= "lrhicJE3T2oxxAZaiXJ4CY62Yb4LLUteIhyEyCg1A40YxmswNQDDVaESQddBzxriGKSnHDmq1M/czbf/xi/pg3/wR/JXH/tb3PhGJAK14HodzKYtPPC5/VRq"
    b .= "v8EFP/KjHD7UoyqR3ydidUGAQhDlCBBWIUhciaGWuWUfQkPbVVYlDXzd4aQzgCVEizLgWiA8X4rWp66eiFkEJoJCWjsweI6pUGu19e8+8qs8/dABMeuncN22"
    b .= "DytZkPmjjL7+TQxcdBPJXBd03oeqmsMYmaX1lb9i6cEv01tq+xJloxtAHeKcTz81BodBnUN7PehZcL1UlKX54EbTJKAK1P0KsSjdzNOh0GygZpBOr0fnnnuJ"
    b .= "7v8yQxdfycjl34IObKa31IKVJXorFQZf+93UtpzB0b/4Q5LuAAzU053ULWzcym0f+zQSC9vf+16OvVKYA2TzN92k0wu01B4mmOspPiXAryoYo1jrmFgf8cB/"
    b .= "/k8888Qh7+zrdkHSCkWLS6wfNPyLf/uvSc45lxePOCpGkCgicZ6QAQ6vKM8vwOFlpe2yykPpH4Wm0rWwrDCtynMLQozSiJWNg8K2YZiqCz0HHSdUYsEuO17S"
    b .= "SHb/iw+yZftWfv8//A+WquNINWUC3S5m0xbu/tS9NKf+hDPe8x3MLCm+HEoUEGwgQEJfVJa/kEn80DwNp2Wewh5UTyldo6jEJ5J6X1c46QxAWEwxKx6hWW1G"
    b .= "YDU3XnVz3/GM66bPIl3zPjbC33/uHkk6HWTdJK7X9cTfSzBumbE930d18zX0ZhZALEiV2tgAyYFbOf73f0FnZhGG1sHYMFiLuAQTR1gM2mpDawVix+hQhfH1"
    b .= "w2weGiEaGWN88zhxFNGzll67w8qhGeaW5nn54AxH57vYRKHSgGbDO+6SBGcEGR7HWmXungdY/sr9jL32jVq/6J3SW6mCbdE9lhBvupYN33uaHv34r0t3cUkZ"
    b .= "HBJNel7V3byVWz96C7XBKuvftofZI9ZH/3KNREroEmNWJ7ed4LftKcNTEQf/6i945NMPYTZvSYk/lfxLK2yaiPnQf/o5bY2tl5XphEoUY73FQDWCAwvKE7Mw"
    b .= "2/EaQEWEZlx+V2k0xav6FTJaE3oKz8zD0/OwfsBxwYSwviks90Ax1A0cOZQw8obX84Mbxvm9n/pVjndGkaovB6+9Dmb9Bm79/b9k484zGLz6CpaShHwFQcYE"
    b .= "oSDeUhgwIOiykdTXA8V7S/WE57+W3vv1hJPOAMYYccuZXRp+5ovZV6dn+p/9zsD0v1L4JXtWQiKkzjPrQ3ydLjEd1n3nD+MGd5PMzvk4dXWQqDrP/Of/O4tf"
    b .= "ecir+OMbfQKLS/zOOK0udmaGgWbE+Wdu0isuu5Jzdp8jG0/fTHVolIFGHRtBmtXrW+Mgtn577/bcLMdePsgzTz3LAw8+yf2PHWB2ugvNIUxjAGzip+LYOD1r"
    b .= "OfqFT0vjyYcYe9v3Ic0zsEtLJPMLSG2bbPzQzzL9R78kK9MLMDwMSQ+X9JD1W/n8b/4Z7xxdx8hrr2f2YJdKGm3tl0blegEUczRkAs4RDRqS55/h1t/7M2T9"
    b .= "Zs9IEa8BrbSYGhI+9Cs/x9LwemnPWqJKTOKgWYXFLtx20HFkGWqxJ/rsnS54nydCWSVQg0EGgXqq1Ey34HMvKjtH4dJ1PiFpJYFKHDN3xDJ89kX80K/8BL/6"
    b .= "r36FBTvhzQHnV/25ofV87j/+N33PH53PUq0RiPMTqOwZEwgnXD+997c1u6eoBUCh6VqMdeHyo5MCJ50BTI4ZPZjuBQYUCO3PTMlVrhPYaJlUyzhtPqGkdL6o"
    b .= "qJMQSZuJ7/gJdfUzxS3OAWCao7DwCMf/9L/Snk9gYpPP6U96RJUKtt3Dzk6zfcuwvu2mN8qV11+pG7bvEK3DUg/abXAGusDyXIKo39HGOSWqxlRr0LUGmhNM"
    b .= "XjTBlst388b3wvwrR3jgtnv55C2389gzR2BojGig6j3qAoxvYuXIAp3f/3es+5Zvp3Lmm+gdX4LOIj1Gmfyun+fon/wy7cPHYWgo3UMxwY2fxmf+4+/puzZu"
    b .= "kOrUOayabalTK8tZCK0tDZa+GiABJmqWL/6336NrhtWIE199TcEqw7rAh/79R1gZX09v3hJVIqzCYA2en1fuPeLTbYeqftMTq1lFZs21NcKkqUxilhh84QvK"
    b .= "ulIV7094bl45vAzXboKxurDUg2olYmkmgXN2876f/xF+5//369jRKVQT1DnMQIXpw12557f/SC97y2vRJFklZzxSXNGIUsm5vkmbO1j7jme7A/XVsJCqJADs"
    b .= "v+mk+QJOekmwS3fsWMH25tKqFJoPvE2K77DahlpVo80FxG4DHVYo1hkYsEpkF5l8zw/CwJniVuZ93tHwCMnLf8/0x3+FdruKjE5Ar+vN5SjGTh9j+3CPf/NT"
    b .= "36a/+dF/x9u+/zuonr5DDq0oR44lrMz3qIqy+MqLeuCOO3XTYEylaohEaTRidPplPXr3rapHX6EeKyuLlmMzCQdnLZ2x9bzmvd/Cf/7ov+Pf/+x79OwJo/bI"
    b .= "UV8bxUTQ60Kzia1PcPjPPsbSXR+jOt4EKrhum+5yk6n3/iT1sQosLvnFRs4hkdIyQ/K3v/RrTDBPpeZDb/2KtlpXirx6fBclymxiGRw3vPLZv+aFRw5gRobF"
    b .= "paXFJIrRuSN857/8kHLGDlpzCaYSkSgMVeDRY8qXDnn1v2LS3ZmDIS05zYOW6YkO9p9LvztgIPZbR372JTiw6N+dOKhUYpamE8avupR3vv8tuKOHMXEFxJuH"
    b .= "sm6K+z93t7zyxTuJx8agly7fzuZTXtDQFapKqU1hBwKpHzoPXVb0J3OuGMU5xETzAOzjpMHJZADKXjW/88ADPXqdo+kqwAKb6voqd5zgez4QJ9DDSlktKfIl"
    b .= "QpaPM/5tH4bmBbilWUSFeGyU7jOf5Pif/3dsfT3Ua2iSEFVruHaXgaVj/NCHXs+v/8G/06v3vE1macj0sQTbcVQMxLEv9DA4JHzylr+Tn/zeX5bf/b//KxtG"
    b .= "DB2rDDXgj/7wU/JDH/hl/vj3P6mNhl+YE0URldggieP48YTDnSoXfetb5Nf/4GZ+9F/cyODKcdxSi6iaFkY1ChOnMfv3X2T+i79BZbyKaoQkLZLlQSa/82eI"
    b .= "m+IZRsoEzFCDowc73P/ff5eJccH1TiDBxCdinQidBkVjQ3Vpgfs+cQuMTfkFUQgmjnHHZ7j2TVey8Y3Xy9xRS5yq/UMVeHTG8cgx77XvF55QOM2LUUoX5PTH"
    b .= "IvuGdbW49GnekXgn45cOKs8uKENVzxQqlYjjRy3nv+/bOe/y7bj5RUwUp312aK3BX3/mYVxc11y1zwWPK15cmnR9NkqufWb3Z+clWBlK8AzAdj0D2LOqQ183"
    b .= "OOkaAABJNynViUfSVYCh7dQn7fsHosR1+0M16kN9c0cYu/GbiTZchVucAzVEo8N0Hv+fzPz1J9Cx03xIxzmiWgV7bJrdG+v6O7/1U3zrD38n82ZIjh9PiFAq"
    b .= "lSiola95dKhqKpgt2/ifn/4Kv/PvP8ppExXtWdTUa5iJTdJzcZpvIkF0U6hUIioCszMJ07Ypb/vB7+R3f+9nuGRHEzs9TVRJt5m2HVi3kfl77mfu736DylgN"
    b .= "1QjXWcG6jWzY8wMadWcL7bOXIOsmefhzdzNz18MMjI940RjiL6tlkAu47J/3WTRHhBf/9rPMTrcx9SqqDhGHdnusm6zqtd/7fj14XIkjQ9dBo+KdfQ9PC4MV"
    b .= "SLIoQ0YY6Zil1n6pLd6xno1fsT2bH9q+Mc2emX7P6hY2q3D3YeXgsjIQQ6JCRYTpFeHbfvzDjFTaqonL6ZQowlVinKrQFxHNtYDse84h++Zkdpjwd8oMkl75"
    b .= "upTb2nbbZyKcxOXAJ5cBpLZPXKGzKtZqkyCUciI9sE8rCCGrL52hNY5hfpbmBRdR3f1uktkZ77keHqPz7N8w8zd/BqNbQK1PPokr2MNH+LY3Xch//L2PSPPs"
    b .= "c3jlUELkHJW4b2VX+Fr8JHWdFrWN6/n4X36J//Frf8TGEcQmikt6q/KDivsAUaIoIsZx6EiPeNtO/sPv/SLv/ZZLsIcOIXHFM51eB9ZtYuHeh1i48w+IRht+"
    b .= "s9PWAoyeLxNv2aMsTCNRxb/A9WBokjt/949pLk+nhVZSnAWbfuQkJ74GP6poZKi12uz/2ztgeCyV/iBRBV2Y5cY9b5XuxIjQc1iEqoH5DtxzWBmMs624tG+8"
    b .= "sl6X9xzILy0GOW9VySEJvupPyLSUNAfEL2waiOFLh5WO9dEGjEFXLGzZwpvefSM6N+PXbUgWMTKkC9CKNwXMpax1ZupSKICCi0rTNR2vUslxEE2oaK+1ejZ8"
    b .= "feHkMoCjR7MaLS8C3jbKEG4T/5erqyVvEIWKpmU7jbQARKbTGoFuh8roAIPXf4De7DLgYGCQ5PCXmL3lEzCxDTStuR/FuCMv82M/+BZ++Jd+WKdtg5VFS60W"
    b .= "p/noxdsl/eZ9O8GegHFMt9WC8Uk+9gefl7/46OcYGawrvQSfJIRmkt8/ojzBQajFMZ0Vy6GVmA/d/EP8xI98Exw/rIhvB0kHJjeycMffs/yVP8cMDyEYenNL"
    b .= "1M7/Fhk87zx0cR6i2GflNQZ4+eU5HvjU32OGGul6fN9gq8VyYb8tg6ZLlx3VYWH6oXt0+pXjSL3u8wZEcK0Wm04bYedb3sT8XLEIqWLg3sMpE08JX4OxS6e/"
    b .= "T4jqK9BZgOZDm2sBmWJ3goU4+XCn/XDqMZs4uOuwLxSaOIhiw/E55fy3f7NMTVXV9Wxah2DVI4u5VdI2g2P9Uj/UROk71uvb2BbAdYmr8RH/49av0YB/ejjJ"
    b .= "JsD1ALjuyiEp1WNLyygnPfJlwaEUCblvBmqhMgDHDsDitE/tRUEiaM/RfMN7sMkwaAeNBjDJQeY/9dtoY4KMfI2JVaZf4Rf/9bfzjh94Dy8dTcSow6QptXkz"
    b .= "AntZc0U2PS8GVlpcecHpnDVVhcERfuW3P81d9zwrDA/inBWVTMvVUkp5OKcUMMYQqfLS0YS3fN979Bd//Nvg+EG/6jAzk8Y3M//5T2GPPYTUmyCO7lyXwde/"
    b .= "n6imPk3ZCDiHDDR56ukZv/gqI3qBcANTj1rfQadCLYKX7r4b4gFfbh1FoggW5/Xat91Au1lHrGIRBmJ4Zl453vaVkq2mW6b1ORfzFwfvLIH2fQ9dQ6GUzT5O"
    b .= "8N05Hyo8uAIvLCr11BSg5+iMj3D1m18jLMypRHE2qunc+0caU+qLrr4ma2+onSbdQiv1nExIuvSmDz4LwNTUKhR8veCU8AFUK5VZj6T0gIgn6G7b/w657oky"
    b .= "BVVTJ5nAk1/2Ofki3u5fnKW+83zijVeSLM2haoiGIub+9vdIkgFfYAKHiWPs0VfkZ37sW7nmvd/MCwcTqnFELudzqqUkECRtX6YRCAq9hPHGAL/xn39YpwaN"
    b .= "dmzEy7MtqFSxSVY7UANfUX+R7UALFaEeR7x8OJErv+sd8nM/+S51M4fVxFVf4giLDowx9ze/i8gsUIGkhVQ3Mvq6t8LisbTGXqomV6sUVYH9u1wp6VKL0HVk"
    b .= "kPlFXn78GWFg0EcWANdNGBkbYNv1N+jSAnkdgq5VnphRqnG2JCPdATWz10PkZUSSCWClhNcCAVqipTKjDPDWl1KjpEzAKI/PFPsXREaYX4Kzrr+BgbrgkpQb"
    b .= "Sd/Y9rcj9PCX+qDFy5wrn8u0rF4n2xw07bAxJunQHK8vcpLh5DKAdF9AFuefEtul7J7ObKcMcfR9SuHrU+cr6Uw/D7MHodYk2zVC4oT6Fd+KXe56KT80RPfx"
    b .= "T9N57oAv2Z0kRJUq9uhRPvC+G3nDh97FS4cTapWscATBOwvOrpmnOL8krS5shCiOWFle0drmdfyH//Sjsj7qodYRVSKMMbn6r9l9+fMCIklV2sQ6rHPUKxEv"
    b .= "H0647rveyYffeyP26CFMNXUM1up0Zzos3fHHREN1VAU7v0Tt/DdT3bQB2it+AkpGJ+VhL+1QlB1TR1yDhReeZv7YItQqnuBMBEtLnHPx2UTrRsV2feXkWgwv"
    b .= "LChLSbqwp0zuq6V8/p4TnO9De38NgsJFKPmQ9LPQ7N0VA3NteGlRqUXgMNi2Uj99K2edf7qwvOSrE/W/ILda+jXNE3ToRB7+rOHWphqAFIMrRrS9smReeNyb"
    b .= "vvv2nbR8oFNCAxio66wkLU89obe02/Gf5ZlJWYKkJ0wEzz/opb+z/vfyLAPnXUE0tgN6K0hcR1uHWfzSp2F4HdgeUSXGzs5z7RXb+Z4ffz8vH7HUKxHpfrE5"
    b .= "rBJM6VHJdxD2kYBOr41dWiGxThYXVIbP3M6v/fqPMaWL2Jl5bfW6fhvuQJ0UpP/BJIkjqhnWT0Q6Mhz5WHcl4qUjVt77w9/Fjddsw87M+8mbdGFkjIWH76P3"
    b .= "yn2YehPRHq47wPA13wwrs2VTqjShtZR9nWkBPnkJjj/zPGjF1w1UxVdvbnPuVRexbEk3J/GPfH7Bp/a6rOT3Cca69PbSuGZfpSRYM6GbmWCufMuqGpxl+vRR"
    b .= "gTiC5xd9Jy0g6lhGOOey85XOSpnDlMMh5Y1pVgmi7PoTdVCKmpY2293ake2DaMQuTU0d/2euAaScrzn34nP0WotIVCzjMwa6mZNUV0kF/6led42qMH8Ejr/k"
    b .= "N2FI1TGpCNXz34xb9s+R5gAr9/2lL7wR+7XnrucYbyT81L/5fg62DJEUoadc00glff+E81ek++eI0OvBJTtP46ortnP57m0QCXNzXZrnnsEv/ocf5rXnTnDJ"
    b .= "uduka8v9cMXsJ+k5nAhT6yKi6UP8zkd+iy/v+yyjde+sqwq8vIL8xM//sG4cTtCOrxIEDqqDLN7+Z8SVHioxbnmJeOvl1DZv9OsVpF+8lSF0ujn8htazz78I"
    b .= "lVoem9fEMTBUZ/LsXdJugYohFphtK3NdITaZdnOCFYY5AypQW2g82bfg/KoGBs700lwoDhaGTdoO9VrAsQ4sJ75PYoROBzbsOk+iuuCsFjeVGpwiJRRKednv"
    b .= "7FhwXT6OSr4IrNfxfpiiLJxDDNJpHXj88ellNPcCnRQ42RqAgsplz99zjKR1wI+ASQWBeAZQ2rWyX9VSz1GrVeTQU+TVKqIYVuap7tiNDG3BdZbRagOdfZL2"
    b .= "/gdgcBxsgsQVdPYYP/pD7yHeMkVnJcEYySdOIXlCiVaEriTj9EBkDAsLyqVveRP/9o/+H97wvncwv6Q0alXmZh0T5+7iIx//ZXnr+9/J4qISmWKZrsHH23sO"
    b .= "xiYiRu0if/Frf8j3fvcvsO/P75Y/+fhnqDiLxTsGbcdi103Iv/rJ96vOH0VMxTO9xhDtgwfpPHcHMjCIT3kdoLn7GmjNB3ZoAOJ3LSoIKiPBCHGwPDPjC6Wo"
    b .= "r95Lp8u69aOYiSl6XU9kkcDxtg/5ZT6R/mHKvmYZhsUBKO1NdgKayjhvFjXQjBFkcfZ8F6DVlJRd0rUw0/YVxq0KSRcGNm1lcmwAeknhh0CC9qSsMFdDtPjO"
    b .= "iX6HfU4ZRXsZvw9Dqmdl6emuc1QE5aabTioNnmwGAHtuMvvAStJJQ4HpDJRUtU16hf2Uc/sA2WKQXgcOP51K/0y8WqpnvxbtpHHrWoXWQ59FteKLScQRbmGJ"
    b .= "q6/YyeveeSNHpy3VtJQWqTpfjj1L/v48faXP1jUC823HwXnH7HLqMFMljoRO2/LKrGVm2RFJll3ui3X2EmVgOGLDIHzlli/wQx/4N/z2/7iducYEplnhB3/k"
    b .= "O2hXK5D4t1Viw7HjCRe95XXy5uvPw83NEUUxuATqYyze/0VM5GsduJUVKmdcRTTcgLRMF3mLs36YnChd5icwAittWrPzXodWRcTvTDyxfh3UItQ67zwUv7rP"
    b .= "QDHxA6aZO/4DKPSrPicfGY5XX58vv5XsmcGD+2RDX84NonC8pT4ggqCJ4oaajG9YD93OCQqqZghZxcEKwg/6WWIEGYh4/0t2KYpPA7aYpP04cFKTgOBUYADZ"
    b .= "/oDd9qO4xCOIVGXqdaGTRgKco5SfjZLtuqJzR9DlpXQHFqDTojK5jsqGM9H2CkQ1WHqZzrOP+/X8zqIIprPEhz70Lp1NKFT/TNqUqd9DyogkYECi5ekai1CJ"
    b .= "xK/1J8hpE0M1MsSmSGDp9SxR1bBhwuiRBx/i5z78s/qzH/k4B5ZiqhvXw8wc115+hl7+xquYnXdUKiafbxUxHF2B7/reb6du2rgsMlIfoH3oEL1XHsbUByBp"
    b .= "QXWK+o5dsLJYSKCss87lk6CY615s2mSJzvJiUdZagKTL0KZxTVInJelwLPXUF1QtIewfh3ADkkLg597dQKpruY1a2rKj4ANa3JlHC9Tzs7lOeKHDRDB1+oY0"
    b .= "Tk9Z5QhzS0qe/3Lri0lTHCppC91WWt8yC7UgknQQlzzqb7j1fxlX/xRw8hlAioCot/KYJGkkIBQJnWWvDWQ7/YYj7axf13/8xaInkYHOMpVtF6DU/TLeep3u"
    b .= "Cw/h2j2IIqIows0tcMM1Z3PG5btkcTHdQSazW6UQIbnplzUpd/ynZoIEZ/PJV6gPfYIJBRLr7fz1UxHuyIv6Gz/zq/zgj/4m9z7bwmzciKkakm5CXVp8+Ife"
    b .= "I0dbRUmsHAWR0F62TJ23nbe+4RJ0bp4oSvFkKqw8dgdS9ZLddZXqmZeDhhpAZpMWqwHz9qvfoClJLF2y6EEq2Z1joDog3fR6J17171jJhyCngeB7iIMyrJb2"
    b .= "BcjX+O5/n3BLCClfn11ixFcQSgKmkAgMDw34bcf6E4xyKyCU/lnH+jSCUnfSlgie6Nsrfj+JFH0YY6S77GrJ4pMAXH/9SV0RfPIZwG0eAVH34KPSmnMYY3Js"
    b .= "mQhai952VSh8wKEES2DmZS/lnUu9V4Zo0/m4dgdMhEQ9us8+DLVhcJ74jK7ou2/6Ji/9yR5ZxOZJP/u944UGWEwCv54+1CD65ZLvjrOOxCqj4xGjsqyf/C9/"
    b .= "yPd/8BfkU7c+IzI2hWnWxHV7SBTjjh3n3e+4hg3nbae1lO51l809FcRBbIS5Nrx9z9uomraXji6B+iCdF55GFw9BVEM7LaJ1ZxINDxYmVc64vBlSTndPw4Jd"
    b .= "h7VhfUN/X3VwuLC0FKzz4coshyDXjtIvOWlp3+9snEONhAy3hRZQNCzPtyTX67P7QqmbP8VLck0b1bValBtTX7gpiQfLz+kHFzCHcGz9vuWpVM9yVMJktnQV"
    b .= "Z7cVMhefldVtzZjDjz0HcLJ2Bc7g5DMAPALOWXziGenMH/IlXNORMBG0l9KsEsqiBec5a3sZlmfTfQQUbJdoeBQZ3YTrtpBKHeZfIjnyMtQHMKLocpvzztrE"
    b .= "9kvO9w65qHCOhYy+DH5Sroo3yyqhQ5hkA4BTb+cPRmwYMTz+mb/XH3v/XvlvH72Nhdok0eig34TE+Rr6rmuZmqjwrg++m0OzSiUO9vvL5qKAiLCy7Ni8+wyu"
    b .= "vvwsdGGRyEQQx9iVNr2D+5Fa3acNV0epbNzuTSoTymryPvU753IjJtTIBKJaTcNyDbnW04earPa+vy5gmBDwSA2kbXZXxhRyYz/1y0np6cFNqX8tXQuQHihp"
    b .= "CBpo9cGrV+3aU+5AH1NhVR9LLwjqGmAMdFbSkHQ+v7ydlLSemZl9bgFObgQATgkGgMJe8+ChQytRd/GxVI/z08tEPoySpAlBuUBIub2JYHEmyLTyYRczeRoa"
    b .= "NXz8tVKh9/JTaM96h2EUQWuFG667VFwjxqQe8HzSZJ+phMxl1iqXgM8M1JLHOLzCT+Ikserj+YYjDz3Ev/n+vfzM3o/Js/OOaGodItbvH5A+wsQROnOU7/3A"
    b .= "W7Q+NYLtpOsb0jYUG9z690aqtBTe8JZrobusagy+wEGV1oEnfLlbFLERtc07wYYSSYI+hj3w2YFEBiM2kK5eyrXaibiUL/g1Q179L9Vw6ffCZc8XXcVcVQvC"
    b .= "1dyjn9boTXlA5vXXoE6BqqaLgvxF4dbn+fNypl1OSXbqi7fYbuikC7SOkkagfTjoQ1jGi7Jq1IrXAJYXSnhGjGIt0ms9KKBc95F/gPt8feCkVwQC4Lpbjd6G"
    b .= "i233y13bfTPGaF6j3Tkv5ZujnqDzMIr1GsDSDEXFFvHJPetOB5dOKlG6h5/xCUI4rIuIq8rFV13KUhsJt5EuQV5NyEPWnOJ8qIVqUG8PRJXEWkwlYsNELIvP"
    b .= "vay/9dv7+OTnHxKtjWImN6A2wSZJ8VAVTGSwi0ucu2s917/7m+TQjNNKxXsNSx7v3KfstZelZTj3kosYnxyUmU7iy17VBkiOvgTdJTAx2uthJncUOy73mSm5"
    b .= "8z44aipCRRJ6LjjqhN7SQqnUnTEQGUVtYHdLQAukcr1PxQiwGyA3WzyUMdHsaLBSN+S3oXZSQo/mjZDUpInTNrngMW2XpD4mXf2YHDHBO8Kmhu8r3ZciZmXO"
    b .= "p6Nnv8WIJG0q3cUveQvq1v4Hfd3hVNAA8sUQld7C7aaziF99k2HawPI85ZRgCtVx5bgfwMD5YiY25QuJxK3gZg9Bpe47227pztMmmNpxOq2W+g0p/AMpzao+"
    b .= "e7W4LG1XSkShC0tUsdbSzeL5usgnf+PjfM8H/6381Re/KkxuwgwO4GyP0tOzlXNikNYiP/D979FWFGNyl4QEbkXxZbggP9rrOobWj3DxeadDu+39BVFEsjiP"
    b .= "XT4GcRXX6xCPTBE1agUjBcCVJHcYxYvNABUTg+ulTfRa18rSPBUKPhIJ1GMhsIBTFHqc+kfqqnDgat33RKI1YFL5g0OmXYx7+eXZWHkkWvULglJXincVWVg5"
    b .= "MuvXC5fqUUBhP2QaWPh45WvWqkDJI1jt5dQBmDZGTCQrM73B5UP3Abn/62TCqcEA0ozAkcWvfoX24kyREaieg64sFQsrIOXCqXawPOORDD77r1rDDK7D2R6Y"
    b .= "Ctqawy3M+y23xEC7LeecvR3TiH0CjKovqd3nNU6sI7EuFwC6ilj7NAf1i2EaQz6e/8AnP88Pvf/n+c3fu5W56qhGYyN+X0DXr0oAqkRRjJtb4LprzuL811ws"
    b .= "s7M2DRlm71Ocs6izOOvyZ1ln8Tscw/m7z1S6bc8QjUGTHnbukK+HkPTQyghmyJc6K+rbm5J2myPBKbY+SDQ26stkZRtnxjFLr0wTWdBs+igMxortrzYWIDTX"
    b .= "lgKalr4LVzOE7PayNlZ6cIHCkhmXaSHZF6fCaDVYP4ZBElg4csTPn1Xx/nR8A0ZS4kcazofi8tw0bS95IVRs3+6Xcnfmv3rDc194zl998xoDSEHZu9e8+OKj"
    b .= "s6a7dK9HvKSF6gx0V7w3NY4pZo7xHu/WMvk+gs4i1TpSbSI2gSjGLs74zT6z5Ziuw9nnbKOTTtZqzdAYjLDWYTKZKsLEaMS68Yi4mtqWq4RTNhP8JLGqbJgw"
    b .= "HHzwYX7ue3+OvTf/MQcWDNHUBKJWbJLVhVvddT9vlKpb4ru/790cT0tmu1TtFfVbZzWGI+pDEbWhiPpwxMCwoTEcUa3H/P/be89wu67y3vc3xpyrr7V7UbOK"
    b .= "JcvduBcwlmkHbEooESWmhkAg3JxzSULC5SQRDpdQQzlJCCXBJ4UqwFTbFINkG/deJLmp193L6nOOMe6HMWZZW9sOuScECdb7PNLee63Z53jb/23NANaduh58"
    b .= "Y/cTNiivx/fYAh4dYvDx+kdSrpRlLE/qGOiPblUpg/YFld6iC5OBMRqyWcYPH6ZdbaI9gTaGEOjN2t+jZ5SOBsTRk/RdpxqRRth+Os03EkhpsZwcflE7PP6u"
    b .= "Q5C5/gbG2NZkQVSlmBGo+TkmjkxALmdHU5jUC44NAGUvLEL7OyxF6CiljC5celCd7jRShNQYg2hVb9sMig2bfuX+PxwrGADAFiSg/fb8jUoFLzKeZ+zDd5qn"
    b .= "Og3DK2zHWyGsLRcVWkjb3w0VIop9NiSoaoictF1yXAsu7YTHkhXLaAWQywpm9+0yrelpseqCc5ma1fi+IKcbfPEj/2pm5ubF69+y0RROWCnCpnETgExqoVoG"
    b .= "DY1hWY/gyx/7Itd89WYo9iBHl1oBpd3Y7mjMdHrhxsCfjxof47dfdSkrzjqJfUdCsplkYLLwgLDBwVvus71rhMTYThbGp0VxxRqhlq9gdNmI6Cl7zClt86n8"
    b .= "DGpuFmOUZQoNXqXHVqhFTrqVeJ3yzQBoAiEpnXAC3LPbbqOAbIapiRlqY4cRS1dDy9BWgr68ICNM0uI7Op675SiFPoEfY91uBWwKU4mb9JhIxEZNSlLHjQVn"
    b .= "6kEmcEriKbjQZNaD3rygrez5/Kygvn8vMzMNKJcxOqSDseOnr5PnlH5xcdfkFHASe1UaqjOu81L0uRAiqOOH9Z+EbsEfC3TsCICt1oX0Zg/+iN5DH6FnqYcJ"
    b .= "rfrzbGUfQ8uJn7L0rGUQCYAIasoUrFnvAtV6foZo6KRRhmK5YHqXjtBoIIb6JF/+1o/F9z57LZs+/gdc8rqXcnjCUKrPc/0PbqZ+eI6XP+9iymtXEjQ0wrhM"
    b .= "PBF549AONEtHPK675ttcc81P8dassoM7dWhj5fU5K8RKJdtlp2ONue467YCh/gyvefOrODxryKRSko3WFEoe237+IH/+9g8L+vthznb+JePD+Jh44dt+i3e9"
    b .= "/w9Nq9gr+vt6mJsIbK9smUFVpxBRApDSiPwgpOcwConSJlZkkXATuGbEK9eA+Wls8grPI2iEHHl0G0vWrKZdtxZAyRcM5g3jTchGDpygM+AQ/UxZ1BF1dAeP"
    b .= "/4u2S/VOEOnPIbUHkWfW4WYIaIUwXBLkpZ0ZIJShmIM9DzyAbhlkj4t6kN45DWHGZnzyeTwoNHpgbl/fJqLRrEImF1kNBul7ojHTKNC8tQmwdeuv3PyHY8cF"
    b .= "wPpDRpy/64Ztojm3I84HMMZK0lbNxlW9KE9I2PCgjpB0YR92tujMR40RBt2qJqcwhrLnid5SUUT9G7xsHrFiLX/10c3c8m/fZ3RYEGhBT28fXl+v8XyLbtll"
    b .= "kaxo45gzX5LM7zzE5//pe0aesAzdbmEQ6FqdIVnj+ZeexKXnrcRvTGECdVTCmfR9zPQUb33ji8kv6SdsRZVjkYlsF1pLGcTQEgqjK7noec/i0udcwLMvO088"
    b .= "8/nP5rST19NqIoo9BZYOlOzEIwAhMUGIMcq+aWMQpd4FtjaA6MTVsM83bMHAmrVk8rbDsFV8GjIF9tx1PxnhuuwAgYETeqTFAUgy/BcYBJ2Mm+L09HzXxcCA"
    b .= "JPFqcdM/PnZqs+gwysCqCi6aAUpIfA277nnI9pHQKtl4ocBKgcudDL/Qp3H/eRlrrUbSx2p/jfAQrfn7ph75zn7Y5GK1v3o6diwAgA3v97ZuJczUp7+jtTkN"
    b .= "z9NoI+NioPkpGFwBtnlIUqstcC9E2x54EUJvTEpAADpEFnIEMmskWmgkrTDE6Db+khP44Ee/wqaMby572fNFvR0KpQ3amZ7pmv3olG0FKwqCj//Dl6gFGeFJ"
    b .= "KyB0rc7564a4+sN/YOTwqPA82Hf3A+ZP3/t5MaWLcQ9BKQWqWuWU9cO84LdfyMEp7YZ5pnF/63J4AkyrSX/e8KFP/5HJZxwb+5iJKmJiVlEZ8MhlCwYm7cqT"
    b .= "YMIAo1SsoTw/1RAUiLLXokcY3R9CotqG7MhK+lcMMnawiShk0VpBqcTe+7YbdfCQEJWlmMDQMIKhoqQ3p6gGBt8l5aTb7MZTfyLmFPF/HcwUuQKxW4AVhEnz"
    b .= "tUXIMaCIJ/Xad9bW0JczDBfs6DBfaGRO0ti9i5079kFpGO0ancbSqcP3SkmUWDikgL/059Ev8ylgGgHSM4QtvNbM9wQYNuBFFu+vmo4hCwDYajsE5Zvj35GN"
    b .= "GYP0k+qXDslKtCrsfvELMCCc7xyFoKKpLI6kJxBSiHRDapCEraYxg0v4wCe+yY1fv4F8xaYNJxZn4mPacJ+m0iN59PYH+MmN9yEH+tFKYZDkdJ3//p43msbw"
    b .= "qDg0GbD3cMDKZz5DvP53nm/MzAwyYkJpk0Xe/rZXUc9kEE57inTJrLtGo61PP1kL+L03/QVXvXETr3vd+8xfvOdvaLasT68EeOWSSCImEqOVFQDRXYiozVnq"
    b .= "2aW0XlTbYIzV9q2Mz8gzzoJmzWIZBmRGUq8psWfrzyiUcWnAtux9XZ8gUIl/nih0y74xf6W/i1yClFI1qVZgHYpWLPZh9EsE+InYSGwrOKlfxto/DA3FEjz2"
    b .= "45/QrmNDph0HWSBe4gy/hZ8vsq2UNve/Pm9rVKL9pfREfUKVGvt+AHCsMD8cawKAzQoQ6x+/7l7qYztsONAFqqPUykbNhgZ16oXFK0eAUS7cpJ0lEGkY+7ux"
    b .= "zm7MX74QUK3ygotPZP2yCspkxF9//nqmm9r6c1En4HiR2j1DBBWjueYL3zC6OODSlQWm1WZk6RA9y04Q9VlDLuNTyEjGZhWnnrwKCNxQEImenWPDJSdz1uUX"
    b .= "MDWj8f0kRVe6W4uMX+HZnPy2Nux8dI/YtW03e7ftEY/v2Cd8N6VHGSz6H60vYSz4qJUt3VXKAnlxRaBLuIxQeg0dM+6FoN2AofMvRfo6bpxhlIKePh744VYy"
    b .= "tTr4EmMM9RBGS5IlBagHVniahQh5R+zcfpZkU5ikzn/h9mmJETFf+lh0HlNiR48vLcFIUdIMreCWBQlT09x3423QNxC1OTfxGuk4iQbTqUDsxzo5V7SfttYn"
    b .= "s+NEwKojhfCEqE/fP/3oTx6xPt2vPvwX0TEmAIANm7x7IPCa899BKZBSd5hes+NJckVHLN4aiyYMsYa7e5+en7wwCaoVGE/bSILAgloEAcMjA+LTH3+XGalI"
    b .= "jMyipU2/1STuXoRoB0oz2C+55fs3cu/9e4WslNDK+ZGeR22+hhe2MdKgQkWjraiUPQ4dGRcYgTR2wWdp8NZ3vIbJNmRER6mTm1efmMC2FXjIaH+Jr/7gb/n6"
    b .= "9z7N167/Wz77pU/glTK2MRIQ1hrEPngkFLEREGcTHfXIjZApk9wk5xWCsGHIn7ie/hOXQb1uu7Zpg8xnmTw4y+4bvk+pXxA4FVsP4PRhL27FnbYEouPGf6eY"
    b .= "Ou44FL3HyApK87W7/nSHZvsjeVjReUIj8IXhtEFJ3fWbVUpT6hE8eu03qU63kVnPhXhju+doQ2DhQMU0c6cBC9d5mbmJuIGK/dwzqAC/OftNQHP5rz79N03H"
    b .= "ngBw5pE/u++bYu6QAeklKWcZm/jTatLR2TYdNG7VSVaGBj8PqESgmzaCIF5RAvDyeeaqTXInDPPx//UnDIsaqmWbeGJMp72mAV8iZqtc87+vRfQO2qGSWJ9X"
    b .= "ZnymZpr86FvfY+WopFj2GV2SNeLghPnSv9yAKPfZgaETU7zyxZew9MwTqc0rq7lNxK4iWczus9AYvIxP0Ay5/btbzO3Xb+XOG27hx1/8MjvvfJBC0cb92y2X"
    b .= "fRap9IxvzX5tLSI7ADMlBNwijoWPiXLro/C2omUkSy9/LjTnicKyJgwR/UPcufk6I6cmjMhJhDa0lRUc54x6BHGynMvNjxjdMX4ilOyNdm6jFyj5mNvjD9Pf"
    b .= "GeMEqLvuljI8Y9TOUGhrrOWX9wj37OWu796I6B+w0ZroAasQEwYpCdD5fJKLSZZXxzwHz4fqrAWrPZeXYrRBSk9Wx4Nse+za9Po+VujYAgEBuFpjjGgIca83"
    b .= "sPY+1b/iXFSgiGJ5qg3VScPgcoH0XG6nsYtaSEzYTIZeaIUo9iQvUcJcW4nZ2Zrxlg66QEILNT6FarWZmzUiv3o1H//EH5o/fvcnmDg0LnQYIkUi+FuBZnTU"
    b .= "4zt//z0OHKrjjfTYnH7HVFqFiN4B/vafb+TJXUfMGReeTWNmimu/dbPYP9NClsuotmKwz+PVb34lh2YMGU+ixQIQLiIn50Q7RE3NMSlyfOojX7bD8ISAyUku"
    b .= "f8dv8cfPPovqkTqHxmfAd0Co1gg/B9J27wGDbrdIgDf73DSdjTjTdoKQHuG8of+Sy8hd+21atRZkPAwG6fvMTRnu+uw/cv5738vEEUUm49EIoT8vOX0QHhwL"
    b .= "KWZTmIaIFS50AIQJsGaiXxZSZIKRYjyTQjSExRkaoeGsEY++nKDWtgBqW2mWliVbPvI5mq0somStewBCRbkkyedyYmK8jshmkmtIM/1CVyDeRlvAcOawS0qL"
    b .= "t9IgpaxP/bz62I92sGmT5Opjx/yHY1IAgDOTwmx1/Jpmu3Gu8X1DXDgjYXZc0LfENgOVEdiCXeiNeQia8aIXxYpzeQ0i49GabZgj+w+wZvVK6g3Di557sRnJ"
    b .= "hZx6/jki0IK52YCBM84UH/nkn5qfXf8T+k9ca3uTunh5tiSZ33WQr339J4iBYbQKI9vVkksWomeA67Y8Jq776UPWnq9U8CplhJchPLiXd7z3NSa7ZAA9qUTG"
    b .= "9zrM5DRJJI0GnHTqevOGP7gCk8kITwiDNsITIHTLnHL2maLVAlWdNVMzVYHfZx+ICZG5klNGIUIYdH1qweLFzhcwyRo3yX9WoyqNXykz+NwXcfArX0UMLcWo"
    b .= "EK1C5OCAeGTrA6w46wcMXPliZg+H+Bmf+TYsrUgMHo9M2CGqXnrEe/oaojMfhbUZUhIh+VSYOD8H4TImhZ08HGg4e9RjpCCZdxmVYRAysNznya9/iUfveBw5"
    b .= "ugwdWO0vMx56fJxzX/JCM39gj5jYO4PIRU1QIW5Ek76mhcIgwqeq08lAGgDhQ7MmRGPsGiBOdlvkNf/K6NgUAFutlCxP7vxGa3DtB83gqoqNNAsR5wTMT0Gl"
    b .= "35lbLrNNephmDdOqgV+yPQWLA+AGa0ojUWTE/l0HzOnPhSPjmtEzzxQbLzqTWgtqVcjlMszOaIonncprzzmV+XkI2lbNBKFmecnj7z74VTPXzAivIFFKpWJC"
    b .= "KVIar68C9FhPxROEjQDG9/HqV15oLn31leLQlCIXJ/1YSmtKASAFYQBe37B43R++BVdKICJ3XfqIas362xMHjzBXVYhep3HDEFHuwxiJMTYjUdenkxNJrBWR"
    b .= "ag+Qjt8nyW4SapqRZ73IHLrxRmHqdcjmrXukAsTACFs+92VeumopuZPOpTkZ2rHcbcPSskfRg/vHFU0lyPvJ8aOTxtE0E3VYTjCBNMWfRwaekyVCQDM0ZASc"
    b .= "t8SjLyeZbzvmb4cUhnzmbr+Vn332G4iRVTY13B3dtALyvVnOeu1G8eNNH3TNTyImj4TPYqI5Ek4a/AJMHiAZf+z8Ei/jedN7xpdVH/3uHruu1SIH+pXSsYcB"
    b .= "WNJs3OiNj991WM4f/i5KCYSnYltMejB10GIC2bydIYhbCe0GpjbhCjwCZL4XUaxYYWAM+Fke3f6EEBqEFDQamsPjinpVuwnlFqFvN7UYOxLSbtnjamUoVTx2"
    b .= "37OdG268H9nfi1Jhao2m/US7j9IapCssOjLGqnLAX139Jt76P/9QjM0LstKL11fa3xek3AHjqtlCw5EJxdiUYnxSMTZpfz80ppibDyjm4fHtjwtCg5TOJTIK"
    b .= "0TNi49xCYnSInhoDmU1OauwMgE4h5EKkqYBA0Ib+3qIYvPxlUJ9xbcSie9W08n3mhqs/hr9/G4Uhn3Y7RAjBXADFnMfFyzMMFwWNwHbmEdElmqiLkMMhjHE1"
    b .= "BUnoJZ4JoNOYgXPJNFQDzVBBcPFyn1JGUm1bPg7bIcVhH7XzPq7/60+i+pcBqZi/72PGDnPpVa8gHOqhHTQTBu5o/50uRFvgDwhhs1FnjtjQX1QvID2F0Xjz"
    b .= "h766Z88DM2zcmEoqOHboWBUAMfmzBz4jquMGz0/K1rwMNGeh1YDyoB2ZHTGi1qiZgxhXDadlDtG/DIKWXVj5PNsf22ta03VkRiKkION7iLhNt3GyROD7bhCn"
    b .= "semufb7hms9tRvklEc8yfIpX6nkShIeamKIvnOUPfu+/8alrPsBZL30eB2Y00nROxk2Q7lSzS+vYxv6o73lkfInveXiexPfs70L6eAE8eN8OKxC1jiQZ9I5i"
    b .= "AjebLmig58Yhk00425g4tdn+uSBsGsXujV3na555EXLd2VCbjIuwjNKIjKRq+vjhez+Cv/thcgM+7VaINNAIoK0Epw/5nDPqUc4IGsr26IuFjUmeASnBEPOb"
    b .= "7gRHW9oet5QRnDvqc8aQT6iEDfdhCNohuSGf8PG7+eGffZCmN4zIiDgsKaTAzM2yfsNZrLzit5ibtJOZO8BGjHuWovOz+IUZy/QzY276jwP4tQHhe7I6oQut"
    b .= "I9b83/zvr/VfBR27AmDzZsWmTbK554e3ybmDt9j6VlQikQVMHkD0jBLZxTZfIIsZ2xvHn4Q2eCOrQbWt3M5kOXRkXux7/AmKBVBapzrNkmJEtzCxGry/T5q7"
    b .= "r99i7rz7MWRvj+3iE2+RMJOU0rbkmpqlUJvg9S8713zumvebK9/+GmbpYWpKkZEp5k+7w0AC0HV+ngiKiGGEA+8MMiOoHZrioR27oVCwJcdhgCyUEaVhdKuB"
    b .= "lpKwNoGuzVnGTXXFiEehxIyXoPFxdZ0QNJuGymAPwxtehBlcgWjMWWEMGK2EyGeY0wV+8N4PoB66xfQs8U070BitUcYw14ZiRnLWqM8Zwx59eYECmgqayhBo"
    b .= "a43o+BocBmEMbW2oh4ZGaAek9BUEZw57nDvqU85K5gOn27WmHRp6lvrU7/wZ1/0/H6HmDdkGqa5vIbhGqO0aS05egyr6zq3oEMmWtMKGj6J/0YOKvtd2HJ2f"
    b .= "IVVjYccOzx/56ewTN97Hpk3S5bgcc3RsYgARbdkiAe3VjvyNbs4922QLIh6z5OegOmHn+3mZ5OVkcpjpg5h2HTwP3WzA0FpbSqy1kR5CKcEdN93JVRedZara"
    b .= "jolPTHCRuHc4E9wTZOsN8YV//Baid9CNLY8u0loI0gMjffRcDdGucsVzz+DVv/tKRtafKCZnMdUxRcaXtuVXwnsJ8Ja67dgnTn1PvE20s71ApTU9PR4P/fRu"
    b .= "pibryJFedKBsa7TRdZhsEarzkCugJvZCuw05kTJrk7bcHVcQV+ckX0gMrUCy+tRVjB98Ieaeb8PsHBQroGzGocj71IJBrv/LT4lnvmkXS1/xBmarENZDPF/S"
    b .= "DO3dVDKS/kFJK9TMtQ2zLUPVuQdRYVKEg0gpKGWhkhX05CS9Och5EmWg5rLCJQYVaPyyx1BRse/LX+TWf/4uun85wncJYCntrcM2on+Em774XRp1wcXvebOd"
    b .= "G5bW8JCY9Asejw2x5u1EqnbDzqSItpM+NGbxG5OfaANs27ZISOPYoGNbAGzdGsIm2X7s6h/I/tUPmZFTzkC1FUZ4NjjetiZdoceisDJj/br5afTUfkTfCkxj"
    b .= "DlkZQg4tQ09NCJ0rQLnCLT+/m42/f5UQvgWzopx1k+J+gZ3RNzLicd3nv8veA/N4I6OoIIy4w4boMj66WoN6lcsuWmde/5aXipXnPYPJOhwcU2Q8KTK+Mw/T"
    b .= "FmT0q4gNlg5hYOCo2heT+kBgQ3hF4Ic/vBnyFYMKXU/vBmLpesJmCxkGtjDq4I50h5pYq5lUFKDDyo20f3RVQtCqayqDgyxbOcR+Xo68/RtGN2siKqoxygpM"
    b .= "NbCUm6/5Pic+sI2z3v5WyivWUZ2BoBkiPUlLCVqhLW3uz8FAwTK9MkeXFEthOyBHEHqooRZE+KVGhQaR8+gd8gh37+D2z3+BXQ/sheGVCB0mYeHoVlQIwsdo"
    b .= "hRhewl3/+g1Gl1To6x8whIdFxzxArThKYsdSW8HEPlf2G7mERiE8KWd239ve/rUfwSbJ5mMP/Ivo2HUBItqwRQJhtjbxEdGsibhAwxji+YGFXlv0EycGaWMO"
    b .= "7gDPR2uFCjVy6SnQrmMQyJzP/v0z5uGbb6OnR9jOP/EJU2U/xpAtSpr7xvjSV36MGBhEh6FF4QV4mQwmUOgjRzhnZcl87MNv532f/nPRe+Yz2D+uCRqabJRO"
    b .= "HB0y9S9NJpE78XbRgjOpf6k90NpQLEsOPLTd3HPfk4hySWit7ALPFxHD6wgbVdo6RNVm0Ed2OfR+IahF4nmYhdeYPA+BHXhSbwhWn7uWXDaDefbrhMhlXft2"
    b .= "hwkYAzo0YmSUnQ8d5Ib/+8/Zc83fmYo6THnIh4y0DUe0QmlNMzTU24ZWCIESGG3rIYRLSlJK0Gxbbd9o2zoMEypUaCAnKQ97lFoH2Pm5T3P9uzex65FJxPBS"
    b .= "UAEmHuyBA4mbtlO0a+BptEKMLuf6f7yWxx89CMW83Wfh8+kgbS3Q6TEbco7y/sEqoVZdZOvjHwWUW7/HLB3TFwfA1q0KNskT9b9tllM7t+FlU7FU22gDL+c2"
    b .= "dqBNtiDMoe3ooInwfUTQQiw/w9bPa2X/5Svim1/7AaVQY1zoJwIAo3feUpqBiuBL//Rl5urCjSwweL6H0QZ1ZJy1A4JNf/E688Ev/LVYedkz2TdlqM9pMr7t"
    b .= "yhM381xsHdHpUnbgT/GX9tfYDUgxaKAN/Xn41le/K4IwizTaPpNWDTl6IjpTxrQb4OcwU/sw1Rnnsye+cHQa3SFgHAYQgW4LrsuEBvwSp523CtNoIV/4ZkTf"
    b .= "AMxPWKFsLQth2i1ET4lmYZC7r71F/PDd7+HQv/wtxalHGegXlAc8/LwFYo0y6FBBqNBKodw/7VwL41qfeZ7AK0hKQx4DA8Jkx7ex758+zQ3v/jPu/e7ttEpD"
    b .= "iJ6iBT6jq45wo8YclAZh9YUwsDKuKjUYVKbAbLUucO/WPvRUIlD08MECqiqww2j9TIJBgcbzpDe7d/uJYse1sEna9Xvs0rHtAlgybNwmt22mXTjt4PubrVVf"
    b .= "N5m8TmauK8iVU+mvxo4LmxtHTO2BgRMhaGAqg8jlJ6P3Poou9iJLeR58ZD/3/eRmTrliA9MTCt/3YnNcKU1Pr8feux/h+9fdhRxcDkJjhESNTbBkKM9V77qC"
    b .= "y191JWG5JPZPGTyjyHpejJxHsfq0dk2Hthe63YsCfwvyYCIjRylNseKx995t/OTGexF9S1BhYM1R1UasPBvdbNlOvH4GDjxA0haNJM5IKgqQNj8WAhAp50R6"
    b .= "glZN07t6JSeOzbLz0XG8//YW9O3fxTz5IBR73XWouDGLGBxiPtDcde1tZH9wC0tPWW2WXXAOPaecLiojK2GgFwUEgAmTZ+F59tVKY/95zRrtg7sZe+RBc+iu"
    b .= "u8WB7fsI2wL6BhCDHkYFiduSTuYJ2zB6MgytwgRNGFxlLaXxndaXNxrh+6n8g9S+sQkkLLNn8jC+xwqQTOT7G5C+oTknZfXw1du2b2uzcZvH5mMr8WchHQ8C"
    b .= "II4INK6++hsyN3KrWX72MxGBAjw7HzAH+R47ATeOxfqY3fchRtZjWgrTbCDXPQuz5xH7kpWGUj9f+NxXzCcuvUBoL+9Q7yQGXpKaT13zLUxhwBYSTczSW5K8"
    b .= "9o2Xmxe99iVCDg0wNgVmwib0RA02hQCjDaHW8d9SCo5qQZ5msAUWglkoQaIfBoSwYcnRDOZTn/lXEfg9RgojjLTa3xteCUNr7bzETA7ZnkPvfRiyJZKRPikG"
    b .= "MTpOQLC8E9Xyp89vYuljsPdTnTWccP7pzEzeztThMeRFL8OMngj3/th2xC32EvXTM4EFTsXQAG1l2PPomNjz0LXI3LfpGSjRNzpE+YSVFEt9xh8YFLn+MsaT"
    b .= "qLmaCcbGadRnmdm7j9kjE2J+fBbVNIJcCSrDtjxBhZjQTeGNekNEpEJYcwnkS65Tr7Qh5KETbYLD9F7IFGJhlZBMQqpRUpBnZ08wddDNoozaqwmFzHje5K67"
    b .= "37d98+arj3HfP6LjQwAAXL1NADo7s/u97Z5lN+nSAKhocGhoTbsoy01ryJcwBx+1EYF8D7Rq6J7lsPxkOPgEutCDLGTZvW+Saz//b2bje94uDh1Rthef0hTK"
    b .= "kv0PbuP2Lfca+paK7Mw4L77iHF71xlfSu2aFGJ+BcExZHz/O5otSUjWZnKS35MUWcaMF9brtTe827VQ0C3+PKYl9R3+225olSzxu/vL3uOvu3UaOLhG61bbq"
    b .= "st2AkzfYSIBRkKtgdt6EadSgUkwWLCRSJoVRpE7jWD8SPlHiiyFCJqWAZl1w6uXnct91t1OfmECsPB1G18BDWzA7HwThQ6FsnU2lMUFgT1kqQKWE1jAzHzIz"
    b .= "Pgb37wfthgzGwg+BMjZ5yc9ANgPFIURZuFLnMJnZIH3X8ZikRiQKD0/ugaWnkDxMbYHj0ZNABzBz0Grz9Dh6gdXycUt6AzIHY084oSmT7WQWUZ8mX93/vqtB"
    b .= "w7Zjqurvqej4EQBsVmzc6DU3b745Wx7+Wrt44WtAKIz20AHkStY0iwY9SAEqRD9+C+Lcl0O9ganXEKc+D3PoUdAGbdrIoSHxpa/8hHMuPpcVl5zP7KTCz3jU"
    b .= "65rhdSfye+96tTi0b4xXXvUSRk5fy9Q8HBpTZDxBNpO846iLjzKG/j7JzJ793HLbvTTqc+SLFdafvp6lp5zKXAA6CSJ0MHs68zSWBws4UytFsddj6rHd/P3f"
    b .= "fU3IgRHr70oJjXnkshNheC1mfhakhzRNzBO3WwtJR9oq7dcqhJupaJyZ3dGKQwvHQyYOy8WlxsLeSyjznPWC87jv+rtpTU0h8jm44KWIdediHrkFDj5pt8+W"
    b .= "bFq2Tnx6sFEDynmEKHY2/BCpBxT58cZgdOCYXiZtt9sNW63YPwLtlg0VeL4VeDJjTX3Ph5F1NpU82i9swbIzrZUwfwQyxUQISB/mx2HscRg+yfX6m4fZMbvW"
    b .= "osszKDCemNlzfe2J638MG71jNe6/kI7Z+OTitEnC+03vystWz6945sO6b3meoCGwY3WgOgnT+5xPZ+wLbFURl/0uJtcLYQtRGYDHfop5+CboHUEYhQkNS3Mt"
    b .= "/te/fox6aZCwaWeUuhoecj7M16FWVWQ9YbMG0w69i+EpbZl/2/U/4sMf+hdq022b7lbMQDnLc595Ou/4i3dRo2hbV5Eo1rSlnXYL0nxgtMZkBCOmat7z1veJ"
    b .= "7YfayGLOgmdCQHMW73lvR/t9mKCBKPUjdt2Mvuf7UB6mY9ClEAjPx8zOsvaKy1h51e9TnVR4XpQRGd8Y0cy9iJI2X/Z/rWy0JJyf4r7r7ibI5REZz+Yg5IuI"
    b .= "mQOInfdi9u3AzM1ZzCadjRhTCm1c+GDi8m/3uQ5t3/3AzvwWA0Ow9mzMSRcjxndjbviirQOJSsEF1vw/4SzoX+am9kZjzwVki7DzDudG2ilSsYYPWnDBK6B3"
    b .= "Key6zwoBPxcJJYOf02L2kPYP3XVesPMnD8PGYzbxZyEd+1GADrpaw6vl7N6bd3nze/6Gdkvi+bZliwqh0GcrBGP/zy2oR37ist8UZm4S1l0KAyPQqlo5kfU4"
    b .= "NKP50Hs/Rr/ftj3jtUYamJ1RjI1r2nVNLmPbaSWx8eQ01gKV6Nkqf/f3X6NmKlz52ufz9k2v4YLnXoj0c/z0p3fQnKvheYkKjkN8pPghhbzHbKA1ocCMlgwf"
    b .= "fu9H2b57Hq9cQIeBwfNhfgJ5xnPRxSWYoAFSIoI5zLYtLkyaGufbEVu0OHgH1heHH901xrUCEQaQvugIFFR45QHOfvF55EyIaStE2ITZKUxhEHPhK5C/9d+R"
    b .= "L3kDopyDwHUqjm5UhUmERqcy77QD8FpNG2qcn7QJYO0qlMpw6oXwvDfBC9+JWXspzNcwI+sRF1/hohJebDmQK8K+B2yH6UzePRNnWQRNWHmeZWwdQDT7THg2"
    b .= "cvLgDXDkMcv8Xja5fykVSntycvcng50/eeh4Yn447gQAwGYNm+TA2LaPyKknn0BmPFw3PaS0mi4agW005EqYsScNh3bYbC0dYlptOPeVEDYBgw5DvIEe7n3o"
    b .= "IB99z0cYKSjLzFqT8Tx8TyLctLKo22yH7hKWKXwP5mtV5toKPyM4Zf0K85pX/Dfzsb/5H3z9Gx/h41/4f/F7h1ABwiwwvmLeTzF//J3RKCE4YUCIf/qLD3HL"
    b .= "7U8Kb3AA1W5j84BnEMtPghOfianNgDGIYg/m4R9hWk27YKOyuQ5AIZIyYlFbMBY+Qiz4WiSCwpH0JEFDkykPcs6V51PKGky9hcj4ELQwczOohkavvMBiBEHL"
    b .= "VSMa17ehaAESo7GxAGX/SYMoFhGDo4hVp8C5z4fnvAGufBe88B3wjCugfxmmVoP6rF0Ds5OYkzfAqefaqlE/6tAjbB7E7rutb++lQnhRQdnyM90Ldu6SUXZ/"
    b .= "FcKOm2yr7xifMBov58nJJ/cMTP7kA9ZC3XxMo/4L6TjCAGIybNwmj2x+sFYsL/nDRmn4elMeUARKokIoDUB9ymEBLjSYLwu2/QhGVtmX3qpDeRBx7ksxd30H"
    b .= "ekZQrTbeYD+3/Hw7H/qjD/Cej/65mfUzolW3TS4SpoxSZ41zj2PonGbLMDwyxLknLzM/v3mn+MTHvyb+7rPfZM2KAc484yRe9qZXYbLSmLoR1qxOWbtm8UJx"
    b .= "HSpEzmNpRfO5932Ia7//EN7Spah2w/q07QYU8ogLXoWu225IolBBTD2O2XkXlIasRosKVZR2AyuJw4ILQ91pCzxKkbfss6DZt0h4QbjDteoaP9fDM668iMe2"
    b .= "PsDEeBV6K86NUIhmHaGTnAukb7s8Xfx8xInnY2anrfUSSRdPuupFLwlXhqEF+xo14sYoqUlHSAkzU4gLXwlTRzDTk0n772iK1M47YP2lgGvgIT07MEUIWHoq"
    b .= "HHzYIbbCCgk/YxXL2JOw5GRQbWv6z4/5/viOd46Pj1cd8HdcCYDj0ALAhgU3bPDrT/7oBjm965/R+EgvjFdkZTTJ1zfaMn27AQ9db9OGMVCbwSw/G057Nswd"
    b .= "AT+Larfwhof4+e07ufr334c3f4RKv0ezHSZq2aRKUh1gZv8WeALmAp8/++RfiTe/4yWcfPIStNE8+tB+vvG1m3jPW/4Uf3ZciCzx8TqUskgYEQyttqLQ5zHC"
    b .= "LB991yau/cHDeEuXWOaXnmOEOvKS38GEHhg7JEV4CnPHNzHZMjFELiRSNTnrsjMgCF05b3Qm0id2t5moeBFzeCcutxhJT6BamiDIc8pzL2D1mcuR9TqmHcTX"
    b .= "YuKa+fhkmFoN0wK0B2Qxxrf/AoFptjD1edtya37G+vLazSuUXizIFtwApt6E57wB4Uu3HoQVGDJjrb/ddzvQz12L59ntskUYPcW6BZF1pN06as7AxE7wCxrj"
    b .= "+d7Urv/d3vPj69mwwT+eTP+Ijk8BAG6yyiZZnnvg3d7YY/uROesKaA3FfosHRPMDVGgZf/82xM6fQ2XAvvS5SVj/XMSaZ8DMITtKq9XCG+jjvsfGxJ+86b0c"
    b .= "uP12lo76BJ4gCFWnrw4dqlN4grDe4N5b7zGv+YOr+OzXPsI3v/Uprv7AW0xl+RBHplo88uAjlEoWY4iOFQ+xcHymlCbQMLrMo7rjEf74zX9mtt61D2/JKCpo"
    b .= "WctGhdCaQz7rKkx+2Gb8aYMsVzB3fBVTr7mwlkH6GZiZ5dRLzmLZ2efB7JxthgqASKYBpS17YeLIBsJtE21nFtx7RG476Vmt2azCilPXc9azT6GnksfLlRG9"
    b .= "PfHzipF9rZG5LKKv1zFnYP1+HVgTPIrDpxm+w40xKSmWMmGCFsYrw4bfsZN6IivIaMv41WnYd7+1DqJmHl7GMn5pEAbWuB6TMrnmTBGq45rZg1LMH3ikNDf1"
    b .= "R2w69jP+noqORxcgIg3bvNm9D01n/eW/r8vDPzDlfkXQEJhQ0LcUjlSJ47Q6hFI/5sEfGSojgoE11mecm8Kc9XKbd77rPusOBC1kb5nDTcWfvvuTvPZVzzKv"
    b .= "ePsbhB7sZ3oapLIYgcPIrRurDcWSYOfD23j/G/+nGLnoTC698HRWrV1npFGE2EXb2ztgwpCop0+H9tVaExpBuVdSIWTL57/G577wfVP3KsIb6EW1mm6BtiCY"
    b .= "Rz7r9Zi+1ZjGnBUevUOw44eYPdugZxR0aCMWCvKFkLN/7y3mydseEnhpIebMGGdzp9uBxSDdwvleLuqx0BAQqe+0smWWWsDwuhF6BzQPf+tHTN3yKObIfmeS"
    b .= "O62cL2K234EwLcPQiYK+ZWCymFbLJuxEsx1EihGJJOdRpktyndKD+ixm+CQ47wVw1w+hZ8im8RoN+TJM7beA4NJTXQ6B7eNAUIf+5VaJzB60kQvjIgqZkmb2"
    b .= "kC/a0/84u/cH03x/eQYLXBx3dDwLAKzJtcFv77zhukym8g9B7oJ34mVDVODjZaBvOUzucuCfK+ss9Apx+1dhw+9iCoPWnJyfxjzjtxDZPGbHLVAZRgcK4YPu"
    b .= "H+HLm+8Qt9x0v3nD771cnH/FlbSyPnPzoAOFFLYySEhBvW5Yc/opXH7VFWz50V1866E9oENbwFTM8/wXn8+JzzidyXnt6gSwtfLagO9R6ZGUJOy+8y7zyc9/"
    b .= "Vdxz3z7D0KiQUqOCtvVDG1Wb7HbZWzDlpZj6HGAQlUHYcwf6/h9Dz4hjLhB+Fn14P5e8+3dpDgyJoFaD9DAMAwYtImBfJL5NoupNyipwvJcMx4m8dW3r7YXE"
    b .= "K0gqJYls15nffhdP3LyVgw/soFVt2S7N2VwcaYhcNDM9jdnyfUHGRwwOI1ashxWnY/qWgcxDO7BunGvnldwDnUKgw59xKP7cJJz5PMTkXszux6Dcl0Qd8mU4"
    b .= "8rhF/0fXQ9BIjt2uw9Bq+/v8YSu0bE8BDz+vjerd5K989p3hPZ+/FTb4sDXkOKOn8eaOGxKwUY6O3pSfGL3ybrXs7FMImxqUxMvB1B7bvSaK20phF5FWiMt/"
    b .= "F+P1QNsxRXkA9t4N919vE4uyFjjyshlUMzTMTYozT11mXvLKF3De5c8Sfn8f8wE0GqBCjTAG3xcMFOCx+x7kiQe3U9MhvhGsXbWCM55zKbMtiQ412iWx5ApQ"
    b .= "yoHfDNl5z1384OvX89Nbd0C+F1kpYQI7axAhoTqBGFgCF70WRAHTrtm1Xu5Hjm1D3/Ila7o6bpaZPHpsgtOvPM+c/M4/FXMNw+zWG7jrM19ADI0AAjM7x4lX"
    b .= "PJtVr38H1UllC56gowz5qEXilKw1GezcFuF75CpQykJz73bGb9/CwZvvZHLfJHh56OlxPRlC0Atwsjhf2rYvp92yYT5hoH8Qlq1DLF1v8/jzvdAOE2EQvdM4"
    b .= "YYiUj9IRpkDkfcz3Pg2twOYhRNchhE3yWXORTV+uzxJn/xllU4afuAWqU1aZWCxD4+ekqI4dyTZ2XNza88Du4ykBKKJfBwFA9OCLK599bmPphbea/hN8VMPW"
    b .= "4Qpp47dhO6nblh4ELavFnvVGTLbifEQJxT5E7Qjm3m/beHFpAFzqi8hk0dWGoTYrTlhW4lmXnsOFl11sVpx8ipC9PWgPEwaIZmgt9XwOMthl1FSIes19JiEL"
    b .= "mHrA4d1PmAduuVPccvM9bHviiMEvQaUspAltZx/pW5+0MYNcdxGc8UJ0s21NU4NNbDrwAOaOr1vcw6lWmcmiZ+c44aQhLvrAxzgy5VHq85j66fXc+ZnPIwZH"
    b .= "rYU/M8faF1/Gyte/g+pEiIyxgQXkLO7YcVEaI33yZSgUQcxOMH3fbRz4+RZz+OEnRdiUUKhAIWejB+mc+lj9C4gmr6b9+Mjfj5Jw2g0wIRTLiGWrYPmpmJET"
    b .= "EYU+jBJWYAStBPCMrYPUT6MgW0K0JjDf/4cEDI63c+dac6FdJ0GLODWzf6lVII/cCGHdWjE210Th5z0xf+R+c3jHc5h9+RxcDcdRJODXRABAZIL5617+jnDF"
    b .= "ef9AoRQQtDM2JVjB4R02PBSVeArPMpEK4JKroLwE6jP2ieTKNgT0+Bab+SWzdjFrbT15zxc6CKFaA9E2y4dL4rRT1nDS+jVm6bqVord/mL6RftACjYdAkPEC"
    b .= "qvUWM4cOcGDvEfY8uYvHHt3N43vHbTJjsYQo5BBom9knnbZszNqJvs+4AoZPwcxPES1c0TMIu27D3P2dWFCBQXgeZq5O34jHcz7+MeaCEcJWQL4/w/TPbuDO"
    b .= "v/+cFQAYzMwc615yOStf//tUJxTSZQKSHM39pTHKMq2XlxQqkA3aNJ+8n0M3/4wD9zxIdawK2QqUijYCq1SSMRnHFZUD91ICQHgJuOcwhA7tHKXtKmVdIN2G"
    b .= "XA4xtAyz/BQYXYuojGC8nO141G7aZydlghsIt39PP+y8C279NlSGXOiP5NqMhhMvci6CywasDFiLMGzD9hvt4/ei6lNC/IIvpvd8zzz57Zc5ZbRIG6Fjk36N"
    b .= "BACwYYPP1q1hdv0rrglWPfPNRpqQMPTjMODYY/bFCZlYAiqwvt45L7M54XOTxL5juQ+qB2HbT2FyrzX/siXnExuk56GRNsTVbNq8cqOQOZ+ecgZfGYTwEBi0"
    b .= "MMwrYVpzdQGebeSXL0A2g+cJjFK2aamQMeOTySDWXYQ48VloIy1egQEvi8gX4KHrMI/dCuUhYqEgJIQBI8tGuOzP32umxIBQ9QAjIN+fYXLLD7n77z6LGBy2"
    b .= "obLZKuuuvIyVb3gn1anEBYhJa7Q2eHmffAlyHoSHn2Dqji0c+PltHNk7CSoD5Qoia8ewmTTzRiW0qh31arDat9Bnw27Nqq3Tb9UsY+NZxpVuiGnctyAKQXjE"
    b .= "nXjbTWsdeR6itx+WnQTLTsYMrrStusPQWgfKTYLybP8I0TOAuf3r8PhDELV4M8bmPIdtq+1Xn+/ep4HKsP1MSnutj99i15F01YJShiB9MbXrH8zu6//geHIF"
    b .= "jnMQcAFt3arYuNFbunnzO/dles8wK88+H6EVOvDIFWB4LYw/4YY3CJcY4kO+And/E9YdhPXPtcIiaNlU0lw/XPg7dr+dd8L0AdufNFNCIUEohCeQlSLIilVe"
    b .= "xjAT6iTuHJGQQgxWkCCiVlzaKJRyYa2wDe0aIpODtRfA2ksw2R477CRqU1XqRQRzcPO/Ycb32sUZjUAXgBSYIKB/ea8J5g/TO9RDq5KhNoPtwqPi5hWxVhZC"
    b .= "JN2wheUFozRG+GRKHpUCiNoUs3f9nCd/toVDj+wiqGso9kDPiDXxlXIj0kj8ZxVa5pO+xSYqI9aSijQ9wnZ1jt5Fc866XfUZK5R1aAWBjIQ2ERJvzYdc0Zb4"
    b .= "GjC1BjxyJ2y7FUp9MLoaTjgNhtfYsHCoLcCHxNQbsOH1CPUFzIEDkMvbKkSj7doIGrD/QTjhbHsdKrSCK3DCYdW5sOceELlImXh4MqB3xTszqzbcFezZfM3x"
    b .= "IgR+vSwAwKZj/pXOrbpwdTh03p1q5ORhu1qR+DkL8Ew8aZ30aKCjEFazVCehdxTOejGUR+2C1Mq+5KiSbWY/HHgQxne5qjLfpod6WbfwHVPFWit5xPF0+9gc"
    b .= "djnoYcsCV5UhWH4aYvkzbPFSZO4C+HlEsQT77sHcd531MguVhPkh8a89CfPzRqiGWLZ2Kcuf+SyGzr+EnlPXsu+HW/n5hz+BGF5iLYCZeU566QZWvf73mRsL"
    b .= "kJ6Hl/PIlSCnFe09D3Lwpp+x/657mR+bs3HwYsUm18T99pymF1jLKmi7MFvFhiPLwy7tNnApt6lrNann7/lO8xsrhBsz9p005qwgEcLmCURWSqqrEUhXAowV"
    b .= "pEHDnqtYQoyswqw4GUZWI7IFW0swfQQO78Qc2meZXrsQX+SStGs2oWzFGfbYhR4LOqqWvZf5I4aD20SqKEiTySNm98+U5naeUj18/zgJ2HHM0q+hAIBI+laW"
    b .= "PfOS2spn/kz3rcgQNu2K8zMpIeAWnHINMaRvmV4FsOYiw7pLBGSgVSWu/84VLMMHdZjeb8tMZw/ZtFTl5u5FseQYnY7CacYybARWZQtWAw6thqE10LMEkE7r"
    b .= "OLPVz0KhjKiNWZP/4GO2ys3LJPFxZHKOSKtLDyOkxSkaVTIFWHne6RiRY+dd26ww8QRmpsq6F1/G6je8k0YDKiXQ43sYv/NmDt50kxnbeUQY5UNPLyJrm60Y"
    b .= "lWoqEt2eblt/2vOtS9IzakNsCJfUoxKmT2UhJpN0UuZ+9C6iKbthy1oFtSn77pQTirHAcIeIcj7ANv4XwmVLNu0+ubwV4s2GFaB+wX4WxffTIUQhrRAYWAUr"
    b .= "n5E0BtHK3o/vw8wBmNjtIkwapKfQoSfHd7xV77/pi8dDaPDXywWIyeYHzB/celum2PNWI/1/Mz2jIWHTI2wLCj22PdT4k3aBRF2EdGjBHgPsvE1wZBusexYs"
    b .= "OQ2MtBq/MW//eVnoXw1DJ9kF1JqD2ozVWK15u23oilqi0FQmD7kKFPusti8NQrZs4XUVQL1q0W4hrZDJlRDNGcwj12F23m2P4xJ8bJ27wwtM6PpmRVNpsXPv"
    b .= "BYhiFsrDBErx5J1PABrKFYzRCGxGYSbv0VdsMXfnTTx62y0cfGAbrbnA1lD0jVoeVcpN0yXl24euHFfafgO9SywY6fkdpboImdQfREIw+l0Yu79w/6J7UKFl"
    b .= "tAjVj1wIFVqBXHeuQtCwzyKq2rMHtqaANvYZFcoOW3FuVCGfgMFxNxGTktXul1wZpvZZS2tknc0KjHCaoA39q+xaqM9Ewsrg5YzIVS4EvvjLW9//efRragE4"
    b .= "Ou+8DPfcE2RPetl7ghUXfdTkCgFhywfsjEEV2kShVs3VgJukaUYEEDZmoTIIJ5wLS06xiyJoWa1iXAsq6Vkh4mcTzZ+OR6c1X1RtE2mSMMSancI2N83krQlf"
    b .= "G4c9d9vy1SCwoJmUDrdwP1UA+V577Y0Zm98uM84dcYs4VRotpJX3xt2jEAIThvQMVPBFi6mdByDTA+UeRIanAPTcebW2eRKVIYtDZIsJ2GcW3Dck8X8h3LPK"
    b .= "J2O0dQqsEyRAXxyLNynrQDrrwAG5rbp9R7VpK3gj5N7LJJZGR++GlNWStkSiOKc9AHGmlhQ2srDiLOsetutOmARWmI8/aS3BTM5GBKT0s/N7v9J+9Lu/czzg"
    b .= "AL/eAgBgwyafrVeHmdNf/Ylw+Kx3m1w+QAUZq3Eco88dsWa8AIRP1McuDkEFLWsOZkswshaWnQ6VpeB7ECqXWORM+3hQqSDOIY8YPx1gi8AtP2MZX2I12/hO"
    b .= "W4k2tc8eL9eTFKlELkXQskw+sNJqxQgVb8zarjb1WXsdXsaFq0RKECwgIa2A0SAKBWy4T8WXGXOLartryFot3zPs8g5IEP7oXiPGj1qUS2ktq2Kf1aZ+NjHd"
    b .= "o+NHNfn1OatVIzcoekcxvpIWBpCEED2XLzFrE7+a88n+Xvp80WGipZ8SVsYYpO/6uoVufJATGEEAJ5xpn3fQsJEYNGbXne6AAhAhUnrexI4Pqd0//p/Hgwvw"
    b .= "6y8AQLBxo2TzZpU9beNngqXnv9P4XogK/VgDeL7VntMHrDknvcRkjbRWVC4aaZlSv/XdB9ZYnzdbdJqXJO04naIqHEhFpN2wPQ1r07aL0eQe+7PdsgySLSUa"
    b .= "N2KqyJeujMDganuNbsw1UiYLPWhAddxGMVq2RBg/k/KX07iUiCsDTexDR1pbJT3xcmXrfkQmvtIunq+PtnCUE4aZvH1O5X4LHgpjn2GagSNGjGL2cdvjwIYI"
    b .= "azP2Z9h29+nChBFjRr45OIHqO4EYWkGYFgYLlkXHvUpf4Rc8WT38oJF+vyn0n4AO7UjlaDsVWqymPAzteZjYZZ+R57twoK9Eu+ZlZ7Y/v7X3thu7FsCxQyLq"
    b .= "1OKf+urPq6XnvM1kMrZmIMoJENIySX3GjntqzTq/egFMEiWWhC0ImwZtLBKcy0O+37oL2ZJLJsolCSNaWWZsV52Wm7Jme7NutbWfS8xibZJrEtjFG7ZtZ5/B"
    b .= "1XYCUNgSsT/aATY7JvEyWECxZoVBdcpqVbBMIiPLIGVaR5aEcok62ZI18cvDyeirsGWZX6aYHpxL4/CLYq99DoWeRIjFZckkPxfFx01inkeaXyuHv8zZf+26"
    b .= "O57sTPZJuzzSdyChbU9Ou5YCI51rEVlpBoWX8eTU7sn+iTvPmhN9S8PC6K2mNOCh2rYHnO3hYvMEovfiZYgzFkHh5T05+eh9uv/IRdzzEmU7WB3b9JsiAMBZ"
    b .= "AmLzZpU57XX/1F5+3u8ihXMHUmaon7ULp1mFqb0O4PGsmR6b8m7xRaa+1o5xwoR5RHxWS7H17xZthHLHi1wTt+eOhmCp0LoW+R5b2FQaJO6Fl46lLzyPiKwP"
    b .= "529LNwykMWebXNZnrLkMSdgtEgReLgEp8z32WlU7aZYRnyyyYgKnBbM2olEZdMVXrr1XJKQW9buPfkWdMwkjYRA9Ny9xFSIwtlWL06Ltc3UCIYoKpJ95JExi"
    b .= "8E9b5pdZT44/NiOntr8o3L3lDgC5+vlvMOXl/2Ky5RAdeLGZFGcWdggdjZc3ojHl5Wa2b2juv+um40H7w2+WAABnCQg2K7l+4xf1ivPeYjLZgLCZSXxEEzGd"
    b .= "odAjmD3sBMG0Q96dgIi2TS+yNOhF6td0Sa1J7+cWeNTLHhKQDWEZsW+5LVJSYdLyGogz7KL2Z9ExPT/x+4FkuKVItGI0Jac+ZbPpwDJtsd/G7iMANMI1Ft6b"
    b .= "MUlVXq5oQcByn/XDI8aPsYD0g0j/2SGxFvydJvd9umFiFDEQuKhAw/r+9XmX7KM7oyKYGNtLUH+AiPkfn8keuOfK5thdt1nGHROwNcwuu+SPg8FTP25yRUUY"
    b .= "GDDWf4sEEhgECr/gidqE8KYf/R/hgTv+1/HC/PCbJwAABJs2Ca6+WmdOefVnwuXnv9P4fohuO+fcJP62n00y1RqzMDfmGlLWiFOJhZfUGMBTm7Xu1MnfAjAG"
    b .= "rd0wSpfQkytbk7sy7MpPQ4tPxNpTOC3YsshzZcRlwxmrDWvT1tWI0PYOJDx17iiGHjGGa5pqGTuV3BM34xDWClAu5BiZ+bkysdA0IrlGkULej3oDIrmOjufx"
    b .= "FBRHVMTRAjSywqJmH0HTWjitmuslsBCDM5FVovDynndk+1R2+uErG7tvuSNKJbfbudqSFc/5E9W74mOmMOgAXpd8YSMVHkIg54+05fRj7w4P3/2Z44n54TdT"
    b .= "AEDKHfBPffUnwpEz3m0KFUXYlLGEh0STRYCcnSNuaNcF9WkrFFo16xfHSTkiZSaKZLGngcFo8Urf+v65skXUSwOu3NQ4fzVMaV632IOmZdbeJbbuX3puYeIW"
    b .= "Ja7HwUSSNCNkUgMRm9Yp83qhFo41tEg0Oligs9RvU209NxWnIxkp2v/fYegOMrHcTeSB6LjlRKimtk27CNF3kVsSFe7sud8JAI+OAj0pQ4TvexNPHswduuUl"
    b .= "9YMP3rc4Ym+ZObfi4hfpwugfKb/0bJMp5A0CodsQNOZEUP1Zrn3wrxv7H7jzeGN++M0VAEAqOnDSS/84WHLOx01pwBA0DELIZDG6hROlfIID2aL8dAeMBS0I"
    b .= "G9akjvziqB11hFp7zu/3cxYVzxUTHMBgUfWglWAIcbNLnEDQ1jcfWJ40qYzdi5Tv7LnQmHJFRdUpi2nEQ1MWIO4d5IRVhK57GZvzXxqwlgY4oZCyDOInKhKG"
    b .= "FJ2H/IVXWoyzLDhex8FI7rtDABgrQGszcHB74vunox7SDzAiI8ce2VGu7nzp3JNbn3j6cN0mCVdrAVROOG9tLfDXe54pKa3msrK9rXHgof12u+OP+eE3WwA4"
    b .= "2uTD1WFm9QvepEbO/Efdf4JP2FQIvMQMjmLcaVM/tdI9B+Sl49Wx5jIpzZvaN9KeacvgqBRZUp1remBgmfXRo5DYwpaOaSwgNt29xKVpzDmrpZ4k7CwUAlES"
    b .= "Tbbo4vZla6kYnSRJLWT8eN/onheq75QaP8oLYoFWF0+/KjusAfe30fYd+Dk7sXdstwM/Zeo8CrxcSKh879DDtwzv+/YrD1er478Y4z5die8mebz1AEhTVwAA"
    b .= "kQbIrXz2c4PR876q+1cNQxCilQ0TRj5xtFgjE9mkmTvSTKSY46lM2WiblMmd1pJaucw5oFixNQLF3uRzFkQAOmjByTp85QjmcBhC0HICKAqdOSbKRFVuptOH"
    b .= "jv17WGy02eI3m+b4BZt1XO+Cw8T+fvpzc/RnWtnr1RoOP+a69uQXPBJt8LJahKEnDz/4bytqt75tz549TTZu9Nj8H9HamyRsS13sZsNxyvgRdQVATFYIVJZd"
    b .= "sL4+eNZX1ZLTzkESoiJwEGIfNA6DCQd+4awAwdFaeeGijRgnOqQztSMNa7DaK99jzf1CJeWHL6Z5xeKMsfCDGHtInbsjoSYFEhq9uImfvoVY06efS8eXi1zP"
    b .= "IpbBYlbI0Sda5HAuASmTt8M/Dj9mtbyfJ+ZJa1XYrj1zR/Bndn0g2P71v3RHkBznzPufQV0B0EFWCAxDeerUN35Wj66/yuSKBtVO7O20QvN8y6RB25rWaW0Z"
    b .= "+fGLrd+Oz0WieXMly/D5chKuC6Na/5TGXWgyL0bpXIRo004z4yl5K9bwi8iao7Wy+y/u/LPw/qPrTu0YYRWLGgwLTpp2tWKrRtuefggY2wXTh6wVEOUJCLef"
    b .= "9AJkLiNnds/mJne8rfHEDZuPt449v2zqCoCjyPYTEBjy6658d3Po9I8aiws4l4CEAaPJs0OrLDrerlv/Op5xF2XARRraMUgExEVFMdHijczzjv55jp5WS6Yp"
    b .= "AscWWd+LffaUIcqnOJVZ8HcH85uUT58G8tJAJYsz/qLXtUCCRYBqJm9DfYeftHH/aBhsInwM0tMo43kTj96fr25/Y23n7Q9FdSFPdcbfROoKgMVJRKnD+RXP"
    b .= "uaw1csYXzNCa9Rit0IFEChGvz2h4ZWkQhldZ/zN0U4niarZFmCvd6irOTHOnfkpzWjwFE6YOn/4szUMdzB9p0tTBRGqntIURYxqRyb7IeRe71IXnP+oiF9tp"
    b .= "EbwgunaBFZY6hPHdtoBLZpOKwkTQKLysJ+rTyKmdnx955EvvPgT1zhh/lyLqCoCnI7do+vv7e2vLXvjJoG/9W0y5D1Q7xGi/g1GjYpO+ZdC3hDivvlMjLlTr"
    b .= "T8NI0XcdXEznDosIhEWP9TTWgIj/SzG3Ofq0LPzbafwO0zz6M/qOo12AeJtFfYnkWHH0RbgWbtgajcm9DvjLJ/ch3I5eVmHw5eSu6ez0znc1d173FfvlX8rj"
    b .= "IS//V0FdAfDvkg0TCSC37srXt3tP+pQeXDWICa01EPWgjrR90LL+/MByiw9Aqj5AsOgj7+DrRVRsh1BIaWLB0dsuZjqnD9vhIizYViyQJkfJjacwPf6jpnzH"
    b .= "9unvIzfBfRaF8uYnbHivXXcRCq/zeAiFn/NEu4kY3/7D0tSDfzh/4P7HHcrf9fefhroC4BcjwcavSza/WvWOnH9iffSMvwn717zc5CuggxCjPETUjF6AcXn7"
    b .= "uRL0LbW5/JGVEIcOn+5sv6APfpTfzcINUkDcYvZ5tMFiZI7m3UUOv+j3iwqERUDCozZ0z8bP2t+rUzB90Jbz+tmkqCnZXCOlAc8TU7tmvdl9m9QT3/20PeLx"
    b .= "mZjzX01dAfAfIecSCMA/eeObVXnpB/XAqmVIQIUKtMvFdY9VBxYPyBZsLX1lyPqsYZD0GUgnFqUBRkiBZU8BtC1KTwPixd+zOP8fdd4Fny88/lGa/KgPU39H"
    b .= "+0X3EFky7rs0489NwuwBC6h6WdeyLW2ZGIPnKYTvi/oMYnrfd/zD972nPXH/41bavV90Tf5fjLoC4D9MmySbgKuv1uUl64bb/Rf+ZVhZ+k7dt8yzIGEoiEOG"
    b .= "7vGq0KYLZ3JWEPQM27JbHSZ59mmm6qCnUrELv1/Eyk3zYto3/4UM4kUdfzrCck8pg1LafVE3BZJpvK5mP2zbUuXZIxbZ93OuZ0HKEjGAFCEy64t2EzG1a1d2"
    b .= "Zt/7Wntu+KoBukDff5y6AuD/NyUmZmHFxRe2Bk7/a9Oz7Hmm1A86VGiVCIJI62nl2nn5trNvz7AbURW5B6m2WrC4O//vCoiF9BSYwKJfpcC7hd8bFhEeaSGw"
    b .= "4LsOAHIBiBnVUoCt6Z8fs+a+Cm18f2ETlsjP9zIShJCzB+vezM5PFQ/d+PHZ2dlpG7qFrtb/j1NXAPyfUVxQJIDc2iteE1RWvFf3rjzb5IqgVVJmHKPtDt2O"
    b .= "+ujlSraqr9gHGTd4Ml1TD50uQHLmlJJeBK43C7XvImBgh0+e2hSewkcnEQRPV/4cC4vUl1GXIoktmKpNwZwrrRapdmaxxo8EilD4WYkRQswdNN7cwX/NT23/"
    b .= "cPXwfdvtgbu+/v8JdQXAfwptkvB+A8KcB5mH1//Wm4LKCe81lWVrTTYHJgxRSiKiJP4UA4VBqnFmJSm3zeQtA0R992IMIMIYFjPR0755isE7svKeygJ4Cig/"
    b .= "YsY4VOi2WYhdHIUF4Pr3uQSnoGmr9GpTtoS6o3nJgtuxiTwK4fkIiaxNwOyB78m53X8d7tl6u91wgw9b1eIX3aVflLoC4D+VNnrwDQWGgYF1PfXB09/WLo/+"
    b .= "X7pywmryBdDKTtg0xvUdSGn4qNBHub56uZIVBMVeaxlIn7g4J2of1iEQ3HH+XX5Ig28LAbp/Z5+FH8X7QlwNGZUaq8BO92nOQm3W9kKMyotlqpS6w8EXGik1"
    b .= "MuNjFHL2sPZqE9/PVfd8orp7y1b7iDd6bD7NdM39/xzqCoD/fIrdAoCBgYGeuaHLr9KV5e80hb4zTaEPG8rSIVpLMKlxvI4RjLbdd6KxX5mcrQ/I99qfvqvW"
    b .= "i3aM+tylmTkFuicyYRHLIc6dh47IQkcHoehnSuAIkWrIKcA4fCMantKcdYNBSDXoXBD+NO5EQiqEJ5GeJAwQ1fGqrI99PTuz5x8a+7bebTfu+vm/DOoKgF8e"
    b .= "CdjgRY0mNoB/54kvfmlYHnqbyg28QPcs9W076VCjQ+1CiCLaM8ELVGIdaNeGzM8mDUXyZWsh+D52pgHW1DfOOo6qAFMDQp7WSIitEtf7IP5Jsl/ULrzVSOof"
    b .= "grqbpquxtQ5+Yv4fRcYgpEZ4BiF8jEA0ZxDVicf8+uS/iJk9X24duXOX3TYqwe36+b8M6gqAXz6JqK7A/UHfiRvOqBaWX6Xzg7+ti4PrTK5sv9DKttoxWgKy"
    b .= "s6gnAuxM0kgkaiYSmd9+xgmDrGsznnXDQVz76qhDzoKr6ygVjkuTnTsShTB16MZxt5KGoXEug0yaoqRxh/gEgDDGmvieiXx7whZifmxaNueu8+pHvrb0ie//"
    b .= "eA+4LqUbPeia+r9s6gqA/zpygiBZ1CtWrChMFc57Tjvf89s6U7nSlIZHTb7HCYPQOvpaSZJum3Sa4o6MSbUgi/6lwbioBZiX6ue/0BxXndZC7FZEV5/qeNRh"
    b .= "GTh3o2PYB8kH0rNDBKRnk6RUC1kdD7z23FYZNjbL6Z0/aOy//UB8HhvLT3Up6dIvk7oC4FdCmyQbtsh00sqyZacMThfXPzcoDr7YZCuX60LfKpMpWq1utb61"
    b .= "DrRO5Re499cRJowERDrst0DDd0QCRMdusfuR7v4Tn0okx0rvA8ad36XmSoGUnm0TrhHtOqIxPStbtbs8NffdcnXvj6Z23/pochUbXXJ/N2//v5q6AuBXS84q"
    b .= "gLSPe9boaOnJoUsvCI3/PJ0tP09lSmeafH/Z5IqdmltrBSoSCoCJMhBFZxVeOoxHwuQdtEi8P/olMT6MO7628kDaL4X00t2QRKuKaM40RVB71AubP/daMz8r"
    b .= "1idundp368HkLEaw4XKPrVsUHdlHXfqvpK4AOHbIRg+AdJ86AfSvuHh5ozRyXuj3XqwyhYvwsqeSLS0x2bIwftb59VGHKwMm9gFMHBmwZrqIOfuouH0qlCgw"
    b .= "IIwz7yXC2foiVfno3ASh2tCqI4L6IVRrhxc07/fCuTuz1am75/dvfaKTsyPL53Ld9e2PDeoKgGOTnGUwJqBTQwpgYHCwoocvXtXwCmcYLU7VmfxpWmROwCus"
    b .= "0dKviFypYKQdV26iKcSx1l8QJozDfwvCfq4rkdBtCAP7s12voYNZEQR7hG4cEkH7YV/IB8L52Sd6mjfsmppk/ihVvmGDz8iIYfPXdVfTH3vUFQDHBRkBr5Zs"
    b .= "GBNPpT0F0D8w0KN7Tu4Ps4MntAP6MwP9q8N6ezA0XlHkcoNgRrT2skYriUFg8IwQoG1rYCEFfj5bJwwP6WZt3PP9tu+FR1ozU7sz2Uy10Bjb5wd7pifGx6uL"
    b .= "c7LT8CMjxiXrLAAcunSsUVcAHJ8kYJNgwxbrMmwdMfBfqWFTAqnL7Mc1dQXArxdZwRD1rt8wlrzfrSOWOTed9vRMevU2AWOCDZe7D7Yk+9Jl9C51qUtd6lKX"
    b .= "utSlLnWpS13qUpe61KUudalLXepSl7rUpS51qUtd6lKXutSlLnWpS13qUpe61KUudalLXepSl7rUpS51qUtd6lKXutSlLnWpS13qUpe61KUudalLXepSl7rU"
    b .= "pS51qUtd6lKXutSlLnWpS13qUpe61KUudalLXepSl7rUpS51qUtd6lKXutSlLnWpS13qUpe61KUudalLXepSl7r0m07/H4k56DX3UnmaAAAAAElFTkSuQmCC"
    return b
}
; === /Wayfinder Assets helpers ===

;------------------------------------------------------------------------------
; Function: CopyFolderRecursive
; Params: srcDir, dstDir
; Returns: (see body) — behavior unchanged.
; Description: performs its core task – installs or copies files; manages directories
; Notes: Documentation added 2025-09-13. No code changes.
;------------------------------------------------------------------------------
CopyFolderRecursive(srcDir, dstDir) {
    try {
        if (!DirExist(dstDir))
            DirCreate(dstDir)
        loop Files, srcDir "\*", "FD" {
            if (A_LoopFileAttrib ~= "D") {
                CopyFolderRecursive(A_LoopFileFullPath, dstDir "\" A_LoopFileName)
            } else {
                FileCopy(A_LoopFileFullPath, dstDir "\" A_LoopFileName, true)
            }
        }
        return true
    } catch Error as e {
        return false
    }
}
;------------------------------------------------------------------------------
; Function: CreateStartupShortcut
; Params: shortcutName := "Wayfinder Menu", target := "", workingDir := "", overwrite := true, iconFile := "", iconIndex := 0, args := ""
; Returns: (see body) — behavior unchanged.
; Description: builds the startup settings – creates or manages shortcuts
; Notes: Documentation added 2025-09-13. No code changes.
;------------------------------------------------------------------------------
CreateStartupShortcut(shortcutName := "Wayfinder Menu", target := "", workingDir := "", overwrite := true, iconFile := "", iconIndex := 0, args := "") {
    try {
        if (target = "") {
            global documentsInstallPath, isInstalled, isPortableMode
            if (isInstalled && !isPortableMode) {
                target := (FileExist(documentsInstallPath "\Wayfinder Menu.exe"))
                    ? documentsInstallPath "\Wayfinder Menu.exe"
                    : documentsInstallPath "\" A_ScriptName
                workingDir := documentsInstallPath
            } else {
                target := A_ScriptFullPath
                workingDir := A_ScriptDir
            }
        }
        if (workingDir = "")
            SplitPath(target, , &workingDir)

        lnkp := A_Startup "\" shortcutName ".lnk"
        if (!overwrite && FileExist(lnkp))
            return true
        if (FileExist(lnkp))
            FileDelete(lnkp)

        if (iconFile = "") {
            if FileExist(DataPath("assets\wayfinder_icon.ico"))
                iconFile := DataPath("assets\wayfinder_icon.ico")
            else if FileExist(A_ScriptDir "\assets\wayfinder_icon.ico")
                iconFile := A_ScriptDir "\assets\wayfinder_icon.ico"
            else if FileExist(workingDir "\assets\wayfinder_icon.ico")
                iconFile := workingDir "\assets\wayfinder_icon.ico"
            else
                iconFile := target
        }

        FileCreateShortcut(target, lnkp, workingDir, args, "Wayfinder Menu", iconFile, "", iconIndex)
        return FileExist(lnkp)
    } catch Error as e {
        return false
    }
}


;------------------------------------------------------------------------------
; Function: RemoveStartupShortcut
; Params: shortcutName := "Wayfinder Menu"
; Returns: (see body) — behavior unchanged.
; Description: removes the startup settings
; Notes: Documentation added 2025-09-13. No code changes.
;------------------------------------------------------------------------------
RemoveStartupShortcut(shortcutName := "Wayfinder Menu") {
    try {
        lnkp := A_Startup "\" shortcutName ".lnk"
        if FileExist(lnkp)
            FileDelete(lnkp)
        return !FileExist(lnkp)
    } catch {
        return false
    }
}
;------------------------------------------------------------------------------
; Function: StartupShortcutExists
; Params: shortcutName := "Wayfinder Menu"
; Returns: (see body) — behavior unchanged.
; Description: performs its core task the startup settings
; Notes: Documentation added 2025-09-13. No code changes.
;------------------------------------------------------------------------------
StartupShortcutExists(shortcutName := "Wayfinder Menu") {
    return FileExist(A_Startup "\" shortcutName ".lnk") ? 1 : 0
}