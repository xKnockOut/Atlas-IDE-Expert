unit Atlas.IDE.Editor.LineMove.Composition;

// Setzt die Befehle des Features „Zeilen verschieben und duplizieren“ (#634) aus dem Hosting zusammen
// (TAtlasLineMoveActions); Install meldet das Hosting an und setzt sie in TAtlasEditorFeatureActions, Uninstall leert
// sie und meldet das Hosting ab.

interface

uses
  Atlas.IDE.Editor.LineMove.Contract,
  System.SysUtils;

type
  TAtlasLineMoveComposition = record
  public
    /// <summary>Befehle des Hostings.</summary>
    class function Actions: TAtlasLineMoveActions; static;
    /// <summary>Hosting anmelden (AWarning: Meldung ohne Nachbarmethode) und die Befehle setzen.</summary>
    class procedure Install(const AWarning: TProc<string>); static;
    /// <summary>Befehle leeren, Hosting abmelden.</summary>
    class procedure Uninstall; static;
  end;

implementation

uses
  Atlas.Plugin.Editor.LineMove,
  Atlas.IDE.Editor.LineMove.Hosting.Editor,
  Atlas.IDE.Editor.Commands.FeatureActions;

{ TAtlasLineMoveComposition }

class function TAtlasLineMoveComposition.Actions: TAtlasLineMoveActions;
begin
  Result := Default(TAtlasLineMoveActions);
  Result.MoveUp :=
    procedure
    begin
      TAtlasIdeLineMove.Run(TAtlasLineMoveKind.MoveUp);
    end;
  Result.MoveDown :=
    procedure
    begin
      TAtlasIdeLineMove.Run(TAtlasLineMoveKind.MoveDown);
    end;
  Result.DuplicateUp :=
    procedure
    begin
      TAtlasIdeLineMove.Run(TAtlasLineMoveKind.DuplicateUp);
    end;
  Result.DuplicateDown :=
    procedure
    begin
      TAtlasIdeLineMove.Run(TAtlasLineMoveKind.DuplicateDown);
    end;
end;

class procedure TAtlasLineMoveComposition.Install(const AWarning: TProc<string>);
begin
  TAtlasIdeLineMove.Install(AWarning);
  TAtlasEditorFeatureActions.LineMove := Actions;
end;

class procedure TAtlasLineMoveComposition.Uninstall;
begin
  TAtlasEditorFeatureActions.LineMove := Default(TAtlasLineMoveActions);
  TAtlasIdeLineMove.Uninstall;
end;

end.
