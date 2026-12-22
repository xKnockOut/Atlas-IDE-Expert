/// <summary>Abfrage der Stückliste beim Server für den Release-Build.</summary>
/// <remarks>
/// Abfrage der Stückliste beim Server für den Release-Build (#3617); die Entscheidung über Befunde trifft
/// Atlas.IDE.BuildPipeline.Pipeline.ReleaseGuard (Prüfung sbom).
/// - Serverbefehl atlas.server.sbom über die laufende Sitzung. Argument: [{"project", "config", "platform", "format",
///   "write"}]. Antwort: {"format", "components", "file", "written", "problems": [{"kind", "component", "license",
///   "pattern", "detail", "file", "line"}]} (Lsp.ProjectSbom).
/// - Vor dem Build ohne Schreiben (Zeitlimit cCheckTimeoutMs, der Build wartet nicht länger), nach dem Build mit
///   Schreiben im Hintergrund (Shell.Sbom, Zeitlimit cWriteTimeoutMs).
/// - Ohne Sitzung gibt es keine Abfrage; Atlas startet den Server dafür nicht (#874).</remarks>
unit Atlas.IDE.BuildPipeline.Pipeline.Hosting.Sbom;

interface

uses
  System.SysUtils,
  System.JSON,
  Atlas.Plugin.Lsp.Session,
  Atlas.IDE.BuildPipeline.Pipeline.Contract.ReleaseGuard;

type
  /// <summary>Antwort des Servers auf atlas.server.sbom.</summary>
  TAtlasSbomAnswer = record
    /// <summary>Format mit Version, z. B. „CycloneDX 1.6“.</summary>
    Format: string;
    Components: Integer;
    /// <summary>Zieldatei der Stückliste (neben der exe).</summary>
    FileName: string;
    Written: Boolean;
    Problems: TArray<TAtlasReleaseSbomProblem>;
  end;

  /// <summary>Ziel der Abfrage: Projekt (.dproj), Konfiguration, Plattform und Format (cyclonedx oder spdx).</summary>
  TAtlasSbomTarget = record
    Project: string;
    Configuration: string;
    Platform: string;
    Format: string;
  end;

  TAtlasIdeSbom = class
  public const
    cCommand = 'atlas.server.sbom';
    cCheckTimeoutMs = 5000;
    cWriteTimeoutMs = 60000;
  public
    /// <summary>Argumente des Befehls als JSON-Text; AWrite schreibt die Datei neben die exe.</summary>
    class function ArgumentsJson(const ATarget: TAtlasSbomTarget; AWrite: Boolean): string; static;
    /// <summary>Liest die Antwort: False bei unlesbarer Antwort.</summary>
    class function AnswerOf(const AAnswer: TJSONValue; out AResult: TAtlasSbomAnswer): Boolean; static;
    /// <summary>Wie AnswerOf für den JSON-Text einer asynchronen Antwort.</summary>
    class function AnswerOfText(const AText: string; out AResult: TAtlasSbomAnswer): Boolean; static;
    /// <summary>Art im JSON des Servers; False bei unbekanntem Namen.</summary>
    class function TryKind(const AName: string; out AKind: TAtlasReleaseSbomKind): Boolean; static;
    /// <summary>Fragt ohne Schreiben über ASession; False ohne Sitzung, bei Zeitlimit, Fehler oder unlesbarer
    /// Antwort.</summary>
    class function Check(const ASession: TLspSession; const ATarget: TAtlasSbomTarget;
      out AResult: TAtlasSbomAnswer): Boolean; static;
  end;

implementation

uses
  System.Generics.Collections, // Inline-Funktionen von TJSONObject (H2443)
  Atlas.Text.Json;

const
  cKinds: array[TAtlasReleaseSbomKind] of string = ('versionMissing', 'licenseMissing', 'licenseDenied',
    'licenseReview', 'vulnerability', 'vulnerabilitiesUnchecked');

class function TAtlasIdeSbom.ArgumentsJson(const ATarget: TAtlasSbomTarget; AWrite: Boolean): string;
var
  mArguments: TJSONArray;
  mObject: TJSONObject;
begin
  mObject := TJSONObject.Create;
  TJsonBuild.AddText(mObject, 'project', ATarget.Project);
  TJsonBuild.AddText(mObject, 'config', ATarget.Configuration);
  TJsonBuild.AddText(mObject, 'platform', ATarget.Platform);
  TJsonBuild.AddText(mObject, 'format', ATarget.Format);
  TJsonBuild.AddFlag(mObject, 'write', AWrite);
  mArguments := TJSONArray.Create;
  try
    mArguments.Add(mObject);
    Result := mArguments.ToJSON([]);
  finally
    mArguments.Free;
  end;
end;

class function TAtlasIdeSbom.TryKind(const AName: string; out AKind: TAtlasReleaseSbomKind): Boolean;
var
  mKind: TAtlasReleaseSbomKind;
begin
  AKind := TAtlasReleaseSbomKind.VersionMissing;
  Result := False;
  for mKind := Low(TAtlasReleaseSbomKind) to High(TAtlasReleaseSbomKind) do
  begin
    if SameText(AName, cKinds[mKind]) then
    begin
      AKind := mKind;
      Exit(True);
    end;
  end;
end;

/// <summary>Befund aus dem JSON des Servers; False bei unbekannter Art.</summary>
function ProblemOf(const AItem: TJSONObject; out AProblem: TAtlasReleaseSbomProblem): Boolean;
begin
  AProblem := Default(TAtlasReleaseSbomProblem);
  Result := TAtlasIdeSbom.TryKind(TJsonRead.Text(AItem, 'kind'), AProblem.Kind);
  if Result then
  begin
    AProblem.Component := TJsonRead.Text(AItem, 'component');
    AProblem.License := TJsonRead.Text(AItem, 'license');
    AProblem.Pattern := TJsonRead.Text(AItem, 'pattern');
    AProblem.Detail := TJsonRead.Text(AItem, 'detail');
    AProblem.FileName := TJsonRead.Text(AItem, 'file');
    AProblem.Line := TJsonRead.Int(AItem, 'line');
  end;
end;

class function TAtlasIdeSbom.AnswerOf(const AAnswer: TJSONValue; out AResult: TAtlasSbomAnswer): Boolean;
var
  mObject, mItem: TJSONObject;
  mProblem: TAtlasReleaseSbomProblem;
begin
  AResult := Default(TAtlasSbomAnswer);
  mObject := TJsonRead.AsObject(AAnswer);
  Result := (mObject <> nil) and (TJsonRead.Text(mObject, 'error') = '');
  if not Result then
  begin
    Exit;
  end;
  AResult.Format := TJsonRead.Text(mObject, 'format');
  AResult.Components := TJsonRead.Int(mObject, 'components');
  AResult.FileName := TJsonRead.Text(mObject, 'file');
  AResult.Written := TJsonRead.Flag(mObject, 'written');
  for mItem in TJsonRead.Objects(mObject, 'problems') do
  begin
    if ProblemOf(mItem, mProblem) then
    begin
      AResult.Problems := AResult.Problems + [mProblem];
    end;
  end;
end;

class function TAtlasIdeSbom.AnswerOfText(const AText: string; out AResult: TAtlasSbomAnswer): Boolean;
var
  mValue: TJSONValue;
begin
  AResult := Default(TAtlasSbomAnswer);
  mValue := TJsonRead.Parse(AText);
  try
    Result := (mValue <> nil) and AnswerOf(mValue, AResult);
  finally
    mValue.Free;
  end;
end;

class function TAtlasIdeSbom.Check(const ASession: TLspSession; const ATarget: TAtlasSbomTarget;
  out AResult: TAtlasSbomAnswer): Boolean;
var
  mArguments: TJSONArray;
  mAnswer: TJSONValue;
begin
  AResult := Default(TAtlasSbomAnswer);
  Result := False;
  if ASession = nil then
  begin
    Exit;
  end;
  mArguments := TJsonRead.ParseArray(ArgumentsJson(ATarget, False));
  try
    // Der Befehl übernimmt die Argumente; die Antwort gehört dem Aufrufer.
    mAnswer := ASession.ExecuteCommand(cCommand, mArguments, cCheckTimeoutMs);
    try
      Result := AnswerOf(mAnswer, AResult);
    finally
      mAnswer.Free;
    end;
  except
    // Zeitlimit oder Server weg: keine Prüfung, der Build läuft (#493).
    on E: ELspClientError do
      Result := False;
  end;
end;

end.
