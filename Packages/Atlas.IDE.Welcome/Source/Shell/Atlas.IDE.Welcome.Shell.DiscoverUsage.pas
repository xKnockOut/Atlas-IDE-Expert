/// <summary>Gemeinsame Zählung der Befehlsnutzung für die Karte „Atlas entdecken“.</summary>
/// <remarks>
/// Die Quelle der Karte (Atlas.IDE.Welcome.Adapters.Discover) fragt die Zählung von Base (IAtlasCommandUsage) bei jedem
/// Zugriff neu. UnblockAll hebt die gesperrten Tipps auf; das geht auch ohne laufende Zählung, dann schreibt Base
/// direkt in deren Datei.</remarks>
unit Atlas.IDE.Welcome.Shell.DiscoverUsage;

interface

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.CommandUsage,
  Atlas.IDE.Welcome.Adapters.Discover;

type
  /// <summary>Zugang der Karte „Atlas entdecken“ zur Zählung von Base.</summary>
  TAtlasWelcomeDiscoverUsage = class
  public
    /// <summary>Zählung von Base für den Konstruktor von TAtlasIdeDiscover.</summary>
    class function Source: TFunc<IAtlasCommandUsage>; static;
    /// <summary>Titel der Karte in der Sprache der Oberfläche.</summary>
    class function TitleText: TFunc<string>; static;
    /// <summary>Hebt alle Sperren von Tipps auf und speichert sofort; ADiscover ist die laufende Quelle der Karte, nil
    /// ohne.</summary>
    class procedure UnblockAll(ADiscover: TAtlasIdeDiscover); static;
  end;

implementation

uses
  Atlas.IDE.Base.Core.Modules.BaseServices,
  Atlas.IDE.Welcome.Core.TipQueue,
  Atlas.IDE.Welcome.Page.Hosting.Discover,
  Atlas.Plugin.Diagnostics.Guard;

{ TAtlasWelcomeDiscoverUsage }

class function TAtlasWelcomeDiscoverUsage.Source: TFunc<IAtlasCommandUsage>;
begin
  Result :=
    function: IAtlasCommandUsage
    begin
      Result := TAtlasBaseServices.CommandUsage;
    end;
end;

class function TAtlasWelcomeDiscoverUsage.TitleText: TFunc<string>;
begin
  Result :=
    function: string
    begin
      Result := TAtlasDiscoverTexts.TitleText;
    end;
end;

class procedure TAtlasWelcomeDiscoverUsage.UnblockAll(ADiscover: TAtlasIdeDiscover);
var
  mUsage: IAtlasCommandUsage;
  mState: TAtlasDiscoverState;
begin
  mUsage := TAtlasBaseServices.CommandUsage;
  mState := TAtlasDiscoverState.Parse(mUsage.Section(TAtlasDiscover.cSectionName));
  mState.Blocked := nil;
  mUsage.SetSection(TAtlasDiscover.cSectionName, mState.ToJson, True);
  if mUsage.Available and (ADiscover <> nil) then
  begin
    ADiscover.Unblocked;
  end;
  TAtlasGuard.Log('Atlas entdecken (#757): Sperren aufgehoben');
end;

end.
