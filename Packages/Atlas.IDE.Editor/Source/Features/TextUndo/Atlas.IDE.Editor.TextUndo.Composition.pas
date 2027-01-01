/// <summary>Setzt „Strg+Z nur für Textänderungen“ zusammen und meldet es an und ab.</summary>
/// <remarks>
/// Setzt „Strg+Z nur für Textänderungen“ (#3412) zusammen: Install legt das Hosting mit der Rechnung aus den
/// Providers an, Actions liefert die Befehle für die Tasten, Uninstall gibt es frei. Die Tasten setzt die
/// Shell.</remarks>
unit Atlas.IDE.Editor.TextUndo.Composition;

interface

uses
  System.SysUtils,
  Atlas.IDE.Editor.TextUndo.Contract,
  Atlas.IDE.Editor.TextUndo.Hosting.Editor;

type
  /// <summary>Zusammensetzung des Features.</summary>
  TAtlasTextUndoComposition = record
  private class var
    FUndo: TAtlasIdeTextUndo;
  public
    /// <summary>Befehle des Hostings; ohne Install liefern sie False, die Taste bleibt der IDE.</summary>
    class function Actions: TAtlasTextUndoActions; static;
    /// <summary>Anmelden (ABusy: andere Bearbeitungshilfe läuft, die Taste bleibt dann der IDE).</summary>
    class procedure Install(const ABusy: TFunc<Boolean>); static;
    /// <summary>Abmelden.</summary>
    class procedure Uninstall; static;
  end;

implementation

uses
  Atlas.IDE.Editor.TextUndo.Providers.Rules;

{ TAtlasTextUndoComposition }

class function TAtlasTextUndoComposition.Actions: TAtlasTextUndoActions;
begin
  Result := Default(TAtlasTextUndoActions);
  Result.TryUndo :=
    function: Boolean
    begin
      Result := (FUndo <> nil) and FUndo.TryUndo;
    end;
  Result.TryRedo :=
    function: Boolean
    begin
      Result := (FUndo <> nil) and FUndo.TryRedo;
    end;
end;

class procedure TAtlasTextUndoComposition.Install(const ABusy: TFunc<Boolean>);
begin
  FreeAndNil(FUndo);
  FUndo := TAtlasIdeTextUndo.Create(TAtlasTextUndoRules.New, ABusy);
end;

class procedure TAtlasTextUndoComposition.Uninstall;
begin
  FreeAndNil(FUndo);
end;

end.
