Unicode true
!include "MUI2.nsh"
Name "Автодом: Дорога"
OutFile "..\build\avtodom-setup.exe"
InstallDir "$LOCALAPPDATA\Programs\Avtodom"
RequestExecutionLevel user
SetCompressor /SOLID lzma

!insertmacro MUI_PAGE_WELCOME
!insertmacro MUI_PAGE_DIRECTORY
!insertmacro MUI_PAGE_INSTFILES
!define MUI_FINISHPAGE_RUN "$INSTDIR\Avtodom.exe"
!insertmacro MUI_PAGE_FINISH
!insertmacro MUI_UNPAGE_CONFIRM
!insertmacro MUI_UNPAGE_INSTFILES
!insertmacro MUI_LANGUAGE "Russian"

Section "Игра"
  SetOutPath "$INSTDIR"
  File /r "..\build\windows\*.*"
  WriteUninstaller "$INSTDIR\uninstall.exe"
  CreateShortCut "$DESKTOP\Автодом.lnk" "$INSTDIR\Avtodom.exe"
  CreateDirectory "$SMPROGRAMS\Автодом"
  CreateShortCut "$SMPROGRAMS\Автодом\Автодом.lnk" "$INSTDIR\Avtodom.exe"
  CreateShortCut "$SMPROGRAMS\Автодом\Удалить.lnk" "$INSTDIR\uninstall.exe"
  WriteRegStr HKCU "Software\Microsoft\Windows\CurrentVersion\Uninstall\Avtodom" "DisplayName" "Автодом: Дорога"
  WriteRegStr HKCU "Software\Microsoft\Windows\CurrentVersion\Uninstall\Avtodom" "UninstallString" '"$INSTDIR\uninstall.exe"'
SectionEnd

Section "Uninstall"
  Delete "$DESKTOP\Автодом.lnk"
  RMDir /r "$SMPROGRAMS\Автодом"
  Delete "$INSTDIR\Avtodom.exe"
  Delete "$INSTDIR\uninstall.exe"
  RMDir "$INSTDIR"
  DeleteRegKey HKCU "Software\Microsoft\Windows\CurrentVersion\Uninstall\Avtodom"
SectionEnd
