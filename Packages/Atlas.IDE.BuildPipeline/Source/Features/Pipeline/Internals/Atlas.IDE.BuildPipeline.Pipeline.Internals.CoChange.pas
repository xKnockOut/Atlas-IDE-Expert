/// <summary>Fehlende Begleitänderungen in der Prüfung vor dem Kompilieren: was als Fehler zählt und was nur gemeldet
/// wird.</summary>
/// <remarks>
/// Fehlende Begleitänderungen (coChange, #3921) in der Prüfung vor dem Kompilieren, ohne VCL und Open Tools API. Die
/// Frage an den Server und die Meldung reicht die Shell herein; hier liegen die Entscheidungen:
/// - Schweregrad Fehler zählt wie jeder Fehler der Prüfung (Atlas.IDE.BuildPipeline.Pipeline.Internals.Gate):
///   build.gate = block bricht damit ab, und er steht wie jeder Fehler bei jedem Build da. Alles andere (Vorgabe ist
///   Warnung) ist nur offen und hält keinen Build auf.
/// - Offene Begleitänderungen stehen im Meldungsfenster, sobald eine dazukommt, nicht bei jedem Build wieder und beim
///   Erzeugen einer Projektgruppe nicht je Projekt. Wie viele offen sind, nennt der Schritt jedes Mal.
/// - Warum nichts geprüft wurde (keine Arbeitskopie, Versionsverwaltung fehlt, keine Antwort), steht je Grund einmal
///   je Sitzung da; dass nichts geprüft wurde, nennt der Schritt jedes Mal. Ohne Antwort gilt beides nur für Projekte,
///   die in dieser Sitzung zuletzt mit Regeln geantwortet haben (#4320): Die meisten Projekte haben kein coChange.
/// - Zeit (#4320): Die Frage startet git oder svn und bekommt darum ein eigenes Zeitlimit statt nur der Restzeit der
///   Prüfung; hat das Projekt zuletzt ohne Regeln geantwortet, bleibt es bei der Restzeit. Antworten merkt Atlas nicht:
///   Ein veralteter Befund hielte den Build auf oder ließe ihn durch.
/// Nur im Hauptthread.</remarks>
unit Atlas.IDE.BuildPipeline.Pipeline.Internals.CoChange;

interface

uses
  System.Generics.Collections,
  Atlas.Plugin.Build.Events,
  Atlas.IDE.BuildPipeline.Pipeline.Contract.Gate;

type
  /// <summary>Prüfung der Begleitänderungen vor einem Compile; merkt sich, was schon gemeldet ist.</summary>
  TAtlasGateCoChange = class
  private
    /// <summary>Fragt den Server.</summary>
    FQuery: TAtlasGateCoChangeFunc;
    /// <summary>Empfänger der Meldungen.</summary>
    FReport: TAtlasGateCoChangeReport;
    /// <summary>Gemeldete, noch nicht behobene Begleitänderungen aller Projekte (Schlüssel der Befunde).</summary>
    FReported: TDictionary<string, Boolean>;
    /// <summary>Offene Begleitänderungen der letzten Prüfung: Projekt (groß), Schlüssel der Befunde.</summary>
    FOpen: TDictionary<string, TArray<string>>;
    /// <summary>Schon genannte Gründe dieser Sitzung.</summary>
    FReasons: TDictionary<string, Boolean>;
    /// <summary>Hatte das Projekt (groß) bei seiner letzten Antwort Regeln? Fehlt, solange es nie geantwortet hat.
    /// </summary>
    FRules: TDictionary<string, Boolean>;
    /// <summary>Läuft ein Gruppenlauf, und wie viele ms gingen darin schon an die Begleitänderungen (#4320)?</summary>
    FInGroup: Boolean;
    FSpentMs: Int64;
    /// <summary>Hat AProject in dieser Sitzung geantwortet, zuletzt mit Regeln (ARules True) bzw. ohne?</summary>
    function Answered(const AProject: TAtlasCompileProject; ARules: Boolean): Boolean;
    /// <summary>Was AProject zuletzt offen hatte und nicht mehr unter AKeys steht, ist behoben: Taucht es wieder auf,
    /// ist es neu, auch für die anderen Projekte.</summary>
    procedure ForgetResolved(const AProject: string; const AKeys: TArray<string>);
    /// <summary>Offene Befunde melden, wenn einer darunter ist, den noch kein Projekt gemeldet hat.</summary>
    procedure ReportOpen(const AProject: TAtlasCompileProject; const AOpen: TAtlasGateFindings);
    /// <summary>Den Grund aus AAnswer melden, wenn er in dieser Sitzung neu ist.</summary>
    procedure ReportReason(const AProject: TAtlasCompileProject; const AAnswer: TAtlasGateCoChangeAnswer);
  public
    /// <summary>AQuery fragt den Server, AReport bekommt die Meldungen.</summary>
    constructor Create(const AQuery: TAtlasGateCoChangeFunc; const AReport: TAtlasGateCoChangeReport);
    /// <summary>Gibt die gemerkten Meldungen frei.</summary>
    destructor Destroy; override;
    /// <summary>Ein Gruppenlauf beginnt: Seine Projekte teilen sich das eigene Zeitlimit.</summary>
    procedure GroupStarted;
    /// <summary>Der Gruppenlauf ist zu Ende.</summary>
    procedure GroupFinished;
    /// <summary>Was vom eigenen Zeitlimit (cCoChangeTimeoutMs) für diesen Lauf übrig ist, in ms.</summary>
    function OwnMs: Integer;
    /// <summary>AMs Millisekunden gingen an eine Prüfung.</summary>
    procedure Spend(AMs: Int64);
    /// <summary>Fragt nach den Begleitänderungen zu AProject und meldet die offenen; liefert die Befunde mit
    /// Schweregrad Fehler, in AInfo die Zahl der übrigen und ob die Prüfung ausfiel. Gewartet wird bis zum größeren
    /// Wert aus der Restzeit ATimeoutMs und dem eigenen Zeitlimit AOwnMs, bei einem Projekt ohne Regeln nur die
    /// Restzeit; ohne verbleibende Zeit (&lt;= 0) keine Frage.</summary>
    function Check(const AProject: TAtlasCompileProject; ATimeoutMs, AOwnMs: Integer;
      out AInfo: TAtlasGateCoChangeInfo): TAtlasGateFindings;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.Math,
  Atlas.Text.PathKeys,
  Atlas.Plugin.Lsp.Contract,
  Atlas.IDE.BuildPipeline.Pipeline.Internals.Gate;

/// <summary>Schlüssel der Befunde aus Datei (voller Pfad) und Meldung.</summary>
function KeysOf(const AFindings: TAtlasGateFindings): TArray<string>;
var
  mFinding: TAtlasGateFinding;
begin
  Result := nil;
  for mFinding in AFindings do
  begin
    Result := Result + [TPathKeys.KeyOf(mFinding.FileName) + '|' + mFinding.Problem.Message];
  end;
end;

{ TAtlasGateCoChange }

constructor TAtlasGateCoChange.Create(const AQuery: TAtlasGateCoChangeFunc; const AReport: TAtlasGateCoChangeReport);
begin
  inherited Create;
  FQuery := AQuery;
  FReport := AReport;
  FReported := TDictionary<string, Boolean>.Create;
  FOpen := TDictionary<string, TArray<string>>.Create;
  FReasons := TDictionary<string, Boolean>.Create;
  FRules := TDictionary<string, Boolean>.Create;
end;

destructor TAtlasGateCoChange.Destroy;
begin
  FRules.Free;
  FReasons.Free;
  FOpen.Free;
  FReported.Free;
  inherited;
end;

procedure TAtlasGateCoChange.GroupStarted;
begin
  FInGroup := True;
  FSpentMs := 0;
end;

procedure TAtlasGateCoChange.GroupFinished;
begin
  FInGroup := False;
end;

function TAtlasGateCoChange.OwnMs: Integer;
begin
  Result := TAtlasBuildGateCheck.cCoChangeTimeoutMs;
  if FInGroup then
  begin
    Result := Integer(Max(0, Result - FSpentMs));
  end;
end;

procedure TAtlasGateCoChange.Spend(AMs: Int64);
begin
  Inc(FSpentMs, AMs);
end;

function TAtlasGateCoChange.Answered(const AProject: TAtlasCompileProject; ARules: Boolean): Boolean;
var
  mRules: Boolean;
begin
  Result := FRules.TryGetValue(TPathKeys.KeyOf(AProject.FileName), mRules) and (mRules = ARules);
end;

procedure TAtlasGateCoChange.ForgetResolved(const AProject: string; const AKeys: TArray<string>);
var
  mLast: TArray<string>;
  mKey: string;
begin
  if FOpen.TryGetValue(AProject, mLast) then
  begin
    for mKey in mLast do
    begin
      if not MatchStr(mKey, AKeys) then
      begin
        FReported.Remove(mKey);
      end;
    end;
  end;
  FOpen.AddOrSetValue(AProject, AKeys);
end;

procedure TAtlasGateCoChange.ReportOpen(const AProject: TAtlasCompileProject; const AOpen: TAtlasGateFindings);
var
  mKeys: TArray<string>;
  mKey: string;
  mNew: Boolean;
  mAnswer: TAtlasGateCoChangeAnswer;
begin
  mKeys := KeysOf(AOpen);
  ForgetResolved(TPathKeys.KeyOf(AProject.FileName), mKeys);
  mNew := False;
  for mKey in mKeys do
  begin
    if not FReported.ContainsKey(mKey) then
    begin
      FReported.Add(mKey, True);
      mNew := True;
    end;
  end;
  if mNew then
  begin
    mAnswer := Default(TAtlasGateCoChangeAnswer);
    mAnswer.Findings := AOpen;
    FReport(AProject, mAnswer);
  end;
end;

procedure TAtlasGateCoChange.ReportReason(const AProject: TAtlasCompileProject;
  const AAnswer: TAtlasGateCoChangeAnswer);
var
  mAnswer: TAtlasGateCoChangeAnswer;
begin
  if (AAnswer.Unanswered or (AAnswer.Note <> '')) and not FReasons.ContainsKey(AAnswer.Note) then
  begin
    FReasons.Add(AAnswer.Note, True);
    mAnswer := AAnswer;
    mAnswer.Findings := nil;
    FReport(AProject, mAnswer);
  end;
end;

function TAtlasGateCoChange.Check(const AProject: TAtlasCompileProject; ATimeoutMs, AOwnMs: Integer;
  out AInfo: TAtlasGateCoChangeInfo): TAtlasGateFindings;
var
  mTimeoutMs: Integer;
  mAnswer: TAtlasGateCoChangeAnswer;
  mFinding: TAtlasGateFinding;
  mOpen: TAtlasGateFindings;
begin
  Result := nil;
  AInfo := Default(TAtlasGateCoChangeInfo);
  AInfo.Skipped := Answered(AProject, True);
  mTimeoutMs := ATimeoutMs;
  if not Answered(AProject, False) then
  begin
    mTimeoutMs := Max(ATimeoutMs, AOwnMs);
  end;
  if mTimeoutMs <= 0 then
  begin
    Exit;
  end;
  if not FQuery(AProject, mTimeoutMs, mAnswer) then
  begin
    if AInfo.Skipped then
    begin
      mAnswer := Default(TAtlasGateCoChangeAnswer);
      mAnswer.Unanswered := True;
      ReportReason(AProject, mAnswer);
    end;
    Exit;
  end;
  FRules.AddOrSetValue(TPathKeys.KeyOf(AProject.FileName), mAnswer.HasRules);
  ReportReason(AProject, mAnswer);
  AInfo.Skipped := mAnswer.Note <> '';
  mOpen := nil;
  for mFinding in mAnswer.Findings do
  begin
    if mFinding.Problem.Severity = TAtlasProblemSeverity.Error then
    begin
      Result := Result + [mFinding];
    end
    else
    begin
      mOpen := mOpen + [mFinding];
    end;
  end;
  AInfo.Open := Length(mOpen);
  ReportOpen(AProject, mOpen);
end;

end.
