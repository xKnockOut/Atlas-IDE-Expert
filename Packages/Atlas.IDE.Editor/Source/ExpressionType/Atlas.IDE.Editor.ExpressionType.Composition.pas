unit Atlas.IDE.Editor.ExpressionType.Composition;

// Setzt die Befehle des Features „Typ des Ausdrucks“ (#689) aus dem Hosting zusammen (TAtlasExpressionTypeActions);
// Install meldet das Hosting an und setzt sie in TAtlasEditorFeatureActions, Uninstall leert sie und meldet das Hosting
// ab.

interface

uses
  Atlas.IDE.Editor.ExpressionType.Contract;

type
  TAtlasExpressionTypeComposition = record
  public
    /// <summary>Befehle des Hostings.</summary>
    class function Actions: TAtlasExpressionTypeActions; static;
    /// <summary>Typ des markierten Ausdrucks (#689) anmelden (Fehler in der Meldungsansicht) und die Befehle
    /// setzen.</summary>
    class procedure Install; static;
    /// <summary>Befehle leeren, Hosting abmelden.</summary>
    class procedure Uninstall; static;
  end;

implementation

uses
  Atlas.IDE.Editor.ExpressionType.Hosting.Command,
  Atlas.IDE.Editor.Commands.FeatureActions,
  Atlas.IDE.Editor.ExpressionType.Providers.Answer,
  Atlas.IDE.Foundation.Host,
  Atlas.ToolsApi.Windows.Messages;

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

class procedure TAtlasExpressionTypeComposition.Install;
begin
  TAtlasIdeExpressionType.Install(TAtlasIdeHost.RunningSession, TAtlasIdeMessages.Sink(),
    TAtlasExpressionTypeAnswers.New);
  TAtlasEditorFeatureActions.ExpressionType := Actions;
end;

class procedure TAtlasExpressionTypeComposition.Uninstall;
begin
  TAtlasEditorFeatureActions.ExpressionType := Default(TAtlasExpressionTypeActions);
  TAtlasIdeExpressionType.Uninstall;
end;

end.
