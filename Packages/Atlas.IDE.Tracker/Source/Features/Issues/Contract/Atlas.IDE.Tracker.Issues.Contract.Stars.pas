/// <summary>Vertrag für das Beobachten von Issues (Stern): Stand am Issue und Umschalten.</summary>
/// <remarks>
/// Beobachten (#2435): YouTrack meldet Änderungen an Issues mit Stern, Atlas mit „starred“ in issues.notify.scope
/// ebenso. Ein Anbieter ohne Stern (GitHub: Abonnieren geht dort nur über eine vorhandene Benachrichtigung) setzt
/// IAtlasTrackerStars nicht um; dann fehlen Knopf und Menüpunkt.</remarks>
unit Atlas.IDE.Tracker.Issues.Contract.Stars;

interface

uses
  Atlas.IDE.Tracker.Issues.Contract;

type
  /// <summary>Was Fenster und Menü zum Stern zeigen.</summary>
  TAtlasTrackerStarState = record
    /// <summary>Der Tracker kennt den Stern; sonst fehlen Knopf und Menüpunkt.</summary>
    Available: Boolean;
    /// <summary>Beobachtet; unbekannt gilt als nicht beobachtet.</summary>
    Starred: Boolean;
    /// <summary>Umschalten läuft.</summary>
    Busy: Boolean;
    /// <summary>Grund der Sperre; '' = frei.</summary>
    Lock: string;
    /// <summary>Lässt sich der Stern gerade umschalten?</summary>
    function CanToggle: Boolean;
  end;

  /// <summary>Setzt und entfernt den Stern; Anbieter mit Stern (YouTrack) setzen es zusätzlich um.</summary>
  IAtlasTrackerStars = interface
    ['{5E8C1D72-0B94-4A36-9F1D-3A7E62C5B8D4}']
    /// <summary>AKey beobachten (AStarred) oder nicht mehr beobachten, höchstens ACall.TimeoutMs; im Hintergrund.
    /// </summary>
    function SetStar(const ACall: TAtlasTrackerCall; const AKey: string; AStarred: Boolean): TAtlasTrackerWriteResult;
  end;

implementation

{ TAtlasTrackerStarState }

function TAtlasTrackerStarState.CanToggle: Boolean;
begin
  Result := Available and not Busy and (Lock = '');
end;

end.
