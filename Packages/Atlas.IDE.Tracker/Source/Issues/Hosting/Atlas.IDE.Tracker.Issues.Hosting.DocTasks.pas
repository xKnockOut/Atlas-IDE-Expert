/// <summary>Findet zu einer Zeile der gesetzten Beschreibung den Punkt der Checkliste, ohne VCL.</summary>
/// <remarks>
/// Rechtsklick auf einen Punkt der Checkliste im Fenster „Atlas-Issue“ (#2644): Das Kästchen steht nur in der ersten
/// Zeile eines Punkts. Umbrochene Zeilen, Unterpunkte ohne Kästchen und Absätze darin sind weiter eingerückt; der
/// Punkt ist deshalb die nächste weniger eingerückte Zeile darüber, die ein Kästchen hat. Text hinter der Liste ist
/// nicht eingerückt und gehört zu keinem Punkt. Codeblöcke haben einen eigenen Rand, stehen aber immer außerhalb der
/// Liste; auch sie gehören zu keinem Punkt.
/// </remarks>
unit Atlas.IDE.Tracker.Issues.Hosting.DocTasks;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Documentation.Layout;

type
  /// <summary>Ordnet Zeilen der gesetzten Doku den Kästchen einer Checkliste zu.</summary>
  TAtlasDocTaskLines = class
  private
    /// <summary>Link des Kästchens in ALine nach AIsTask; -1 ohne.</summary>
    class function TaskLinkIn(const ALayout: TAtlasDocLayout; ALine: Integer; const AIsTask: TFunc<string, Boolean>):
      Integer; static;
  public
    /// <summary>Index in ALayout.Links des Kästchens, zu dessen Punkt die Zeile ALine gehört; -1 ohne. AIsTask
    /// erkennt das Ziel eines Kästchens.</summary>
    class function TaskLinkOf(const ALayout: TAtlasDocLayout; ALine: Integer; const AIsTask: TFunc<string, Boolean>):
      Integer; static;
  end;

implementation

{ TAtlasDocTaskLines }

class function TAtlasDocTaskLines.TaskLinkIn(const ALayout: TAtlasDocLayout; ALine: Integer;
  const AIsTask: TFunc<string, Boolean>): Integer;
var
  mSpan: TAtlasDocSpan;
begin
  for mSpan in ALayout.Lines[ALine].Spans do
  begin
    if (mSpan.Link >= 0) and (ALayout.Links[mSpan.Link].Kind = TAtlasDocLinkKind.Url) and
      AIsTask(ALayout.Links[mSpan.Link].Url) then
    begin
      Exit(mSpan.Link);
    end;
  end;
  Result := -1;
end;

class function TAtlasDocTaskLines.TaskLinkOf(const ALayout: TAtlasDocLayout; ALine: Integer;
  const AIsTask: TFunc<string, Boolean>): Integer;
var
  mLine, mLeft: Integer;
begin
  Result := -1;
  if (ALine < 0) or (ALine > High(ALayout.Lines)) or ALayout.Lines[ALine].Shaded then
  begin
    Exit;
  end;
  // Die Zeile selbst zählt immer, darüber nur weniger eingerückte.
  mLeft := MaxInt;
  for mLine := ALine downto 0 do
  begin
    if (Length(ALayout.Lines[mLine].Spans) > 0) and (ALayout.Lines[mLine].Spans[0].Left < mLeft) then
    begin
      mLeft := ALayout.Lines[mLine].Spans[0].Left;
      Result := TaskLinkIn(ALayout, mLine, AIsTask);
      if Result >= 0 then
      begin
        Exit;
      end;
    end;
  end;
end;

end.
