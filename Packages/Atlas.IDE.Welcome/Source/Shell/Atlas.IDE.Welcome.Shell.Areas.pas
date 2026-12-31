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
  Atlas.IDE.Welcome.Page.Contract.Sources;

type
  TAtlasIdeWelcomeAreas = class abstract
  private
    FOnRefresh: TProc;
  public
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
    /// <summary>Am Ende von Refresh: Kacheln, die kein Bereich hier sind, führen sich nach (eigene Kacheln, #3807).
    /// nil = ohne.</summary>
    property OnRefresh: TProc read FOnRefresh write FOnRefresh;
  end;

implementation

uses
  Atlas.Plugin.Calls.Optional;

{ TAtlasIdeWelcomeAreas }

procedure TAtlasIdeWelcomeAreas.Refresh;
begin
  TAtlasCalls.Call(FOnRefresh);
end;

end.
