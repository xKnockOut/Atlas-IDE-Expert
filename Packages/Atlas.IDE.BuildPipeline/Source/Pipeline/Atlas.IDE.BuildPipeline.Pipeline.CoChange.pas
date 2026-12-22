/// <summary>Fehlende Begleitänderungen in der Prüfung vor dem Kompilieren: was als Fehler zählt und was nur gemeldet
/// wird.</summary>
/// <remarks>
/// Fehlende Begleitänderungen (coChange, #3921) in der Prüfung vor dem Kompilieren, ohne VCL und Open Tools API. Die
/// Frage an den Server und die Meldung reicht die Shell herein; hier liegen die Entscheidungen:
/// - Schweregrad Fehler zählt wie jeder Fehler der Prüfung (Atlas.IDE.BuildPipeline.Pipeline.Gate): build.gate = block
///   bricht damit ab. Alles andere (Vorgabe ist Warnung) ist nur offen und hält keinen Build auf.
/// - Offene Begleitänderungen stehen im Meldungsfenster, wenn sie sich seit der letzten Meldung zum Projekt geändert
///   haben, nicht bei jedem Build wieder. Wie viele offen sind, nennt der Schritt jedes Mal.
/// - Warum nichts geprüft wurde (keine Arbeitskopie, Versionsverwaltung fehlt, keine Antwort), steht je Grund einmal
///   je Sitzung da.
/// Nur im Hauptthread.</remarks>
unit Atlas.IDE.BuildPipeline.Pipeline.CoChange;

interface

uses
  System.Generics.Collections,
  Atlas.Plugin.Build.Events,
  Atlas.IDE.BuildPipeline.Pipeline.Contract.Gate;

type
  /// <summary>Fragt den Server nach fehlenden Begleitänderungen zu AProject, höchstens ATimeoutMs lang; False ohne
  /// Antwort.</summary>
  TAtlasGateCoChangeFunc = reference to function(const AProject: TAtlasCompileProject; ATimeoutMs: Integer;
    out AAnswer: TAtlasGateCoChangeAnswer): Boolean;
  /// <summary>Meldet offene Begleitänderungen bzw. den Grund, warum nichts geprüft wurde.</summary>
  TAtlasGateCoChangeReport = reference to procedure(const AProject: TAtlasCompileProject;
    const AAnswer: TAtlasGateCoChangeAnswer);

  /// <summary>Prüfung der Begleitänderungen vor einem Compile; merkt sich je Projekt, was schon gemeldet ist.
  /// </summary>
  TAtlasGateCoChange = class
  private
    /// <summary>Fragt den Server.</summary>
    FQuery: TAtlasGateCoChangeFunc;
    /// <summary>Empfänger der Meldungen.</summary>
    FReport: TAtlasGateCoChangeReport;
    /// <summary>Zuletzt gemeldete Begleitänderungen: Projekt (groß), Schlüssel der Befunde.</summary>
    FReported: TDictionary<string, string>;
    /// <summary>Schon genannte Gründe dieser Sitzung.</summary>
    FReasons: TDictionary<string, Boolean>;
    /// <summary>Offene Befunde melden, wenn sie sich seit der letzten Meldung zu AProject geändert haben.</summary>
    procedure ReportOpen(const AProject: TAtlasCompileProject; const AOpen: TAtlasGateFindings);
    /// <summary>Den Grund aus AAnswer melden, wenn er in dieser Sitzung neu ist.</summary>
    procedure ReportReason(const AProject: TAtlasCompileProject; const AAnswer: TAtlasGateCoChangeAnswer);
  public
    /// <summary>AQuery fragt den Server, AReport bekommt die Meldungen.</summary>
    constructor Create(const AQuery: TAtlasGateCoChangeFunc; const AReport: TAtlasGateCoChangeReport);
    /// <summary>Gibt die gemerkten Meldungen frei.</summary>
    destructor Destroy; override;
    /// <summary>Fragt nach den Begleitänderungen zu AProject und meldet die offenen; liefert die Befunde mit
    /// Schweregrad Fehler, AOpen = Zahl der übrigen. Ohne verbleibende Zeit (ATimeoutMs &lt;= 0) keine Frage.
    /// </summary>
    function Check(const AProject: TAtlasCompileProject; ATimeoutMs: Integer; out AOpen: Integer):
      TAtlasGateFindings;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Lsp.Contract;

/// <summary>Schlüssel der Befunde: Dateien und Meldungen in der Reihenfolge des Servers; '' ohne Befund.</summary>
function KeyOf(const AFindings: TAtlasGateFindings): string;
var
  mFinding: TAtlasGateFinding;
begin
  Result := '';
  for mFinding in AFindings do
  begin
    Result := Result + UpperCase(mFinding.FileName) + '|' + mFinding.Problem.Message + #10;
  end;
end;

{ TAtlasGateCoChange }

constructor TAtlasGateCoChange.Create(const AQuery: TAtlasGateCoChangeFunc; const AReport: TAtlasGateCoChangeReport);
begin
  inherited Create;
  FQuery := AQuery;
  FReport := AReport;
  FReported := TDictionary<string, string>.Create;
  FReasons := TDictionary<string, Boolean>.Create;
end;

destructor TAtlasGateCoChange.Destroy;
begin
  FReasons.Free;
  FReported.Free;
  inherited;
end;

procedure TAtlasGateCoChange.ReportOpen(const AProject: TAtlasCompileProject; const AOpen: TAtlasGateFindings);
var
  mProject, mKey, mLast: string;
  mAnswer: TAtlasGateCoChangeAnswer;
begin
  mProject := UpperCase(AProject.FileName);
  mKey := KeyOf(AOpen);
  if not FReported.TryGetValue(mProject, mLast) then
  begin
    mLast := '';
  end;
  FReported.AddOrSetValue(mProject, mKey);
  if (mKey <> '') and (mKey <> mLast) then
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

function TAtlasGateCoChange.Check(const AProject: TAtlasCompileProject; ATimeoutMs: Integer; out AOpen: Integer):
  TAtlasGateFindings;
var
  mAnswer: TAtlasGateCoChangeAnswer;
  mFinding: TAtlasGateFinding;
  mOpen: TAtlasGateFindings;
begin
  Result := nil;
  AOpen := 0;
  if ATimeoutMs <= 0 then
  begin
    Exit;
  end;
  if not FQuery(AProject, ATimeoutMs, mAnswer) then
  begin
    mAnswer := Default(TAtlasGateCoChangeAnswer);
    mAnswer.Unanswered := True;
    ReportReason(AProject, mAnswer);
    Exit;
  end;
  ReportReason(AProject, mAnswer);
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
  AOpen := Length(mOpen);
  ReportOpen(AProject, mOpen);
end;

end.
