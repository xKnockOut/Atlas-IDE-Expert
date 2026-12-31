/// <summary>Sicht der Steuerung auf die Quellen der Bereiche der Atlas-Willkommensseite.</summary>
/// <remarks>
/// Die Quellen der Bereiche der Atlas-Willkommensseite (#753), wie die
/// Steuerung (Atlas.IDE.Welcome.Shell.Commands) und die Köpfe sie sehen: Refresh
/// führt sie nach den Einstellungen nach, Stop hält sie in der Reihenfolge an,
/// die das Beenden der IDE braucht, Release gibt sie frei, dazu die Karte
/// „Neu in Atlas“ (#756). Die Quellen selbst sind Host-Adapters; sie legt die
/// Composition an (Atlas.IDE.Welcome.Shell.Composition.Areas), die Steuerung kennt
/// nur diese Sicht.</remarks>
unit Atlas.IDE.Welcome.Shell.Areas;

interface

uses
  System.SysUtils,
  Atlas.IDE.Welcome.Page.Contract,
  Atlas.IDE.Welcome.Page.Contract.Sections,
  Atlas.IDE.Welcome.Page.Contract.Sources,
  Atlas.IDE.Welcome.Page.Hosting.Frame,
  Atlas.Plugin.Settings.Values;

type
  TAtlasIdeWelcomeAreas = class abstract
  private
    FOnRefresh: TProc;
    FSections: IAtlasWelcomeSections;
    FViews: IAtlasWelcomeViews;
  public
    /// <summary>ASections: Liste der Bereiche dieser Seite; AViews: Verzeichnis ihrer Frames.</summary>
    constructor Create(const ASections: IAtlasWelcomeSections; const AViews: IAtlasWelcomeViews);
    /// <summary>Titel, Reihenfolge und Inhalt nach den Einstellungen (bei jedem Sync der Steuerung). Die Ableitung
    /// führt ihre Bereiche nach und ruft dann diese Fassung (OnRefresh).</summary>
    procedure Refresh; virtual;
    /// <summary>Alle anhalten (Beenden der IDE oder Entladen).</summary>
    procedure Stop; virtual; abstract;
    /// <summary>Nach den Frames: alle Quellen freigeben.</summary>
    procedure Release; virtual; abstract;
    /// <summary>Karte „Neu in Atlas“ (#756); nil = ohne.</summary>
    function News: IAtlasWhatsNewSource; virtual; abstract;
    /// <summary>Die Karte gibt es und sie zeigt etwas.</summary>
    function NewsActive: Boolean; virtual; abstract;
    /// <summary>Nach einem Update steht die Karte oben in der ersten Spalte.</summary>
    function NewsOnTop: Boolean; virtual; abstract;
    /// <summary>Neue Einträge melden; ohne Karte nichts.</summary>
    procedure AnnounceNews(const AItems: TArray<TAtlasWhatsNewItem>); virtual; abstract;
    /// <summary>Karte mit AView zeigen; ohne Karte nichts.</summary>
    procedure ShowNews(AView: TAtlasWhatsNewView); virtual; abstract;
    /// <summary>Titel des Plugins APluginId auf der Willkommensseite der IDE; ohne Bereich seine Kennung.</summary>
    function CaptionOf(const APluginId: string): string;
    /// <summary>Gewünschte Plugins auf der Willkommensseite der IDE: im Atlas-Layout nur die Tafel, sonst Kopf und je
    /// sichtbarem Bereich eins.</summary>
    function WantedPlugins(const ACurrent: TAtlasPluginSettings; AIdePage: Boolean): TArray<string>;
    /// <summary>Liste der Bereiche dieser Seite.</summary>
    property Sections: IAtlasWelcomeSections read FSections;
    /// <summary>Verzeichnis, bei dem die Bereiche ihre Frames anmelden und aus dem die Tafeln sie holen.</summary>
    property Views: IAtlasWelcomeViews read FViews;
    /// <summary>Am Ende von Refresh: Kacheln, die kein Bereich hier sind, führen sich nach (eigene Kacheln, #3807).
    /// nil = ohne.</summary>
    property OnRefresh: TProc read FOnRefresh write FOnRefresh;
  end;

implementation

uses
  Atlas.Plugin.Calls.Optional,
  Atlas.IDE.Welcome.Core.IdePlugins,
  Atlas.IDE.Welcome.Core.Texts,
  Atlas.IDE.Welcome.Foundation.Ids,
  Atlas.IDE.Welcome.Page.Hosting.Texts,
  Atlas.IDE.Welcome.Shell.Settings;

{ TAtlasIdeWelcomeAreas }

constructor TAtlasIdeWelcomeAreas.Create(const ASections: IAtlasWelcomeSections; const AViews: IAtlasWelcomeViews);
begin
  inherited Create;
  FSections := ASections;
  FViews := AViews;
end;

procedure TAtlasIdeWelcomeAreas.Refresh;
begin
  TAtlasCalls.Call(FOnRefresh);
end;

function TAtlasIdeWelcomeAreas.CaptionOf(const APluginId: string): string;
var
  mId: string;
  mSection: TAtlasWelcomeSection;
begin
  mId := TAtlasWelcomePlugins.SectionOf(APluginId);
  if SameText(mId, TAtlasWelcomeIds.cHeader) then
  begin
    Result := TAtlasWelcomeStrings.Text(TAtlasWelcomeTextId.WelcomeHeaderTitle);
  end
  else if SameText(mId, TAtlasWelcomeIds.cBoard) then
  begin
    Result := TAtlasWelcomeHostStrings.Text(TAtlasWelcomeHostTextId.WelcomeBoardTitle);
  end
  else if FSections.Find(mId, mSection) then
  begin
    Result := mSection.PluginTitle;
  end
  else
  begin
    Result := APluginId;
  end;
end;

function TAtlasIdeWelcomeAreas.WantedPlugins(const ACurrent: TAtlasPluginSettings; AIdePage: Boolean): TArray<string>;
var
  mSection: TAtlasWelcomeSection;
  mSections: TArray<string>;
begin
  mSections := nil;
  for mSection in FSections.Visible do
  begin
    if FViews.Exists(mSection.Id) then
    begin
      mSections := mSections + [mSection.Id];
    end;
  end;
  Result := TAtlasWelcomePlugins.Wanted(AIdePage,
    TAtlasWelcomeSettings.From(ACurrent).WelcomePageLayout = 'atlas',
    TAtlasWelcomeSettings.From(ACurrent).WelcomePageHeader, mSections);
end;

end.
