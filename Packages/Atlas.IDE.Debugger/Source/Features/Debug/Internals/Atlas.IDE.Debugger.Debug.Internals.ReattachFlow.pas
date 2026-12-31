/// <summary>Entscheidungen von „Erneut anhängen“ (#2171) außerhalb der Prozesswahl, ohne IDE prüfbar
/// (#1967).</summary>
/// <remarks>Ob die IDE die beginnende Sitzung gestartet hat.
/// Wann nach dem Ende das Warten angeboten wird, ob ein Treffer des Wartens noch zählt, wann ein Wechsel der
/// Projektgruppe das Warten beendet bzw. den Menüeintrag erneuert, welches Programm zuletzt gemerkt ist und welches
/// der Dateidialog vorschlägt. Atlas.IDE.Debugger.Debug.Hosting.Reattach fragt IDE, Windows und Debugger.</remarks>
unit Atlas.IDE.Debugger.Debug.Internals.ReattachFlow;

interface

type
  TAtlasReattachFlow = class
  public const
    /// <summary>So lange nach „Start“ gilt eine beginnende Sitzung noch als von der IDE gestartet.</summary>
    cLaunchMs = 15000;
  public
    /// <summary>Hat die IDE das Programm der jetzt (ANow) beginnenden Sitzung gestartet? ALaunchedAt: letzter Start
    /// (0 = keiner). Ein Start, aus dem keine Sitzung wurde, zählt nach cLaunchMs nicht mehr.</summary>
    class function Launched(ALaunchedAt, ANow: UInt64): Boolean; static;
    /// <summary>Nach dem Ende einer angehängten Sitzung (APath) „Warten auf Neustart“ anbieten?</summary>
    class function OffersWait(const APath: string; AWaiting: Boolean): Boolean; static;
    /// <summary>Zählt ein Treffer aus dem Warten AGeneration noch (kein abgebrochenes oder ersetztes Warten)?</summary>
    class function Counts(AGeneration, ACurrent: Integer; AWaiting: Boolean): Boolean; static;
    /// <summary>Projektgruppe gewechselt oder geschlossen, während auf AWaitGroup gewartet wird?</summary>
    class function GroupLeft(AWaiting: Boolean; const AGroup, AWaitGroup: string): Boolean; static;
    /// <summary>Nennt der Menüeintrag noch das Programm einer anderen Gruppe?</summary>
    class function MenuStale(const AGroup, AMenuGroup: string): Boolean; static;
    /// <summary>Zuletzt gemerktes Programm (erster Eintrag); '' ohne.</summary>
    class function LastOf(const AItems: TArray<string>): string; static;
    /// <summary>Vorschlag im Dateidialog: das zuletzt gemerkte Programm, sonst das Ziel des aktiven Projekts.
    /// </summary>
    class function DefaultExe(const ALast, AProjectTarget: string): string; static;
  end;

implementation

uses
  System.SysUtils;

{ TAtlasReattachFlow }

class function TAtlasReattachFlow.Launched(ALaunchedAt, ANow: UInt64): Boolean;
begin
  Result := (ALaunchedAt > 0) and (ANow - ALaunchedAt <= cLaunchMs);
end;

class function TAtlasReattachFlow.OffersWait(const APath: string; AWaiting: Boolean): Boolean;
begin
  Result := (APath <> '') and not AWaiting;
end;

class function TAtlasReattachFlow.Counts(AGeneration, ACurrent: Integer; AWaiting: Boolean): Boolean;
begin
  Result := (AGeneration = ACurrent) and AWaiting;
end;

class function TAtlasReattachFlow.GroupLeft(AWaiting: Boolean; const AGroup, AWaitGroup: string): Boolean;
begin
  Result := AWaiting and not SameText(AGroup, AWaitGroup);
end;

class function TAtlasReattachFlow.MenuStale(const AGroup, AMenuGroup: string): Boolean;
begin
  Result := not SameText(AGroup, AMenuGroup);
end;

class function TAtlasReattachFlow.LastOf(const AItems: TArray<string>): string;
begin
  Result := '';
  if AItems <> nil then
  begin
    Result := AItems[0];
  end;
end;

class function TAtlasReattachFlow.DefaultExe(const ALast, AProjectTarget: string): string;
begin
  Result := ALast;
  if Result = '' then
  begin
    Result := AProjectTarget;
  end;
end;

end.
