/// <summary>Projektaufgaben vor dem Build ohne Open Tools API: entscheidet je Compile, was geschieht.</summary>
/// <remarks>
/// Projektaufgaben vor dem Build (#900, tasks.beforeBuild), ohne Open Tools
/// API: entscheidet je Compile, was geschieht. Die Läufe startet
/// Atlas.IDE.Build.Tasks.Internals.RunFlow, den Neubau stößt
/// Atlas.IDE.Build.Tasks.Providers.Runner an.
/// - Nur Make, Build und Check des Benutzers (RequestedBy '', kein
///   Hintergrund); Builds für KI-Assistenten, Tests und Atlas-Prüfungen laufen
///   ohne Aufgaben.
/// - Nur warn-Aufgaben: StartWarn, der Build läuft gleich weiter.
/// - Mit einer block-Aufgabe: StartAndCancel. Der Build wird abgebrochen,
///   weil die IDE sonst bis zum Ende der Skripte stünde; die Aufgaben laufen
///   im Hintergrund. Bestehen sie (Finish mit APassed), gilt für dieses
///   Projekt ein Freischein für PassMs: Der erneute Build (von Atlas über den
///   Build-Läufer oder vom Benutzer) läuft ohne zweiten Lauf durch.
/// - Laufen die Aufgaben noch, bricht ein weiterer Build mit block ab (Busy);
///   mit nur warn läuft er ohne zweiten Lauf.
/// - Der Build mit Freischein meldet Passed (er läuft ohne zweiten Lauf durch); für die Schrittübersicht (#2302).
/// </remarks>
unit Atlas.IDE.Build.Tasks.Internals.PreBuild;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Build.Events;

type
{$SCOPEDENUMS ON}
  TAtlasTaskPreBuildAction = (None, StartWarn, StartAndCancel, Busy, Passed);
{$SCOPEDENUMS OFF}

  TAtlasTaskPreBuild = class
  public const
    cPassMs = 60000;
  private
    FRunning: Boolean;
    FBlocking: Boolean;
    FProject: TAtlasCompileProject;
    FPassFile: string;
    FPassUntil: Int64;
  public
    /// <summary>Was vor dem Compile von AProject geschieht; AHasBlock/AHasWarn: es gibt check-Aufgaben mit block
    /// bzw. warn. Ein gültiger Freischein wird dabei verbraucht (Passed). Bei StartWarn und StartAndCancel gilt der
    /// Lauf als begonnen.</summary>
    function Decide(const AProject: TAtlasCompileProject; AHasBlock, AHasWarn: Boolean; ANowMs: Int64):
      TAtlasTaskPreBuildAction;
    /// <summary>Ende des Laufs; True = neu bauen (block-Lauf bestanden, Freischein gesetzt).</summary>
    function Finish(APassed: Boolean; ANowMs: Int64): Boolean;
    /// <summary>Lauf aufgegeben (Abbruch, Entladen): kein Neubau, kein Freischein.</summary>
    procedure Abandon;
    /// <summary>Gilt der Compile AProject für die Aufgaben vor dem Build (Make, Build oder Check des Benutzers, nicht
    /// im Hintergrund)?</summary>
    class function Applies(const AProject: TAtlasCompileProject): Boolean; static;
    /// <summary>Laufen die Aufgaben vor dem Build?</summary>
    property Running: Boolean read FRunning;
    /// <summary>Hält eine der Aufgaben den Build auf (blockieren statt warnen)?</summary>
    property Blocking: Boolean read FBlocking;
    /// <summary>Projekt des laufenden bzw. letzten Laufs.</summary>
    property Project: TAtlasCompileProject read FProject;
  end;

implementation

uses
  Atlas.Text.PathKeys;

{ TAtlasTaskPreBuild }

function TAtlasTaskPreBuild.Decide(const AProject: TAtlasCompileProject; AHasBlock, AHasWarn: Boolean;
  ANowMs: Int64): TAtlasTaskPreBuildAction;
begin
  Result := TAtlasTaskPreBuildAction.None;
  if not Applies(AProject) or not (AHasBlock or AHasWarn) then
  begin
    Exit;
  end;
  if FRunning then
  begin
    if AHasBlock then
    begin
      Result := TAtlasTaskPreBuildAction.Busy;
    end;
    Exit;
  end;
  if AHasBlock and TPathKeys.Same(FPassFile, AProject.FileName) and (ANowMs <= FPassUntil) then
  begin
    // Bestanden: Dieser Build läuft durch; die warn-Aufgaben liefen im selben Lauf.
    FPassFile := '';
    Result := TAtlasTaskPreBuildAction.Passed;
    Exit;
  end;
  FRunning := True;
  FBlocking := AHasBlock;
  FProject := AProject;
  if AHasBlock then
  begin
    Result := TAtlasTaskPreBuildAction.StartAndCancel;
  end
  else
  begin
    Result := TAtlasTaskPreBuildAction.StartWarn;
  end;
end;

function TAtlasTaskPreBuild.Finish(APassed: Boolean; ANowMs: Int64): Boolean;
begin
  Result := FRunning and FBlocking and APassed;
  FRunning := False;
  if Result then
  begin
    FPassFile := FProject.FileName;
    FPassUntil := ANowMs + cPassMs;
  end;
  FBlocking := False;
end;

procedure TAtlasTaskPreBuild.Abandon;
begin
  FRunning := False;
  FBlocking := False;
end;

class function TAtlasTaskPreBuild.Applies(const AProject: TAtlasCompileProject): Boolean;
begin
  Result := not AProject.Background and (AProject.RequestedBy = '') and (AProject.FileName <> '') and
    (AProject.Kind in [TAtlasCompileKind.Make, TAtlasCompileKind.Build, TAtlasCompileKind.Check]);
end;

end.
