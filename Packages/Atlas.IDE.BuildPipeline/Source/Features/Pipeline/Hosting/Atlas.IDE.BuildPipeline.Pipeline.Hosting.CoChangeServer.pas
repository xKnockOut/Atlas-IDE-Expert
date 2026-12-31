/// <summary>Abfrage fehlender Begleitänderungen beim Server für die Prüfung vor dem Kompilieren.</summary>
/// <remarks>
/// Abfrage fehlender Begleitänderungen (coChange, #3921) beim Server; entschieden wird in
/// Atlas.IDE.BuildPipeline.Pipeline.Internals.CoChange.
/// - Serverbefehl atlas.server.coChange über die laufende Sitzung. Argument: [{"project": Projektdatei}]. Antwort:
///   {"files": [{"file": geänderte Datei, "diagnostics": [Diagnosen wie bei textDocument/diagnostic]}], "note": Grund,
///   warum nichts geprüft wurde} oder {"error": …}. Verglichen werden die nicht eingecheckten Änderungen der
///   Arbeitskopie, zu der das Projekt gehört.
/// - Ohne Sitzung gibt es keine Abfrage; Atlas startet den Server dafür nicht (#874).</remarks>
unit Atlas.IDE.BuildPipeline.Pipeline.Hosting.CoChangeServer;

interface

uses
  System.JSON,
  Atlas.Plugin.Lsp.Session,
  Atlas.IDE.BuildPipeline.Pipeline.Contract.Gate;

type
  /// <summary>Frage an den Server und seine Antwort als Befunde der Prüfung vor dem Kompilieren.</summary>
  TAtlasIdeCoChangeServer = class
  public const
    cCommand = 'atlas.server.coChange';
  public
    /// <summary>Liest die Antwort: True mit AAnswer, False bei "error", unlesbarer und ohne Antwort (nil: Zeitlimit
    /// oder Server weg, die Sitzung fängt den Fehler). Dann sind Begleitänderungen nicht geprüft, und der Compile läuft
    /// (#493).</summary>
    class function ReadAnswer(const AJson: TJSONValue; out AAnswer: TAtlasGateCoChangeAnswer): Boolean; static;
    /// <summary>Fragt den Server über ASession nach dem Projekt AProjectFile, höchstens ATimeoutMs lang; False ohne
    /// Sitzung, bei Zeitlimit, Fehler oder unlesbarer Antwort.</summary>
    class function Query(const ASession: TLspSession; const AProjectFile: string; ATimeoutMs: Integer;
      out AAnswer: TAtlasGateCoChangeAnswer): Boolean; static;
  end;

implementation

uses
  Atlas.Plugin.Lsp.ProblemJson,
  Atlas.Text.Json,
  Atlas.Plugin.Lsp.Contract;

class function TAtlasIdeCoChangeServer.ReadAnswer(const AJson: TJSONValue;
  out AAnswer: TAtlasGateCoChangeAnswer): Boolean;
var
  mObject, mFile: TJSONObject;
  mProblem: TAtlasProblem;
  mFinding: TAtlasGateFinding;
begin
  AAnswer := Default(TAtlasGateCoChangeAnswer);
  mObject := TJsonRead.AsObject(AJson);
  Result := (mObject <> nil) and (TJsonRead.Text(mObject, 'error') = '');
  if not Result then
  begin
    Exit;
  end;
  AAnswer.Note := TJsonRead.Text(mObject, 'note');
  for mFile in TJsonRead.Objects(mObject, 'files') do
  begin
    mFinding.FileName := TJsonRead.Text(mFile, 'file');
    for mProblem in TAtlasProblemJson.Problems(TJsonRead.Items(mFile, 'diagnostics')) do
    begin
      mFinding.Problem := mProblem;
      AAnswer.Findings := AAnswer.Findings + [mFinding];
    end;
  end;
end;

class function TAtlasIdeCoChangeServer.Query(const ASession: TLspSession; const AProjectFile: string;
  ATimeoutMs: Integer; out AAnswer: TAtlasGateCoChangeAnswer): Boolean;
var
  mArguments: TJSONArray;
  mProject: TJSONObject;
  mJson: TJSONValue;
begin
  AAnswer := Default(TAtlasGateCoChangeAnswer);
  Result := False;
  if ASession = nil then
  begin
    Exit;
  end;
  mProject := TJSONObject.Create;
  TJsonBuild.AddText(mProject, 'project', AProjectFile);
  mArguments := TJSONArray.Create;
  mArguments.Add(mProject);
  // Der Befehl übernimmt die Argumente; die Antwort gehört dem Aufrufer.
  mJson := ASession.ExecuteCommand(cCommand, mArguments, Cardinal(ATimeoutMs));
  try
    Result := ReadAnswer(mJson, AAnswer);
  finally
    mJson.Free;
  end;
end;

end.
