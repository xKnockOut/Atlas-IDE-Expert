unit Atlas.Tests.ChangedFile;

// Geänderte Datei mit beiden Ständen für Tests, die Änderungen in Blöcke oder Commits aufteilen (#2589).

interface

uses
  Core.BreakingChange.Blocks;

/// <summary>Geänderte Datei APath; die Zeilen der Stände sind durch | getrennt, '' = Datei fehlt dort.</summary>
function Changed(const APath, AOld, ANew: string): TBreakingChangeFile;

implementation

uses
  System.SysUtils;

function Changed(const APath, AOld, ANew: string): TBreakingChangeFile;
begin
  Result := Default(TBreakingChangeFile);
  Result.Path := APath;
  if AOld <> '' then
  begin
    Result.OldLines := AOld.Split(['|']);
  end;
  if ANew <> '' then
  begin
    Result.NewLines := ANew.Split(['|']);
  end;
end;

end.
