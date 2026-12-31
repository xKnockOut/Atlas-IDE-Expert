/// <summary>Maße, Zeiten und Befehle des Fensters „Atlas Components“ ohne VCL: Aufteilung der Höhe, Abstand der
/// Nachfragen und Text für eine leere Antwort.</summary>
/// <remarks>
/// Fenster „Atlas Components“ (#3618) ohne VCL, was nur Frame und Dienst brauchen: die Aufteilung der Höhe zwischen
/// Liste und Detailbereich, die Namen der Serverbefehle, der Abstand der Nachfragen und der Text für eine leere Antwort
/// (Fehler oder Zeitüberschreitung). Antworten, Argumente und Filter stehen in
/// Atlas.IDE.Build.Components.Providers.View hinter IAtlasComponentsLogic.</remarks>
unit Atlas.IDE.Build.Components.Hosting.View;

interface

uses
  Atlas.IDE.Build.Components.Hosting.Texts;

type
  TAtlasComponentsView = class
  public const
    /// <summary>Höhen in logischen Pixeln: Detailbereich, kleinster Detailbereich und kleinste Liste. Der
    /// Detailbereich gibt zuerst nach.</summary>
    cDetailsHeight = 64;
    cMinDetailsHeight = 60;
    cMinListHeight = 100;
    cComponentsCommand = 'atlas.server.sbomComponents';
    cDetailsCommand = 'atlas.server.sbomDetails';
    cSbomCommand = 'atlas.server.sbom';
    /// <summary>Abstand der Nachfragen, solange der Server die Komponenten im Hintergrund ermittelt.</summary>
    cPollMs = 1500;
    /// <summary>Bleibt die Antwort so lange aus und kommt dann leer, war es eine Zeitüberschreitung (Watchdog des
    /// Servers nach requestTimeoutMs, Vorgabe 10 s, bzw. Grenze der Verbindung), kein Fehler beim Lesen.</summary>
    cTimeoutAfterMs = 9000;
  public
    /// <summary>Text für eine leere Antwort (Fehler oder Zeitlimit) nach AElapsedMs: Timeout ab cTimeoutAfterMs,
    /// sonst Failed.</summary>
    class function FailureText(AElapsedMs: UInt64): TAtlasComponentsTextId; static;
    /// <summary>Höhe des Detailbereichs bei AAvailable Pixeln für Liste und Detailbereich (alles logische Pixel):
    /// cDetailsHeight, bei Platzmangel bis cMinDetailsHeight, wenn die Liste sonst unter cMinListHeight fiele.
    /// </summary>
    class function DetailsHeight(AAvailable: Integer): Integer; static;
  end;

implementation

uses
  System.Math;

{ TAtlasComponentsView }

class function TAtlasComponentsView.FailureText(AElapsedMs: UInt64): TAtlasComponentsTextId;
begin
  Result := TAtlasComponentsTextId.Failed;
  if AElapsedMs >= cTimeoutAfterMs then
  begin
    Result := TAtlasComponentsTextId.Timeout;
  end;
end;

class function TAtlasComponentsView.DetailsHeight(AAvailable: Integer): Integer;
begin
  Result := cDetailsHeight;
  if AAvailable - Result < cMinListHeight then
  begin
    Result := Max(cMinDetailsHeight, AAvailable - cMinListHeight);
  end;
end;

end.
