unit Atlas.IDE.Editor.Unwrap.Composition;

// Setzt die Befehle des Features „Umschließung entfernen“ (#657) aus dem Hosting zusammen (TAtlasUnwrapActions);
// Install meldet das Hosting an und setzt sie in TAtlasEditorFeatureActions, Uninstall leert sie und meldet das Hosting
// ab.

interface

uses
  Atlas.IDE.Editor.Unwrap.Contract;

type
  TAtlasUnwrapComposition = record
  public
    /// <summary>Befehle des Hostings.</summary>
    class function Actions: TAtlasUnwrapActions; static;
    /// <summary>Umschließung entfernen (#657) anmelden (Ergebnis in der Meldungsansicht) und die Befehle
    /// setzen.</summary>
    class procedure Install; static;
    /// <summary>Befehle leeren, Hosting abmelden.</summary>
    class procedure Uninstall; static;
  end;

implementation

uses
  Atlas.IDE.Editor.Unwrap.Hosting.Command,
  Atlas.IDE.Editor.Commands.FeatureActions,
  Atlas.IDE.Editor.Unwrap.Providers.Answer,
  Atlas.IDE.Foundation.Host,
  Atlas.ToolsApi.Windows.Messages;

{ TAtlasUnwrapComposition }

class function TAtlasUnwrapComposition.Actions: TAtlasUnwrapActions;
begin
  Result := Default(TAtlasUnwrapActions);
  Result.Command :=
    procedure
    begin
      TAtlasIdeUnwrap.Run;
    end;
  Result.Dismiss :=
    procedure
    begin
      TAtlasIdeUnwrap.Dismiss;
    end;
  Result.Modified :=
    procedure
    begin
      TAtlasIdeUnwrap.EditorModified;
    end;
end;

class procedure TAtlasUnwrapComposition.Install;
begin
  TAtlasIdeUnwrap.Install(TAtlasIdeHost.RunningSession, TAtlasIdeMessages.Sink(), TAtlasUnwrapAnswers.New);
  TAtlasEditorFeatureActions.Unwrap := Actions;
end;

class procedure TAtlasUnwrapComposition.Uninstall;
begin
  TAtlasEditorFeatureActions.Unwrap := Default(TAtlasUnwrapActions);
  TAtlasIdeUnwrap.Uninstall;
end;

end.
