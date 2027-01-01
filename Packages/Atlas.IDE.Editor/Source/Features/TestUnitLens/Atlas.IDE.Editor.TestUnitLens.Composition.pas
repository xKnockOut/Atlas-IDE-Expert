/// <summary>Setzt das Feature Testunit (#189) zusammen: Wechsel zur Testunit und Code Lens.</summary>
/// <remarks>Die Befehle setzt die Shell für Menü, Tasten und Befehlspalette des Moduls; dazu die Lens, die die
/// Editor-Features einer Sitzung besitzen und freigeben.</remarks>
unit Atlas.IDE.Editor.TestUnitLens.Composition;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Lsp.Session,
  Atlas.ToolsApi.Editor.CommandView,
  Atlas.ToolsApi.EditorLines.Lens,
  Atlas.IDE.Base.Foundation.CodeEdits,
  Atlas.IDE.Base.Foundation.EditorElements,
  Atlas.IDE.Editor.TestUnitLens.Contract,
  Atlas.IDE.Editor.TestUnitLens.Hosting.Switch;

type
  /// <summary>Zusammensetzung des Features Testunit.</summary>
  TAtlasTestUnitLensComposition = record
  private class var
    FSwitch: TAtlasIdeTestUnitSwitch;
  public
    /// <summary>Befehle anlegen: AView gibt Sitzung, Meldungszeile und obere Ansicht, AEdits legt eine fehlende
    /// Testunit an.</summary>
    class procedure Install(const AView: TAtlasEditorCommandView; const AEdits: IAtlasCodeEdits); static;
    /// <summary>Gibt die Befehle wieder frei; wartet eine laufende Anfrage ab.</summary>
    class procedure Uninstall; static;
    /// <summary>Befehle für Menü, Tasten, Palette und andere Module; ohne Install tun sie nichts.</summary>
    class function Actions: TAtlasTestUnitActions; static;
    /// <summary>Neue Code Lens zur Testunit; ASession liefert die laufende Sitzung (startet keinen Server), ARun
    /// schickt Befehle an den Server, AElements kennt gezeichnete und ausgeblendete Elemente. Ein Klick wechselt wie
    /// der Befehl Switch. Der Aufrufer gibt das Objekt frei.</summary>
    class function NewLens(const ASession: TFunc<TLspSession>; const ARun: TAtlasLensCommandProc;
      const AElements: IAtlasEditorElements): TObject; static;
  end;

implementation

uses
  Atlas.IDE.Editor.TestUnitLens.Hosting.Lens;

{ TAtlasTestUnitLensComposition }

class procedure TAtlasTestUnitLensComposition.Install(const AView: TAtlasEditorCommandView;
  const AEdits: IAtlasCodeEdits);
begin
  if FSwitch = nil then
  begin
    FSwitch := TAtlasIdeTestUnitSwitch.Create(AView, AEdits);
  end;
end;

class procedure TAtlasTestUnitLensComposition.Uninstall;
begin
  FreeAndNil(FSwitch);
end;

class function TAtlasTestUnitLensComposition.Actions: TAtlasTestUnitActions;
begin
  Result := Default(TAtlasTestUnitActions);
  Result.Switch :=
    procedure
    begin
      if FSwitch <> nil then
      begin
        FSwitch.Switch;
      end;
    end;
  Result.OpenFor :=
    procedure(AFileName: string)
    begin
      if FSwitch <> nil then
      begin
        FSwitch.OpenFor(AFileName);
      end;
    end;
end;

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
    end, ARun, AElements, Actions.Switch);
end;

end.
