; Instalador de Plaii para Windows (NSIS). Lo genera GitHub Actions:
;   makensis -DVERSION=48.40 -DORIGEN=salida/windows -DSALIDA=Plaii-instalador-48.40.exe herramientas/instalador.nsi
; Instala para el usuario (sin administrador) en %LOCALAPPDATA%\Plaii, así las actualizaciones desde
; Plaii pueden copiar encima. Los datos (perfiles, partidas, ajustes) siguen en %APPDATA%\Plaii y el
; desinstalador no los toca.

Unicode true
SetCompressor /SOLID lzma
RequestExecutionLevel user

!ifndef VERSION
  !define VERSION "0"
!endif
!ifndef ORIGEN
  !define ORIGEN "salida\windows"
!endif
!ifndef SALIDA
  !define SALIDA "Plaii-instalador.exe"
!endif

!define CLAVE "Software\Microsoft\Windows\CurrentVersion\Uninstall\Plaii"

Name "Plaii"
OutFile "${SALIDA}"
InstallDir "$LOCALAPPDATA\Plaii"
InstallDirRegKey HKCU "Software\Plaii" "Carpeta"
Icon "plaii.ico"
UninstallIcon "plaii.ico"
BrandingText "Plaii ${VERSION}"

!include "MUI2.nsh"
!include "LogicLib.nsh"
!define MUI_ICON "plaii.ico"
!define MUI_UNICON "plaii.ico"
!define MUI_FINISHPAGE_RUN "$INSTDIR\Plaii.exe"
!define MUI_FINISHPAGE_RUN_TEXT "Abrir Plaii"
!insertmacro MUI_PAGE_DIRECTORY
!insertmacro MUI_PAGE_INSTFILES
!insertmacro MUI_PAGE_FINISH
!insertmacro MUI_UNPAGE_CONFIRM
!insertmacro MUI_UNPAGE_INSTFILES
!insertmacro MUI_LANGUAGE "Spanish"

Section "Plaii"
  ; Si Plaii está abierto, no se puede sobrescribir el .exe.
  nsExec::Exec 'cmd /c tasklist /FI "IMAGENAME eq Plaii.exe" | find /I "Plaii.exe"'
  Pop $0
  ${If} $0 == 0
    MessageBox MB_OK|MB_ICONEXCLAMATION "Cierra Plaii antes de instalar y vuelve a pulsar Aceptar."
  ${EndIf}
  SetOutPath "$INSTDIR"
  File /r "${ORIGEN}\*.*"
  Delete "$INSTDIR\portable.txt"   ; instalado = datos en %APPDATA%
  WriteUninstaller "$INSTDIR\Desinstalar.exe"
  CreateShortcut "$DESKTOP\Plaii.lnk" "$INSTDIR\Plaii.exe"
  CreateDirectory "$SMPROGRAMS\Plaii"
  CreateShortcut "$SMPROGRAMS\Plaii\Plaii.lnk" "$INSTDIR\Plaii.exe"
  CreateShortcut "$SMPROGRAMS\Plaii\Desinstalar Plaii.lnk" "$INSTDIR\Desinstalar.exe"
  WriteRegStr HKCU "Software\Plaii" "Carpeta" "$INSTDIR"
  WriteRegStr HKCU "${CLAVE}" "DisplayName" "Plaii"
  WriteRegStr HKCU "${CLAVE}" "DisplayVersion" "${VERSION}"
  WriteRegStr HKCU "${CLAVE}" "Publisher" "Plaii"
  WriteRegStr HKCU "${CLAVE}" "DisplayIcon" "$INSTDIR\Plaii.exe"
  WriteRegStr HKCU "${CLAVE}" "InstallLocation" "$INSTDIR"
  WriteRegStr HKCU "${CLAVE}" "UninstallString" '"$INSTDIR\Desinstalar.exe"'
  WriteRegDWORD HKCU "${CLAVE}" "NoModify" 1
  WriteRegDWORD HKCU "${CLAVE}" "NoRepair" 1
SectionEnd

Section "Uninstall"
  ; Solo el programa: partidas, perfiles y ajustes (%APPDATA%\Plaii) se quedan.
  RMDir /r "$INSTDIR\nucleos"
  RMDir /r "$INSTDIR\incluido"
  Delete "$INSTDIR\*.exe"
  Delete "$INSTDIR\*.dll"
  Delete "$INSTDIR\*.pck"
  Delete "$INSTDIR\LEEME*.txt"
  Delete "$INSTDIR\nube.example.json"
  RMDir "$INSTDIR"
  Delete "$DESKTOP\Plaii.lnk"
  RMDir /r "$SMPROGRAMS\Plaii"
  DeleteRegKey HKCU "${CLAVE}"
  DeleteRegKey HKCU "Software\Plaii"
SectionEnd
