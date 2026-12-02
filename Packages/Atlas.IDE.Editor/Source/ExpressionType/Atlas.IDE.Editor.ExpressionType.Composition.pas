unit Atlas.IDE.Editor.ExpressionType.Composition;

// Setzt die Befehle des Features „Typ des Ausdrucks“ (#689) aus dem Hosting zusammen (TAtlasExpressionTypeActions); die
// Composition des Moduls reicht sie beim Start an TAtlasEditorFeatureActions und leert sie beim Stop.

interface

uses
  Atlas.IDE.Editor.ExpressionType.Contract;

type
  TAtlasExpressionTypeComposition = record
  public
    /// <summary>Befehle des Hostings.</summary>
    class function Actions: TAtlasExpressionTypeActions; static;
  end;

implementation

uses
  Atlas.IDE.Editor.ExpressionType.Hosting.Command;

{ TAtlasExpressionTypeComposition }

class function TAtlasExpressionTypeComposition.Actions: TAtlasExpressionTypeActions;
begin
  Result := Default(TAtlasExpressionTypeActions);
  Result.Command :=
    procedure
    begin
      TAtlasIdeExpressionType.Run;
    end;
  Result.Dismiss :=
    procedure
    begin
      TAtlasIdeExpressionType.Dismiss;
    end;
  Result.Modified :=
    procedure
    begin
      TAtlasIdeExpressionType.EditorModified;
    end;
end;

end.
