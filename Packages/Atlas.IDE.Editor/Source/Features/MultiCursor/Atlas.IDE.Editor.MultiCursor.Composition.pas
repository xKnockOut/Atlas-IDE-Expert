/// <summary>Setzt die Befehle des Features „Mehrere Einfügemarken“ aus dem Hosting zusammen und meldet es an und
/// ab.</summary>
/// <remarks>
/// Setzt die Befehle des Features „Mehrere Einfügemarken“ (#589) aus dem Hosting zusammen (TAtlasMultiCursorActions);
/// Install meldet das Hosting an, Uninstall meldet es ab. Die Befehle setzt die Shell. Für andere Module (#2284)
/// meldet ProvideMultiCarets die Marken als IAtlasMultiCarets an, RevokeMultiCarets ab.</remarks>
unit Atlas.IDE.Editor.MultiCursor.Composition;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Registration.Contract,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.ToolsApi.Editor.Surfaces,
  Atlas.IDE.Editor.MultiCursor.Contract,
  Atlas.IDE.Editor.MultiCursor.Hosting.Editor;

type
  TAtlasMultiCursorComposition = record
  private class var
    FMultiCarets: IAtlasRegistration;
  public
    /// <summary>Befehle des Hostings.</summary>
    class function Actions: TAtlasMultiCursorActions; static;
    /// <summary>Mehrere Einfügemarken (#589; ABusy: gesperrt, AStatus: Statusfeld, ASurfaceOf: Puffer einer Ansicht)
    /// anmelden.</summary>
    class procedure Install(const ABusy: TFunc<Boolean>; const AStatus: TAtlasMultiCursorStatusProc;
      const ASurfaceOf: TAtlasEditSurfaceFactory); static;
    /// <summary>Hosting abmelden.</summary>
    class procedure Uninstall; static;
    /// <summary>Markierung umschließen (#672; ABusy: gesperrt) anmelden; nach dem Mitziehen von Bezeichnern.</summary>
    class procedure InstallWrap(const ABusy: TFunc<Boolean>); static;
    /// <summary>Markierung umschließen abmelden.</summary>
    class procedure UninstallWrap; static;
    /// <summary>Mehrfachmarken als IAtlasMultiCarets über AScope anmelden (#2284).</summary>
    class procedure ProvideMultiCarets(const AScope: IAtlasModuleScope); static;
    /// <summary>IAtlasMultiCarets abmelden.</summary>
    class procedure RevokeMultiCarets; static;
  end;

implementation

uses
  Atlas.IDE.Base.Foundation.MultiCarets,
  Atlas.IDE.Editor.MultiCursor.Hosting.Wrap,
  Atlas.IDE.Editor.MultiCursor.Hosting.Box,
  Atlas.IDE.Editor.MultiCursor.Hosting.Sequence,
  Atlas.IDE.Editor.MultiCursor.Adapters.MultiCarets,
  Atlas.IDE.Editor.MultiCursor.Providers.Rules;

/// <summary>Mehrfachmarken eingeschaltet (editor.multiCursor)?</summary>
function MultiCaretsAvailable: Boolean;
begin
  Result := TAtlasIdeMultiCursor.Enabled;
end;

/// <summary>Marken in der vorderen Datei setzen (#2284).</summary>
function PlaceMultiCarets(const AFileName: string; const ACarets: TAtlasCarets): Boolean;
begin
  Result := TAtlasIdeMultiCursor.TryPlace(AFileName, ACarets);
end;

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
    begin
      TAtlasIdeMultiCursor.ViewModified(AView);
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
  Result.TryBox :=
    function(AMove: TAtlasCaretMove): Boolean
    begin
      Result := TAtlasIdeCaretBox.TryStep(AMove);
    end;
  Result.TrySequence :=
    function: Boolean
    begin
      Result := TAtlasIdeCaretSequence.TryOpen;
    end;
end;

class procedure TAtlasMultiCursorComposition.Install(const ABusy: TFunc<Boolean>;
  const AStatus: TAtlasMultiCursorStatusProc; const ASurfaceOf: TAtlasEditSurfaceFactory);
begin
  TAtlasIdeMultiCursor.Install(ABusy, AStatus, TAtlasMultiCursorRules.New, ASurfaceOf);
end;

class procedure TAtlasMultiCursorComposition.Uninstall;
begin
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

class procedure TAtlasMultiCursorComposition.ProvideMultiCarets(const AScope: IAtlasModuleScope);
begin
  RevokeMultiCarets;
  FMultiCarets := AScope.Provide(IAtlasMultiCarets,
    TAtlasMultiCaretsAdapter.Create(MultiCaretsAvailable, PlaceMultiCarets) as IAtlasMultiCarets);
end;

class procedure TAtlasMultiCursorComposition.RevokeMultiCarets;
begin
  if FMultiCarets <> nil then
  begin
    FMultiCarets.Revoke;
    FMultiCarets := nil;
  end;
end;

end.
