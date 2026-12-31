/// <summary>Abfrage der Stückliste beim Server für den Release-Build.</summary>
/// <remarks>
/// Abfrage der Stückliste beim Server für den Release-Build (#3617); die Entscheidung über Befunde trifft
/// Atlas.IDE.BuildPipeline.Pipeline.Internals.ReleaseGuard (Prüfung sbom).
/// - Serverbefehl atlas.server.sbom über die laufende Sitzung. Argument: [{"project", "config", "platform", "format",
///   "write"}]. Antwort: {"format", "components", "file", "written", "problems": [{"kind", "component", "license",
///   "pattern", "detail", "file", "line"}]} (Lsp.Internals.ProjectSbom).
/// - Vor dem Build ohne Schreiben (Zeitlimit cCheckTimeoutMs, der Build wartet nicht länger), nach dem Build mit
///   Schreiben im Hintergrund (Shell.Sbom, Zeitlimit cWriteTimeoutMs).
/// - Ohne Sitzung gibt es keine Abfrage; Atlas startet den Server dafür nicht (#874).</remarks>
unit Atlas.IDE.BuildPipeline.Pipeline.Providers.Sbom;

interface

uses
  System.SysUtils,
  System.JSON,
  Atlas.Plugin.Lsp.Session,
  Atlas.IDE.BuildPipeline.Pipeline.Contract.ReleaseGuard,
  Atlas.IDE.BuildPipeline.Pipeline.Contract.Sbom;

type
  /// <summary>Frage nach der Stückliste an den Server und seine Antwort.</summary>
  TAtlasSbomServer = class(TInterfacedObject, IAtlasSbomServer)
  public const
    cCommand = 'atlas.server.sbom';
    cCheckTimeoutMs = 5000;
    cWriteTimeoutMs = 60000;
  private
    FSession: TFunc<TLspSession>;
  public
    /// <summary>ASession liefert die laufende Sitzung oder nil; gefragt wird sie bei jeder Abfrage neu.</summary>
    constructor Create(const ASession: TFunc<TLspSession>);
    /// <inheritdoc/>
    function ArgumentsJson(const ATarget: TAtlasSbomTarget; AWrite: Boolean): string;
    /// <summary>Liest die Antwort: False bei unlesbarer Antwort.</summary>
    class function AnswerOf(const AAnswer: TJSONValue; out AResult: TAtlasSbomAnswer): Boolean; static;
    /// <inheritdoc/>
    function AnswerOfText(const AText: string; out AResult: TAtlasSbomAnswer): Boolean;
    /// <summary>Art im JSON des Servers; False bei unbekanntem Namen.</summary>
    class function TryKind(const AName: string; out AKind: TAtlasReleaseSbomKind): Boolean; static;
    /// <summary>Fragt ohne Schreiben über die laufende Sitzung; False ohne Sitzung, bei Zeitlimit, Fehler oder
    /// unlesbarer Antwort.</summary>
    function Check(const ATarget: TAtlasSbomTarget; out AResult: TAtlasSbomAnswer): Boolean;
    /// <inheritdoc/>
    function Problems(const ATarget: TAtlasSbomTarget): TArray<TAtlasReleaseSbomProblem>;
  end;

implementation

uses
  System.Generics.Collections, // Inline-Funktionen von TJSONObject (H2443)
  Atlas.Text.Json;

const
  /// <summary>Namen im JSON des Servers; '' = die Art trägt nur das Plugin ein.</summary>
  cKinds: array[TAtlasReleaseSbomKind] of string = ('versionMissing', 'licenseMissing', 'licenseDenied',
    'licenseReview', 'vulnerability', 'vulnerabilitiesUnchecked', '');

constructor TAtlasSbomServer.Create(const ASession: TFunc<TLspSession>);
begin
  inherited Create;
  FSession := ASession;
end;

function TAtlasSbomServer.ArgumentsJson(const ATarget: TAtlasSbomTarget; AWrite: Boolean): string;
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

class function TAtlasSbomServer.TryKind(const AName: string; out AKind: TAtlasReleaseSbomKind): Boolean;
var
  mKind: TAtlasReleaseSbomKind;
begin
  AKind := TAtlasReleaseSbomKind.VersionMissing;
  Result := False;
  if AName = '' then
  begin
    Exit;
  end;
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
  Result := TAtlasSbomServer.TryKind(TJsonRead.Text(AItem, 'kind'), AProblem.Kind);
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

class function TAtlasSbomServer.AnswerOf(const AAnswer: TJSONValue; out AResult: TAtlasSbomAnswer): Boolean;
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

function TAtlasSbomServer.AnswerOfText(const AText: string; out AResult: TAtlasSbomAnswer): Boolean;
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

function TAtlasSbomServer.Check(const ATarget: TAtlasSbomTarget; out AResult: TAtlasSbomAnswer): Boolean;
var
  mSession: TLspSession;
  mArguments: TJSONArray;
  mAnswer: TJSONValue;
begin
  AResult := Default(TAtlasSbomAnswer);
  Result := False;
  mSession := FSession();
  if mSession = nil then
  begin
    Exit;
  end;
  mArguments := TJsonRead.ParseArray(ArgumentsJson(ATarget, False));
  // Der Befehl übernimmt die Argumente; die Antwort gehört dem Aufrufer und ist nil, wenn das Zeitlimit abläuft oder
  // der Server weg ist (#493).
  mAnswer := mSession.ExecuteCommand(cCommand, mArguments, cCheckTimeoutMs);
  try
    Result := AnswerOf(mAnswer, AResult);
  finally
    mAnswer.Free;
  end;
end;

function TAtlasSbomServer.Problems(const ATarget: TAtlasSbomTarget): TArray<TAtlasReleaseSbomProblem>;
var
  mAnswer: TAtlasSbomAnswer;
begin
  if Check(ATarget, mAnswer) then
  begin
    Result := mAnswer.Problems;
  end
  else
  begin
    Result := nil;
    SetLength(Result, 1);
    Result[0] := Default(TAtlasReleaseSbomProblem);
    Result[0].Kind := TAtlasReleaseSbomKind.NotChecked;
  end;
end;

end.
