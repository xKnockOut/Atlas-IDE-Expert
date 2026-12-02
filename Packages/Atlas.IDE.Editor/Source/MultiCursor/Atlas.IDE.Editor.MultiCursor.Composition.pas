unit Atlas.IDE.Editor.MultiCursor.Composition;

// Setzt die Befehle des Features „Mehrere Einfügemarken“ (#589) aus dem Hosting zusammen (TAtlasMultiCursorActions);
// Install meldet das Hosting an und setzt sie in TAtlasEditorFeatureActions, Uninstall leert sie und meldet das Hosting
// ab.

interface

uses
  System.SysUtils,
  Atlas.IDE.Editor.MultiCursor.Contract,
  Atlas.IDE.Editor.MultiCursor.Hosting.Editor;

type
  TAtlasMultiCursorComposition = record
  public
    /// <summary>Befehle des Hostings.</summary>
    class function Actions: TAtlasMultiCursorActions; static;
    /// <summary>Mehrere Einfügemarken (#589; ABusy: gesperrt, AStatus: Statusfeld) anmelden und die Befehle
    /// setzen.</summary>
    class procedure Install(const ABusy: TFunc<Boolean>; const AStatus: TAtlasMultiCursorStatusProc); static;
    /// <summary>Befehle leeren, Hosting abmelden.</summary>
    class procedure Uninstall; static;
    /// <summary>Markierung umschließen (#672; ABusy: gesperrt) anmelden; nach dem Mitziehen von Bezeichnern.</summary>
    class procedure InstallWrap(const ABusy: TFunc<Boolean>); static;
    /// <summary>Markierung umschließen abmelden.</summary>
    class procedure UninstallWrap; static;
  end;

implementation

uses
  ToolsAPI,
  Atlas.IDE.Editor.Commands.FeatureActions,
  Atlas.IDE.Editor.MultiCursor.Hosting.Wrap,
  Atlas.IDE.Editor.MultiCursor.Providers.Rules;

{ TAtlasMultiCursorComposition }

class function TAtlasMultiCursorComposition.Actions: TAtlasMultiCursorActions;
begin
  Result := Default(TAtlasMultiCursorActions);
  Result.Dismiss :=
    procedure
    begin
      TAtlasIdeMultiCursor.Dismiss;
    end;
  Result.Modified :=
    procedure(AView: IInterface)
    var
      mView: IOTAEditView;
    begin
      if Supports(AView, IOTAEditView, mView) then
      begin
        TAtlasIdeMultiCursor.EditorModified(mView);
      end;
    end;
  Result.TryNext :=
    function: Boolean
    begin
      Result := TAtlasIdeMultiCursor.TryNext;
    end;
  Result.TryLineEnds :=
    function: Boolean
    begin
      Result := TAtlasIdeMultiCursor.TryLineEnds;
    end;
  Result.TryVertical :=
    function(AUp: Boolean): Boolean
    begin
      Result := TAtlasIdeMultiCursor.TryVertical(AUp);
    end;
end;

class procedure TAtlasMultiCursorComposition.Install(const ABusy: TFunc<Boolean>;
  const AStatus: TAtlasMultiCursorStatusProc);
begin
  TAtlasIdeMultiCursor.Install(ABusy, AStatus, TAtlasMultiCursorRules.New);
  TAtlasEditorFeatureActions.MultiCursor := Actions;
end;

class procedure TAtlasMultiCursorComposition.Uninstall;
begin
  TAtlasEditorFeatureActions.MultiCursor := Default(TAtlasMultiCursorActions);
  TAtlasIdeMultiCursor.Uninstall;
end;

class procedure TAtlasMultiCursorComposition.InstallWrap(const ABusy: TFunc<Boolean>);
begin
  TAtlasIdeWrapSelection.Install(ABusy, TAtlasMultiCursorRules.New);
end;

class procedure TAtlasMultiCursorComposition.UninstallWrap;
begin
  TAtlasIdeWrapSelection.Uninstall;
end;

end.
