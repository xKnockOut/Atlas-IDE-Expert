/// <summary>Setzt „Strg+Z nur für Textänderungen“ zusammen und meldet es an und ab.</summary>
/// <remarks>
/// Setzt „Strg+Z nur für Textänderungen“ (#3412) zusammen: Install meldet das Hosting mit der Rechnung aus den
/// Providers an, Actions liefert die Befehle für die Tasten, Uninstall meldet ab. Die Tasten setzt die Shell.</remarks>
unit Atlas.IDE.Editor.TextUndo.Composition;

interface

uses
  System.SysUtils,
  Atlas.IDE.Editor.TextUndo.Contract;

type
  TAtlasTextUndoComposition = record
  public
    /// <summary>Befehle des Hostings.</summary>
    class function Actions: TAtlasTextUndoActions; static;
    /// <summary>Anmelden (ABusy: andere Bearbeitungshilfe läuft, die Taste bleibt dann der IDE).</summary>
    class procedure Install(const ABusy: TFunc<Boolean>); static;
    /// <summary>Abmelden.</summary>
    class procedure Uninstall; static;
  end;

implementation

uses
  Atlas.IDE.Editor.TextUndo.Providers.Rules,
  Atlas.IDE.Editor.TextUndo.Hosting.Editor;

{ TAtlasTextUndoComposition }

class function TAtlasTextUndoComposition.Actions: TAtlasTextUndoActions;
begin
  Result := Default(TAtlasTextUndoActions);
  Result.TryUndo :=
    function: Boolean
    begin
      Result := TAtlasIdeTextUndo.TryUndo;
    end;
  Result.TryRedo :=
    function: Boolean
    begin
      Result := TAtlasIdeTextUndo.TryRedo;
    end;
end;

class procedure TAtlasTextUndoComposition.Install(const ABusy: TFunc<Boolean>);
begin
  TAtlasIdeTextUndo.Install(TAtlasTextUndoRules.New, ABusy);
end;

class procedure TAtlasTextUndoComposition.Uninstall;
begin
  TAtlasIdeTextUndo.Uninstall;
end;

end.
