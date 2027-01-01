/// <summary>Setzt die Befehle des Features „Mehrere Einfügemarken“ (#589) aus dem Hosting zusammen und meldet es an
/// und ab.</summary>
/// <remarks>
/// Install legt das Hosting an, Uninstall gibt es frei. Die Befehle (TAtlasMultiCursorActions) setzt die Shell. Für
/// andere Module (#2284) meldet ProvideMultiCarets die Marken als IAtlasMultiCarets an, RevokeMultiCarets ab.</remarks>
unit Atlas.IDE.Editor.MultiCursor.Composition;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Registration.Contract,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.ToolsApi.Editor.Surfaces,
  Atlas.IDE.Editor.MultiCursor.Contract,
  Atlas.IDE.Editor.MultiCursor.Hosting.Editor,
  Atlas.IDE.Editor.MultiCursor.Hosting.Wrap;

type
  /// <summary>Zusammensetzung des Features.</summary>
  TAtlasMultiCursorComposition = record
  private class var
    FMultiCarets: IAtlasRegistration;
    FEditor: TAtlasIdeMultiCursor;
    FWrap: TAtlasIdeWrapSelection;
  public
    /// <summary>Befehle des Hostings; ohne Install tun sie nichts bzw. liefern False, die Taste bleibt der IDE.
    /// </summary>
    class function Actions: TAtlasMultiCursorActions; static;
    /// <summary>Mehr als eine Marke aktiv? Ohne Install False.</summary>
    class function Active: Boolean; static;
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
  Result := (TAtlasMultiCursorComposition.FEditor <> nil) and
    TAtlasMultiCursorComposition.FEditor.TryPlace(AFileName, ACarets);
end;

/// <summary>Zeichen, die Markierungen umschließen (#672); '', solange das Umschließen nicht läuft oder aus ist.
/// </summary>
function WrapChars: string;
begin
  Result := '';
  if (TAtlasMultiCursorComposition.FWrap <> nil) and TAtlasIdeWrapSelection.Enabled then
  begin
    Result := TAtlasMultiCursorComposition.FWrap.Chars;
  end;
end;

{ TAtlasMultiCursorComposition }

class function TAtlasMultiCursorComposition.Active: Boolean;
begin
  Result := (FEditor <> nil) and FEditor.Active;
end;

class function TAtlasMultiCursorComposition.Actions: TAtlasMultiCursorActions;
begin
  Result := Default(TAtlasMultiCursorActions);
  Result.Dismiss :=
    procedure
    begin
      if FEditor <> nil then
      begin
        FEditor.Dismiss;
      end;
    end;
  Result.Modified :=
    procedure(AView: IInterface)
    begin
      if FEditor <> nil then
      begin
        FEditor.ViewModified(AView);
      end;
    end;
  Result.TryNext :=
    function: Boolean
    begin
      Result := (FEditor <> nil) and FEditor.TryNext;
    end;
  Result.TryLineEnds :=
    function: Boolean
    begin
      Result := (FEditor <> nil) and FEditor.TryLineEnds;
    end;
  Result.TryVertical :=
    function(AUp: Boolean): Boolean
    begin
      Result := (FEditor <> nil) and FEditor.TryVertical(AUp);
    end;
  Result.TryBox :=
    function(AMove: TAtlasCaretMove): Boolean
    begin
      Result := (FEditor <> nil) and FEditor.TryBox(AMove);
    end;
  Result.TrySequence :=
    function: Boolean
    begin
      Result := (FEditor <> nil) and FEditor.TrySequence;
    end;
end;

class procedure TAtlasMultiCursorComposition.Install(const ABusy: TFunc<Boolean>;
  const AStatus: TAtlasMultiCursorStatusProc; const ASurfaceOf: TAtlasEditSurfaceFactory);
begin
  if FEditor = nil then
  begin
    FEditor := TAtlasIdeMultiCursor.Create(ABusy, AStatus, TAtlasMultiCursorRules.New, ASurfaceOf, WrapChars);
  end;
end;

class procedure TAtlasMultiCursorComposition.Uninstall;
begin
  FreeAndNil(FEditor);
end;

class procedure TAtlasMultiCursorComposition.InstallWrap(const ABusy: TFunc<Boolean>);
begin
  if FWrap = nil then
  begin
    FWrap := TAtlasIdeWrapSelection.Create(ABusy, TAtlasMultiCursorRules.New);
  end;
end;

class procedure TAtlasMultiCursorComposition.UninstallWrap;
begin
  FreeAndNil(FWrap);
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
