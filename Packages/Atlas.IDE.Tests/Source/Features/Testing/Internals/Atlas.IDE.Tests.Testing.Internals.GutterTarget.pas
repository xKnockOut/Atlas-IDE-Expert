/// <summary>Datei und Zeile eines Befehls der Rinne: zuletzt rechts geklickte Zeile, sonst die Schreibmarke.</summary>
/// <remarks>
/// Datei und Zeile, auf die sich ein Befehl der Rinne bezieht (Mutationslauf #1460, Testvorschlag zur Mutante #2406):
/// die zuletzt rechts geklickte Zeile der Rinne, sonst die Schreibmarke im oberen Editor.</remarks>
unit Atlas.IDE.Tests.Testing.Internals.GutterTarget;

interface

type
  TAtlasGutterTarget = class
  public
    /// <summary>Datei und Zeile (ab 0) im oberen Editor: zuletzt rechts geklickte Zeile der Rinne, sonst der Cursor.
    /// False ohne Unit (.pas) im oberen Editor.</summary>
    class function TopUnit(out AFileName: string; out ALine: Integer): Boolean; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Tests.Testing.Internals.Host;

{ TAtlasGutterTarget }

class function TAtlasGutterTarget.TopUnit(out AFileName: string; out ALine: Integer): Boolean;
var
  mCursor: Integer;
begin
  if not TAtlasTestsHost.Ide.TopEditor(AFileName, mCursor) or not SameText(ExtractFileExt(AFileName), '.pas') then
  begin
    AFileName := '';
    ALine := -1;
    Exit(False);
  end;
  if not TAtlasTestsHost.TakeGutterLine(AFileName, ALine) then
  begin
    ALine := mCursor;
  end;
  Result := True;
end;

end.
