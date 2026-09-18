; ============================================================================
;  Assan Jewel — Jewellery POS Installer
;  Built by GOFTECH Solutions
;  https://assan-jewel.com  |  info@goftechsolutions.com
; ============================================================================

Unicode true
SetCompressor /SOLID lzma

; ---------- Product metadata ----------
!define PRODUCT          "Assan Jewel"
!define SUBNAME          "Jewellery POS"
!define APPNAME          "${PRODUCT} - ${SUBNAME}"
!define COMPANY          "GOFTECH"
!define PUBLISHER        "GOFTECH Solutions"
!define EXEFILE          "gold_system.exe"
!define VERSION          "1.1.2"
!define VERSION_FULL     "1.1.2.0"
!define WEBSITE          "https://assan-jewel.com"
!define SUPPORT_EMAIL    "info@goftechsolutions.com"
!define SUPPORT_URL      "mailto:info@goftechsolutions.com"
!define APP_MUTEX        "AssanJewelPOS.SingleInstanceMutex"
!define UNINST_KEY       "Software\Microsoft\Windows\CurrentVersion\Uninstall\${PRODUCT}"
!define APP_REG_KEY      "Software\${COMPANY}\${PRODUCT}"
!define DB_CONFIG_FILE   "database_config.txt"
; Microsoft Visual C++ 2015-2022 x64 runtime. gold_system.exe and several
; plugin DLLs import VCRUNTIME140_1.dll / MSVCP140.dll, which ship with this
; redistributable and NOT with the app, so a clean Windows cannot start the exe
; until it is present. Fetch the file before compiling this script:
;   Invoke-WebRequest https://aka.ms/vs/17/release/vc_redist.x64.exe -OutFile redist\vc_redist.x64.exe
!define VCREDIST_FILE    "redist\vc_redist.x64.exe"
; Oldest runtime that actually carries VCRUNTIME140_1.dll (it arrived in 2019);
; a machine with only the 2015/2017 redist hits the same missing-DLL error.
!define VCREDIST_MAJOR   14
!define VCREDIST_MINOR   29

; Variable that holds the user-chosen database directory.
Var DataDir

; ---------- File version block (shows up in Windows file properties) ----------
VIProductVersion "${VERSION_FULL}"
VIAddVersionKey  "ProductName"     "${PRODUCT}"
VIAddVersionKey  "FileDescription" "${PRODUCT} ${SUBNAME} Installer"
VIAddVersionKey  "CompanyName"     "${PUBLISHER}"
VIAddVersionKey  "LegalCopyright"  "© 2026 ${PUBLISHER}"
VIAddVersionKey  "FileVersion"     "${VERSION_FULL}"
VIAddVersionKey  "ProductVersion"  "${VERSION_FULL}"
VIAddVersionKey  "OriginalFilename" "AssanJewelSetup.exe"

; ---------- Installer attributes ----------
Name             "${PRODUCT}"
BrandingText     "${PUBLISHER} • ${WEBSITE}"
OutFile          "JewelleryPOSSetup.exe"
InstallDir       "$PROGRAMFILES64\${COMPANY}\${PRODUCT}"
InstallDirRegKey HKLM "${APP_REG_KEY}" "Install_Dir"
RequestExecutionLevel admin
ShowInstDetails   show
ShowUninstDetails show

; Ship-blocker: without the redist bundled the installer would happily build and
; then fail on every clean machine, so stop at compile time instead.
!if /FileExists "${VCREDIST_FILE}"
!else
  !error "${VCREDIST_FILE} is missing. Run: Invoke-WebRequest https://aka.ms/vs/17/release/vc_redist.x64.exe -OutFile redist\vc_redist.x64.exe"
!endif

; ---------- Includes ----------
!include "MUI2.nsh"
!include "LogicLib.nsh"
!include "x64.nsh"
!include "FileFunc.nsh"
!include "WinVer.nsh"

; ---------- Modern UI configuration ----------
!define MUI_ABORTWARNING
!define MUI_ICON   "app.ico"
!define MUI_UNICON "app.ico"

; Welcome page branding
!define MUI_WELCOMEPAGE_TITLE  "Welcome to the ${PRODUCT} Setup"
!define MUI_WELCOMEPAGE_TEXT   "This wizard installs ${PRODUCT} — ${SUBNAME} on your computer.$\r$\n$\r$\nA modern, offline-first jewellery point-of-sale built by ${PUBLISHER}.$\r$\n$\r$\nClick Next to continue."

; Finish page
!define MUI_FINISHPAGE_RUN              "$INSTDIR\${EXEFILE}"
!define MUI_FINISHPAGE_RUN_TEXT         "Launch ${PRODUCT} now"
!define MUI_FINISHPAGE_LINK             "Visit ${WEBSITE}"
!define MUI_FINISHPAGE_LINK_LOCATION    "${WEBSITE}"
!define MUI_FINISHPAGE_SHOWREADME_NOTCHECKED

; Uninstall confirmation
!define MUI_UNCONFIRMPAGE_TEXT_TOP "${PRODUCT} will be removed from your computer. Your database folder is kept untouched so you can reinstall later without losing data."

; ---------- Pages ----------
!insertmacro MUI_PAGE_WELCOME
!insertmacro MUI_PAGE_LICENSE   "license.txt"

; --- Page 1: app install directory (defaults to Program Files) ---
!define MUI_PAGE_HEADER_TEXT     "Choose application install location"
!define MUI_PAGE_HEADER_SUBTEXT  "Where should ${PRODUCT} program files be installed?"
!define MUI_DIRECTORYPAGE_TEXT_TOP "The application binaries (the executable and supporting files) will be installed into the folder below. Most users should accept the default."
!define MUI_DIRECTORYPAGE_TEXT_DESTINATION "Application install folder"
!insertmacro MUI_PAGE_DIRECTORY

; --- Page 2: database directory (user-pickable, defaults to Documents) ---
!define MUI_PAGE_HEADER_TEXT     "Choose database folder"
!define MUI_PAGE_HEADER_SUBTEXT  "Where should ${PRODUCT} store its database file?"
!define MUI_DIRECTORYPAGE_TEXT_TOP "${PRODUCT} stores all of your sales, customers, inventory, gold rates, karigar records and receipts in a single database file inside this folder.$\r$\n$\r$\nWARNING: If you choose a custom location and that folder is later deleted, moved, or renamed (for example, on a USB drive that is unplugged), your business data WILL be permanently lost. We strongly recommend keeping it under your Documents folder and including it in your normal Windows / OneDrive backup."
!define MUI_DIRECTORYPAGE_TEXT_DESTINATION "Database folder"
!define MUI_DIRECTORYPAGE_VARIABLE $DataDir
!define MUI_PAGE_CUSTOMFUNCTION_PRE  DataDirPagePre
!define MUI_PAGE_CUSTOMFUNCTION_LEAVE DataDirPageLeave
!insertmacro MUI_PAGE_DIRECTORY

!insertmacro MUI_PAGE_INSTFILES
!insertmacro MUI_PAGE_FINISH

!insertmacro MUI_UNPAGE_WELCOME
!insertmacro MUI_UNPAGE_CONFIRM
!insertmacro MUI_UNPAGE_INSTFILES
!insertmacro MUI_UNPAGE_FINISH

!insertmacro MUI_LANGUAGE "English"

; ============================================================================
;  .onInit — preflight checks (single-instance, 64-bit, prior install)
; ============================================================================
Function .onInit
  ; Single-instance guard
  System::Call 'kernel32::CreateMutex(p 0, i 0, t "${APP_MUTEX}") p .r1 ?e'
  Pop $R0
  ${If} $R0 != 0
    MessageBox MB_OK|MB_ICONEXCLAMATION "${PRODUCT} setup is already running."
    Abort
  ${EndIf}

  ; 64-bit guard — Flutter Windows build only targets x64
  ${IfNot} ${RunningX64}
    MessageBox MB_OK|MB_ICONSTOP "${PRODUCT} requires 64-bit Windows."
    Abort
  ${EndIf}
  SetRegView 64

  ; Default database directory: ~/Documents/Assan Jewel/Database
  ; (The MUI directory page will let the user override before install.)
  ;
  ; HAZARD: this installer is elevated (RequestExecutionLevel admin), so
  ; $DOCUMENTS resolves against whichever account approved the UAC prompt.
  ; When that is a separate administrator account, the folder recorded here
  ; belongs to a profile the shop user cannot write to, and sqlite then fails
  ; with SQLITE_CANTOPEN (code 14) at first login. db_helper.dart therefore
  ; probes this folder for writability at startup and falls back to the
  ; per-user app-support directory. Do not remove that fallback.
  StrCpy $DataDir "$DOCUMENTS\${PRODUCT}\Database"

  ; If a previous install recorded a DataDir, honour it on upgrade.
  ReadRegStr $R3 HKLM "${APP_REG_KEY}" "DataDir"
  ${If} $R3 != ""
    StrCpy $DataDir "$R3"
  ${EndIf}

  ; Detect a prior install and offer to upgrade (silently uninstall old version)
  ReadRegStr $R1 HKLM "${UNINST_KEY}" "UninstallString"
  ReadRegStr $R2 HKLM "${UNINST_KEY}" "DisplayVersion"
  ${If} $R1 != ""
    MessageBox MB_YESNO|MB_ICONQUESTION \
      "${PRODUCT} $R2 is already installed.$\r$\n$\r$\nUpgrade to ${VERSION}?$\r$\nThe previous version will be removed first.$\r$\n(Your database folder will not be touched.)" \
      IDYES upgrade IDNO abortInst
    abortInst:
      Abort
    upgrade:
      ClearErrors
      ExecWait '$R1 /S _?=$INSTDIR'
  ${EndIf}
FunctionEnd

; ----- DB page hooks --------------------------------------------------------
Function DataDirPagePre
  ; Make sure the default is set if .onInit ran a fresh start.
  ${If} $DataDir == ""
    StrCpy $DataDir "$DOCUMENTS\${PRODUCT}\Database"
  ${EndIf}
FunctionEnd

Function DataDirPageLeave
  ; Reject obviously bad picks (root drives like "C:\").
  StrLen $0 $DataDir
  ${If} $0 < 4
    MessageBox MB_OK|MB_ICONEXCLAMATION "Please choose a real folder for the database, not a drive root."
    Abort
  ${EndIf}

  ; Warn loudly if the user picked anything under Program Files — that path
  ; is read-only for normal users and would brick the app at first launch.
  ; We compare the leading characters of $DataDir against $PROGRAMFILES /
  ; $PROGRAMFILES64 by extracting a prefix.
  StrLen $1 "$PROGRAMFILES"
  StrCpy $2 "$DataDir" $1
  ${If} $2 == "$PROGRAMFILES"
    MessageBox MB_YESNO|MB_ICONEXCLAMATION \
      "You picked a folder inside Program Files.$\r$\n$\r$\nProgram Files is read-only for normal users on Windows, which will stop the app from writing to its database.$\r$\n$\r$\nClick No to pick a folder under Documents instead.$\r$\n$\r$\nClick Yes only if you really know what you're doing." \
      IDYES dataDirOk IDNO dataDirAbort
    dataDirAbort:
      Abort
    dataDirOk:
  ${EndIf}
  StrLen $1 "$PROGRAMFILES64"
  StrCpy $2 "$DataDir" $1
  ${If} $2 == "$PROGRAMFILES64"
    MessageBox MB_YESNO|MB_ICONEXCLAMATION \
      "You picked a folder inside Program Files.$\r$\n$\r$\nProgram Files is read-only for normal users on Windows, which will stop the app from writing to its database.$\r$\n$\r$\nClick No to pick a folder under Documents instead.$\r$\n$\r$\nClick Yes only if you really know what you're doing." \
      IDYES dataDirOk64 IDNO dataDirAbort64
    dataDirAbort64:
      Abort
    dataDirOk64:
  ${EndIf}

  ; Final friendly warning about deletion = data loss.
  MessageBox MB_OKCANCEL|MB_ICONEXCLAMATION \
    "You chose:$\r$\n   $DataDir$\r$\n$\r$\nAll of your business data (sales, customers, inventory, gold rates, karigars, receipts) will live inside this folder as a single .db file.$\r$\n$\r$\nIf this folder is later DELETED, MOVED, or RENAMED, your data will be permanently lost.$\r$\n$\r$\nWe strongly recommend backing it up regularly (Windows Backup, OneDrive, Google Drive or an external USB drive).$\r$\n$\r$\nClick OK to continue, or Cancel to pick a different folder." \
    IDOK dataDirConfirmed
  Abort
  dataDirConfirmed:
FunctionEnd

; ----- Visual C++ runtime ---------------------------------------------------
; Installs the bundled vc_redist.x64.exe unless the machine already carries a
; runtime at least as new as ${VCREDIST_MAJOR}.${VCREDIST_MINOR}. The redist is
; a no-op when something newer is installed, but checking first keeps the
; common upgrade path quick and quiet.
Function InstallVCRedist
  ReadRegDWORD $R4 HKLM "SOFTWARE\Microsoft\VisualStudio\14.0\VC\Runtimes\x64" "Installed"
  ReadRegDWORD $R5 HKLM "SOFTWARE\Microsoft\VisualStudio\14.0\VC\Runtimes\x64" "Major"
  ReadRegDWORD $R6 HKLM "SOFTWARE\Microsoft\VisualStudio\14.0\VC\Runtimes\x64" "Minor"

  ${If} $R4 == 1
  ${AndIf} $R5 >= ${VCREDIST_MAJOR}
  ${AndIf} $R6 >= ${VCREDIST_MINOR}
    DetailPrint "Visual C++ runtime $R5.$R6 already installed - skipping."
    Return
  ${EndIf}

  DetailPrint "Installing the Microsoft Visual C++ runtime..."
  InitPluginsDir
  File "/oname=$PLUGINSDIR\vc_redist.x64.exe" "${VCREDIST_FILE}"
  ; This installer already runs elevated, so /quiet raises no second UAC prompt.
  ExecWait '"$PLUGINSDIR\vc_redist.x64.exe" /install /quiet /norestart' $R7
  Delete "$PLUGINSDIR\vc_redist.x64.exe"

  ; 0 = installed, 1638 = a newer runtime is already there, 3010 = installed but
  ; Windows wants a reboot (the app still runs, so carry on).
  ${If} $R7 == 0
  ${OrIf} $R7 == 1638
    DetailPrint "Visual C++ runtime ready."
  ${ElseIf} $R7 == 3010
    DetailPrint "Visual C++ runtime installed - a restart is pending."
    SetRebootFlag true
  ${Else}
    MessageBox MB_OK|MB_ICONEXCLAMATION \
      "The Microsoft Visual C++ runtime could not be installed (code $R7).$\r$\n$\r$\n${PRODUCT} may fail to start with a missing VCRUNTIME140_1.dll error.$\r$\nInstall it manually from https://aka.ms/vs/17/release/vc_redist.x64.exe and run ${PRODUCT} again."
  ${EndIf}
FunctionEnd

; ============================================================================
;  Install
; ============================================================================
Section "Install" SEC_MAIN
  SetShellVarContext all
  SetOutPath "$INSTDIR"

  ; The app cannot start without the MSVC runtime, so put it in place before
  ; anything else - see VCREDIST_FILE above.
  Call InstallVCRedist

  ; Application files
  File /r "..\build\windows\x64\runner\Release\*"

  ; ---- Create the chosen database folder and persist the choice ----
  CreateDirectory "$DataDir"
  ; Write the chosen DB path to a sibling of the .exe so the Flutter app can
  ; read it at startup (db_helper.dart looks for this file next to the exe).
  FileOpen $9 "$INSTDIR\${DB_CONFIG_FILE}" w
  FileWrite $9 "$DataDir"
  FileClose $9
  ; Mirror the choice to the registry for upgrade detection.
  WriteRegStr HKLM "${APP_REG_KEY}" "DataDir" "$DataDir"

  ; Registry — install location
  WriteRegStr HKLM "${APP_REG_KEY}" "Install_Dir" "$INSTDIR"
  WriteRegStr HKLM "${APP_REG_KEY}" "Version"     "${VERSION}"

  ; Shortcuts
  CreateShortcut "$DESKTOP\${PRODUCT}.lnk"                "$INSTDIR\${EXEFILE}" "" "$INSTDIR\${EXEFILE}" 0
  CreateDirectory "$SMPROGRAMS\${PRODUCT}"
  CreateShortcut "$SMPROGRAMS\${PRODUCT}\${PRODUCT}.lnk"            "$INSTDIR\${EXEFILE}"   "" "$INSTDIR\${EXEFILE}" 0
  CreateShortcut "$SMPROGRAMS\${PRODUCT}\Uninstall ${PRODUCT}.lnk"  "$INSTDIR\uninstall.exe"

  ; Uninstaller
  WriteUninstaller "$INSTDIR\uninstall.exe"

  ; Compute install size for Control Panel
  ${GetSize} "$INSTDIR" "/S=0K" $0 $1 $2
  IntFmt $0 "0x%08X" $0

  ; Control Panel → Programs and Features
  WriteRegStr   HKLM "${UNINST_KEY}" "DisplayName"     "${PRODUCT} — ${SUBNAME}"
  WriteRegStr   HKLM "${UNINST_KEY}" "DisplayVersion"  "${VERSION}"
  WriteRegStr   HKLM "${UNINST_KEY}" "DisplayIcon"     "$INSTDIR\${EXEFILE},0"
  WriteRegStr   HKLM "${UNINST_KEY}" "Publisher"       "${PUBLISHER}"
  WriteRegStr   HKLM "${UNINST_KEY}" "URLInfoAbout"    "${WEBSITE}"
  WriteRegStr   HKLM "${UNINST_KEY}" "URLUpdateInfo"   "${WEBSITE}"
  WriteRegStr   HKLM "${UNINST_KEY}" "HelpLink"        "${SUPPORT_URL}"
  WriteRegStr   HKLM "${UNINST_KEY}" "Contact"         "${SUPPORT_EMAIL}"
  WriteRegStr   HKLM "${UNINST_KEY}" "InstallLocation" "$INSTDIR"
  WriteRegStr   HKLM "${UNINST_KEY}" "UninstallString" "$\"$INSTDIR\uninstall.exe$\""
  WriteRegStr   HKLM "${UNINST_KEY}" "QuietUninstallString" "$\"$INSTDIR\uninstall.exe$\" /S"
  WriteRegDWORD HKLM "${UNINST_KEY}" "EstimatedSize"   "$0"
  WriteRegDWORD HKLM "${UNINST_KEY}" "NoModify"        0x1
  WriteRegDWORD HKLM "${UNINST_KEY}" "NoRepair"        0x1
SectionEnd

; ============================================================================
;  Uninstall — only removes what we installed; leaves user data alone
; ============================================================================
Function un.onInit
  SetRegView 64
  SetShellVarContext all
FunctionEnd

Section "Uninstall"
  ; Remove app files (Flutter Release payload)
  Delete "$INSTDIR\${EXEFILE}"
  Delete "$INSTDIR\${DB_CONFIG_FILE}"
  Delete "$INSTDIR\uninstall.exe"
  Delete "$INSTDIR\*.dll"
  Delete "$INSTDIR\*.pdb"
  Delete "$INSTDIR\*.exp"
  Delete "$INSTDIR\*.lib"
  RMDir /r "$INSTDIR\data"
  RMDir /r "$INSTDIR\plugins"
  RMDir /r "$INSTDIR\locales"
  RMDir /r "$INSTDIR\swiftshader"
  RMDir "$INSTDIR"

  ; Shortcuts
  Delete "$DESKTOP\${PRODUCT}.lnk"
  Delete "$SMPROGRAMS\${PRODUCT}\${PRODUCT}.lnk"
  Delete "$SMPROGRAMS\${PRODUCT}\Uninstall ${PRODUCT}.lnk"
  RMDir  "$SMPROGRAMS\${PRODUCT}"

  ; NOTE: We deliberately do NOT delete the user's chosen database folder.
  ; Reinstall will reuse it; users who really want to wipe data should
  ; delete the folder manually.

  ; Registry cleanup (keep APP_REG_KEY\DataDir so a reinstall remembers
  ; the previous choice — see HKLM "${APP_REG_KEY}").
  DeleteRegValue HKLM "${APP_REG_KEY}" "Install_Dir"
  DeleteRegValue HKLM "${APP_REG_KEY}" "Version"
  DeleteRegKey HKLM "${UNINST_KEY}"
SectionEnd
