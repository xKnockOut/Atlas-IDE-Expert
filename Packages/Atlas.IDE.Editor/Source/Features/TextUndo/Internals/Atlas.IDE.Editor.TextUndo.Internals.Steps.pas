/// <summary>„Strg+Z nur für Textänderungen“ ohne Fenster: Schritte zurücknehmen, bis sich der Text geändert
/// hat.</summary>
/// <remarks>
/// „Strg+Z nur für Textänderungen“ (#3412), ohne Fenster und ohne Open Tools API: nimmt an einem Puffer Schritte
/// zurück bzw. stellt sie wieder her, bis sich der Text geändert hat. Reine Cursorsprünge im Rückgängig-Puffer der IDE
/// werden so übersprungen.</remarks>
unit Atlas.IDE.Editor.TextUndo.Internals.Steps;

interface

uses
  Atlas.IDE.Editor.TextUndo.Contract;

type
  TAtlasTextUndoSteps = record
  public
    /// <summary>Schritte an ASurface, bis sich der Text geändert hat, höchstens AMaxSteps.</summary>
    class function Run(const ASurface: IAtlasTextUndoSurface; ARedo: Boolean;
      AMaxSteps: Integer): TAtlasTextUndoResult; static;
  end;

implementation

{ TAtlasTextUndoSteps }

class function TAtlasTextUndoSteps.Run(const ASurface: IAtlasTextUndoSurface; ARedo: Boolean;
  AMaxSteps: Integer): TAtlasTextUndoResult;
var
  mBefore: string;
begin
  Result := Default(TAtlasTextUndoResult);
  if ASurface = nil then
  begin
    Exit;
  end;
  mBefore := ASurface.Text;
  while (Result.Steps < AMaxSteps) and ASurface.Step(ARedo) do
  begin
    Inc(Result.Steps);
    if ASurface.Text <> mBefore then
    begin
      Result.Changed := True;
      Break;
    end;
  end;
end;

end.
