unit Atlas.IDE.Editor.TestUnitLens.Composition;

// Setzt das Feature Code Lens zur Testunit (#189) zusammen: legt die Lens an, die die Editor-Features einer
// Sitzung besitzen und freigeben.

interface

uses
  System.SysUtils,
  Atlas.Plugin.Lsp.Session,
  Atlas.ToolsApi.EditorLines.Lens;

type
  TAtlasTestUnitLensComposition = record
  public
    /// <summary>Neue Code Lens zur Testunit; ASession liefert die laufende Sitzung (startet keinen Server), ARun
    /// schickt Befehle an den Server. Der Aufrufer gibt das Objekt frei.</summary>
    class function NewLens(const ASession: TFunc<TLspSession>; const ARun: TAtlasLensCommandProc): TObject; static;
  end;

implementation

uses
  Atlas.IDE.Editor.TestUnitLens.Hosting.Lens;

{ TAtlasTestUnitLensComposition }

class function TAtlasTestUnitLensComposition.NewLens(const ASession: TFunc<TLspSession>;
  const ARun: TAtlasLensCommandProc): TObject;
var
  mSession: TFunc<TLspSession>;
begin
  mSession := ASession;
  Result := TAtlasEditorTestUnitLens.Create(
    function: TLspSession
    begin
      Result := mSession();
    end, ARun);
end;

end.
