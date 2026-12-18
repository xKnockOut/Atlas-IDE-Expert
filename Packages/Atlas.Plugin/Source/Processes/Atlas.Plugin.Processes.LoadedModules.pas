/// <summary>Module im Prozess der IDE mit vollem Pfad, für die Erkennung anderer Erweiterungen; nur Windows.</summary>
/// <remarks>
/// Module (BPL, DLL, EXE) im Prozess der IDE mit vollem Pfad, für die Erkennung
/// anderer Erweiterungen: fremde Vervollständigung (#494) und Überschneidungen
/// in der Einrichtung (#3380). Nur Windows; ausgewertet wird ohne Windows
/// (TAtlasKeyConflicts.CompletionExtensions, TAtlasExtensionOverlaps).
/// </remarks>
unit Atlas.Plugin.Processes.LoadedModules;

interface

type
  TAtlasLoadedModules = class
  public
    /// <summary>Pfade der geladenen Module; leer, wenn Windows sie nicht liefert.</summary>
    class function Names: TArray<string>; static;
  end;

implementation

uses
  Winapi.Windows,
  Winapi.PsAPI;

class function TAtlasLoadedModules.Names: TArray<string>;
var
  mModules: array[0..1023] of HMODULE;
  mNeeded: DWORD;
  mIndex: Integer;
  mName: array[0..MAX_PATH] of Char;
begin
  Result := nil;
  if not EnumProcessModules(GetCurrentProcess, @mModules[0], SizeOf(mModules), mNeeded) then
  begin
    Exit;
  end;
  for mIndex := 0 to Integer(mNeeded div SizeOf(HMODULE)) - 1 do
  begin
    if (mIndex <= High(mModules)) and (GetModuleFileName(mModules[mIndex], mName, Length(mName)) > 0) then
    begin
      Result := Result + [string(mName)];
    end;
  end;
end;

end.
