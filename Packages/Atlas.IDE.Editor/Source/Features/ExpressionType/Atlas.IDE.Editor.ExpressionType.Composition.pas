/// <summary>Setzt die Befehle des Features „Typ des Ausdrucks“ aus dem Hosting zusammen und meldet es an und
/// ab.</summary>
/// <remarks>
/// Setzt die Befehle des Features „Typ des Ausdrucks“ (#689) aus dem Hosting zusammen (TAtlasExpressionTypeActions);
/// Install meldet das Hosting mit Sitzung und Meldungsansicht aus der Shell an, Uninstall meldet es ab. Die Befehle
/// setzt die Shell.</remarks>
unit Atlas.IDE.Editor.ExpressionType.Composition;

interface

uses
  System.SysUtils,
  Atlas.IDE.Editor.ExpressionType.Contract,
  Atlas.IDE.Editor.ExpressionType.Hosting.Command;

type
  TAtlasExpressionTypeComposition = record
  public
    /// <summary>Befehle des Hostings.</summary>
    class function Actions: TAtlasExpressionTypeActions; static;
    /// <summary>Typ des markierten Ausdrucks (#689) anmelden: ASession liefert die laufende Sitzung, AMessage
    /// schreibt Fehler in die Meldungsansicht.</summary>
    class procedure Install(const ASession: TAtlasExpressionTypeSessionFunc; const AMessage: TProc<string>); static;
    /// <summary>Hosting abmelden.</summary>
    class procedure Uninstall; static;
  end;

implementation

uses
  Atlas.IDE.Editor.ExpressionType.Providers.Answer;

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

class procedure TAtlasExpressionTypeComposition.Install(const ASession: TAtlasExpressionTypeSessionFunc;
  const AMessage: TProc<string>);
begin
  TAtlasIdeExpressionType.Install(ASession, AMessage, TAtlasExpressionTypeAnswers.New);
end;

class procedure TAtlasExpressionTypeComposition.Uninstall;
begin
  TAtlasIdeExpressionType.Uninstall;
end;

end.
