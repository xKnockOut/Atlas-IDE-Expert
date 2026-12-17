/// <summary>Tasten, solange ein Schattenvorschlag am Cursor steht, ohne Open Tools API.</summary>
/// <remarks>
/// Tasten, solange ein Schattenvorschlag am Cursor steht (#1890), ohne Open Tools API: Tab übernimmt alles,
/// Strg+→ das nächste Wort, Esc verwirft. Mit anderen Umschalttasten gehört die Taste dem Editor.</remarks>
unit Atlas.IDE.Editor.Typing.GhostKeys;

interface

uses
  System.Classes,
  Atlas.IDE.Editor.Typing.Contract.Ghost;

type
  TAtlasGhostKeys = record
  public const
    cKeyTab = $09;
    cKeyEscape = $1B;
    cKeyRight = $27;
  public
    /// <summary>Was die Taste AKey mit AShift beim sichtbaren Vorschlag tut.</summary>
    class function KeyOf(AKey: Word; AShift: TShiftState): TAtlasGhostKey; static;
  end;

implementation

{ TAtlasGhostKeys }

class function TAtlasGhostKeys.KeyOf(AKey: Word; AShift: TShiftState): TAtlasGhostKey;
begin
  Result := TAtlasGhostKey.None;
  if (AKey = cKeyTab) and (AShift = []) then
  begin
    Result := TAtlasGhostKey.AcceptAll;
  end
  else if (AKey = cKeyEscape) and (AShift = []) then
  begin
    Result := TAtlasGhostKey.Reject;
  end
  else if (AKey = cKeyRight) and (AShift = [ssCtrl]) then
  begin
    Result := TAtlasGhostKey.AcceptWord;
  end;
end;

end.
