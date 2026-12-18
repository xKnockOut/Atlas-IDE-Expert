/// <summary>Setzt das Feature Code Lens zur Testunit zusammen.</summary>
/// <remarks>
/// Setzt das Feature Code Lens zur Testunit (#189) zusammen: legt die Lens an, die die Editor-Features einer
/// Sitzung besitzen und freigeben.</remarks>
unit Atlas.IDE.Editor.TestUnitLens.Composition;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Lsp.Session,
  Atlas.IDE.Base.Foundation.EditorElements,
  Atlas.ToolsApi.EditorLines.Lens;

type
  TAtlasTestUnitLensComposition = record
  public
    /// <summary>Neue Code Lens zur Testunit; ASession liefert die laufende Sitzung (startet keinen Server), ARun
    /// schickt Befehle an den Server, AElements kennt gezeichnete und ausgeblendete Elemente. Der Aufrufer gibt das
    /// Objekt frei.</summary>
    class function NewLens(const ASession: TFunc<TLspSession>; const ARun: TAtlasLensCommandProc;
      const AElements: IAtlasEditorElements): TObject; static;
  end;

implementation

uses
  Atlas.IDE.Editor.TestUnitLens.Hosting.Lens;

{ TAtlasTestUnitLensComposition }

class function TAtlasTestUnitLensComposition.NewLens(const ASession: TFunc<TLspSession>;
  const ARun: TAtlasLensCommandProc; const AElements: IAtlasEditorElements): TObject;
var
  mSession: TFunc<TLspSession>;
begin
  mSession := ASession;
  Result := TAtlasEditorTestUnitLens.Create(
    function: TLspSession
    begin
      Result := mSession();
    end, ARun, AElements);
end;

end.
