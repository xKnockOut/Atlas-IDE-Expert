/// <summary>Geladene Module eines Prozesses, Adapter zu Windows.</summary>
/// <remarks>
/// Geladene Module (Name, Pfad, Basisadresse, Größe) für das Modul der Fehleradresse (#1820):
///   - Die Liste kommt aus dem Prozess selbst (EnumProcessModulesEx, alle Module auch eines 32-Bit-Programms
///     unter einer 64-Bit-IDE). Sie wird bei jeder Zugriffsverletzung neu gelesen; mit LoadLibrary nachgeladene
///     DLLs sind damit dabei, ohne dass Atlas Lade- und Entladeereignisse mitschreiben muss.
///   - Kann eine 32-Bit-IDE ein 64-Bit-Programm nicht lesen, bleibt die Liste leer; die Einstufung nimmt dann den
///     Namen aus der Meldung der RTL bzw. den obersten Rahmen ohne Symbole.</remarks>
unit Atlas.IDE.Debugger.Debug.Internals.ModuleSnapshot;

interface

uses
  Atlas.IDE.Debugger.Debug.Contract.Modules;

type
  /// <summary>Liest die geladenen Module eines Prozesses.</summary>
  TAtlasModuleSnapshot = record
  public const
    /// <summary>Höchstens so viele Module liest Atlas.</summary>
    cMaxModules = 4096;
  public
    /// <summary>Geladene Module des Prozesses AProcessId, das Programm selbst zuerst; leer, wenn er sich nicht lesen
    /// lässt.</summary>
    class function Read(AProcessId: Cardinal): TAtlasDebugModuleList; static;
  end;

implementation

uses
  System.SysUtils,
  Winapi.Windows,
  Winapi.PsAPI,
  Atlas.Plugin.Diagnostics.Guard;

const
  cListModulesAll = $03;

/// <summary>Handles der Module von AProcess nach AModules (ASize Bytes); ANeeded: nötige Bytes für alle.</summary>
function AtlasEnumProcessModulesEx(AProcess: THandle; AModules: Pointer; ASize: DWORD; var ANeeded: DWORD;
  AFilter: DWORD): BOOL; stdcall; external 'psapi.dll' name 'EnumProcessModulesEx';

{ TAtlasModuleSnapshot }

class function TAtlasModuleSnapshot.Read(AProcessId: Cardinal): TAtlasDebugModuleList;
var
  mProcess: THandle;
  mHandles: array of HMODULE;
  mNeeded: DWORD;
  mIndex, mCount: Integer;
  mInfo: TModuleInfo;
  mName: array[0..MAX_PATH] of Char;
begin
  Result := nil;
  if AProcessId = 0 then
  begin
    Exit;
  end;
  mProcess := OpenProcess(PROCESS_QUERY_INFORMATION or PROCESS_VM_READ, False, AProcessId);
  if mProcess = 0 then
  begin
    TAtlasGuard.Log(Format('Module des Prozesses nicht lesbar (OpenProcess, Fehler %d)', // german-ok: Protokoll
      [GetLastError]));
    Exit;
  end;
  try
    SetLength(mHandles, cMaxModules);
    mNeeded := 0;
    if not AtlasEnumProcessModulesEx(mProcess, @mHandles[0], DWORD(Length(mHandles) * SizeOf(HMODULE)), mNeeded,
      cListModulesAll) then
    begin
      // 32-Bit-IDE und 64-Bit-Programm (ERROR_PARTIAL_COPY): Name aus der Meldung bzw. dem Stapel.
      TAtlasGuard.Log(Format('Module nicht lesbar (EnumProcessModulesEx, Fehler %d)', // german-ok: Protokoll
        [GetLastError]));
      Exit;
    end;
    mCount := Integer(mNeeded div SizeOf(HMODULE));
    if mCount > Length(mHandles) then
    begin
      mCount := Length(mHandles);
    end;
    for mIndex := 0 to mCount - 1 do
    begin
      if GetModuleInformation(mProcess, mHandles[mIndex], @mInfo, SizeOf(mInfo)) and
        (GetModuleFileNameEx(mProcess, mHandles[mIndex], mName, Length(mName)) > 0) then
      begin
        Result := Result + [TAtlasDebugLoadedModule.Create(mName, UInt64(NativeUInt(mInfo.lpBaseOfDll)),
          mInfo.SizeOfImage)];
      end;
    end;
  finally
    CloseHandle(mProcess);
  end;
end;

end.
