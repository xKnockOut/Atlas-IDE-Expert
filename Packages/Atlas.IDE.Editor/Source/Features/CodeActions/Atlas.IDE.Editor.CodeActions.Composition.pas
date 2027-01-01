/// <summary>Setzt das Feature Code-Aktionen zusammen: Regeln und Dienste ins Hosting, Befehle an die Shell.</summary>
/// <remarks>Die Befehle setzt die Shell für Menü, Tasten, Befehlspalette und die übrigen Features.</remarks>
unit Atlas.IDE.Editor.CodeActions.Composition;

interface

uses
  Atlas.ToolsApi.Editor.CommandView,
  Atlas.IDE.Base.Foundation.CodeEdits,
  Atlas.IDE.Base.Foundation.Problems,
  Atlas.IDE.Editor.CodeActions.Contract,
  Atlas.IDE.Editor.CodeActions.Hosting.Commands;

type
  /// <summary>Zusammensetzung des Features Code-Aktionen.</summary>
  TAtlasCodeActionsComposition = record
  private class var
    FCommands: TAtlasIdeCodeActions;
  public
    /// <summary>Befehle anlegen: AView gibt Sitzung, Meldungszeile und obere Ansicht, AEdits übernimmt die
    /// Änderungen, AProblems kennt den Stand der Befunde, AServices öffnet Umbaudialoge und fremde Fenster.</summary>
    class procedure Install(const AView: TAtlasEditorCommandView; const AEdits: IAtlasCodeEdits;
      const AProblems: IAtlasProblemStore; const AServices: TAtlasCodeActionServices); static;
    /// <summary>Gibt die Befehle wieder frei; eine laufende Anfrage wird abgewartet und verworfen.</summary>
    class procedure Uninstall; static;
    /// <summary>Befehle für Menü, Tasten, Palette und andere Features; ohne Install tun sie nichts.</summary>
    class function Actions: TAtlasCodeActionCommands; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Lsp.Contract,
  Atlas.Plugin.Lsp.Contract.CodeActions,
  Atlas.IDE.Editor.CodeActions.Providers.Rules;

{ TAtlasCodeActionsComposition }

class procedure TAtlasCodeActionsComposition.Install(const AView: TAtlasEditorCommandView;
  const AEdits: IAtlasCodeEdits; const AProblems: IAtlasProblemStore; const AServices: TAtlasCodeActionServices);
begin
  if FCommands = nil then
  begin
    FCommands := TAtlasIdeCodeActions.Create(AView, AEdits, AProblems, TAtlasCodeActionRules.New, AServices);
  end;
end;

class procedure TAtlasCodeActionsComposition.Uninstall;
begin
  FreeAndNil(FCommands);
end;

class function TAtlasCodeActionsComposition.Actions: TAtlasCodeActionCommands;
begin
  Result := Default(TAtlasCodeActionCommands);
  Result.Show :=
    procedure
    begin
      if FCommands <> nil then
      begin
        FCommands.Show;
      end;
    end;
  Result.Offer :=
    procedure(const AFound: TArray<TLspCodeAction>)
    begin
      if FCommands <> nil then
      begin
        FCommands.Offer(AFound);
      end;
    end;
  Result.Apply :=
    procedure(const AAction: TLspCodeAction)
    begin
      if FCommands <> nil then
      begin
        FCommands.Apply(AAction);
      end;
    end;
  Result.ApplyTagged :=
    procedure(const ARange: TLspRange; const ATag: string)
    begin
      if FCommands <> nil then
      begin
        FCommands.ApplyTagged(ARange, ATag);
      end;
    end;
end;

end.
