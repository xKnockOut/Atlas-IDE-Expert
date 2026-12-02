unit Atlas.IDE.Editor.TextUndo.Providers.Rules;

// Stellt die Rechnung von Atlas.IDE.Editor.TextUndo.Steps als IAtlasTextUndoRules für den Editorteil bereit (#3412);
// die Composition reicht sie beim Anmelden an Atlas.IDE.Editor.TextUndo.Hosting.Editor.

interface

uses
  Atlas.IDE.Editor.TextUndo.Contract;

type
  TAtlasTextUndoRules = class(TInterfacedObject, IAtlasTextUndoRules)
  public
    function Run(const ASurface: IAtlasTextUndoSurface; ARedo: Boolean; AMaxSteps: Integer): TAtlasTextUndoResult;
    /// <summary>Neue Instanz als Vertrag.</summary>
    class function New: IAtlasTextUndoRules; static;
  end;

implementation

uses
  Atlas.IDE.Editor.TextUndo.Steps;

{ TAtlasTextUndoRules }

class function TAtlasTextUndoRules.New: IAtlasTextUndoRules;
begin
  Result := TAtlasTextUndoRules.Create;
end;

function TAtlasTextUndoRules.Run(const ASurface: IAtlasTextUndoSurface; ARedo: Boolean;
  AMaxSteps: Integer): TAtlasTextUndoResult;
begin
  Result := TAtlasTextUndoSteps.Run(ASurface, ARedo, AMaxSteps);
end;

end.
