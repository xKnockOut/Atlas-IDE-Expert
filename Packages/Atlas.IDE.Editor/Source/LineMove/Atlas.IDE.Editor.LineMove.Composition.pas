unit Atlas.IDE.Editor.LineMove.Composition;

// Setzt die Befehle des Features „Zeilen verschieben und duplizieren“ (#634) aus dem Hosting zusammen
// (TAtlasLineMoveActions); die Composition des Moduls reicht sie beim Start an TAtlasEditorFeatureActions und leert sie
// beim Stop.

interface

uses
  Atlas.IDE.Editor.LineMove.Contract;

type
  TAtlasLineMoveComposition = record
  public
    /// <summary>Befehle des Hostings.</summary>
    class function Actions: TAtlasLineMoveActions; static;
  end;

implementation

uses
  Atlas.Plugin.Editor.LineMove,
  Atlas.IDE.Editor.LineMove.Hosting.Editor;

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

end.
