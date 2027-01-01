/// <summary>Setzt die Befehle des Features „Typ des Ausdrucks“ aus dem Hosting zusammen und meldet es an und
/// ab.</summary>
/// <remarks>Install nimmt Sitzung und Meldungsansicht aus der Shell; die Shell setzt auch die Befehle (#689).
/// </remarks>
unit Atlas.IDE.Editor.ExpressionType.Composition;

interface

uses
  System.SysUtils,
  Atlas.IDE.Editor.ExpressionType.Contract,
  Atlas.IDE.Editor.ExpressionType.Hosting.Command;

type
  /// <summary>Zusammensetzung des Features.</summary>
  TAtlasExpressionTypeComposition = record
  private class var
    FCommand: TAtlasIdeExpressionType;
  public
    /// <summary>Befehle des Hostings; ohne Install tun sie nichts.</summary>
    class function Actions: TAtlasExpressionTypeActions; static;
    /// <summary>Typ des markierten Ausdrucks (#689) anmelden: ASession liefert die laufende Sitzung, AMessage
    /// schreibt Fehler in die Meldungsansicht.</summary>
    class procedure Install(const ASession: TAtlasExpressionTypeSessionFunc; const AMessage: TProc<string>); static;
    /// <summary>Hosting abmelden und freigeben.</summary>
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
      // RunCommand und CloseCommand nehmen auch nil (ohne Install).
      TAtlasIdeExpressionType.RunCommand(FCommand);
    end;
  Result.Dismiss :=
    procedure
    begin
      TAtlasIdeExpressionType.CloseCommand(FCommand);
    end;
  Result.Modified :=
    procedure
    begin
      TAtlasIdeExpressionType.CloseCommand(FCommand);
    end;
end;

class procedure TAtlasExpressionTypeComposition.Install(const ASession: TAtlasExpressionTypeSessionFunc;
  const AMessage: TProc<string>);
begin
  if FCommand = nil then
  begin
    FCommand := TAtlasIdeExpressionType.Create(ASession, AMessage, TAtlasExpressionTypeAnswers.New);
  end;
end;

class procedure TAtlasExpressionTypeComposition.Uninstall;
begin
  FreeAndNil(FCommand);
end;

end.
