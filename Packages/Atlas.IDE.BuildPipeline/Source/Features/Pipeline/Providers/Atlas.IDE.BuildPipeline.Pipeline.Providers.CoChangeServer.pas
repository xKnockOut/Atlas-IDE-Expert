/// <summary>Abfrage fehlender Begleitänderungen beim Server für die Prüfung vor dem Kompilieren.</summary>
/// <remarks>
/// Abfrage fehlender Begleitänderungen (coChange, #3921) beim Server; entschieden wird in
/// Atlas.IDE.BuildPipeline.Pipeline.Internals.CoChange.
/// - Serverbefehl atlas.server.coChange über die laufende Sitzung. Argument: [{"project": Projektdatei, "unsaved":
///   [im Editor geänderte, nicht gespeicherte Dateien]}] („unsaved“ nur mit solchen Dateien; ein älterer Server
///   übergeht es). Antwort: {"files": [{"file": geänderte Datei, "diagnostics": [Diagnosen wie bei
///   textDocument/diagnostic]}], "rules": true mit Regeln, "note": Grund, warum nichts geprüft wurde} oder
///   {"error": …}. Verglichen werden die nicht eingecheckten Änderungen der Arbeitskopie, zu der das Projekt gehört,
///   und die ungespeicherten Dateien.
/// - Ohne Sitzung gibt es keine Abfrage; Atlas startet den Server dafür nicht (#874).</remarks>
unit Atlas.IDE.BuildPipeline.Pipeline.Providers.CoChangeServer;

interface

uses
  System.SysUtils,
  System.JSON,
  Atlas.Plugin.Lsp.Session,
  Atlas.IDE.BuildPipeline.Pipeline.Contract.Gate;

type
  /// <summary>Frage an den Server und seine Antwort als Befunde der Prüfung vor dem Kompilieren.</summary>
  TAtlasCoChangeServer = class(TInterfacedObject, IAtlasCoChangeServer)
  public const
    cCommand = 'atlas.server.coChange';
  private
    FSession: TFunc<TLspSession>;
  public
    /// <summary>ASession liefert die laufende Sitzung oder nil; gefragt wird sie bei jeder Abfrage neu.</summary>
    constructor Create(const ASession: TFunc<TLspSession>);
    /// <summary>Liest die Antwort: True mit AAnswer, False bei "error", unlesbarer und ohne Antwort (nil: Zeitlimit
    /// oder Server weg, die Sitzung fängt den Fehler). Dann sind Begleitänderungen nicht geprüft, und der Compile läuft
    /// (#493).</summary>
    class function ReadAnswer(const AJson: TJSONValue; out AAnswer: TAtlasGateCoChangeAnswer): Boolean; static;
    /// <inheritdoc/>
    function Query(const AProjectFile: string; const AUnsaved: TArray<string>; ATimeoutMs: Integer;
      out AAnswer: TAtlasGateCoChangeAnswer): Boolean;
  end;

implementation

uses
  System.Generics.Collections, // Inline-Funktionen von TJSONObject (H2443)
  Atlas.Plugin.Lsp.ProblemJson,
  Atlas.Text.Json,
  Atlas.Plugin.Lsp.Contract;

constructor TAtlasCoChangeServer.Create(const ASession: TFunc<TLspSession>);
begin
  inherited Create;
  FSession := ASession;
end;

class function TAtlasCoChangeServer.ReadAnswer(const AJson: TJSONValue;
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
  // Grund und Befunde gibt es nur mit Regeln, auch bei einem Server ohne das Kennzeichen.
  AAnswer.HasRules := TJsonRead.Flag(mObject, 'rules') or (AAnswer.Note <> '') or (Length(AAnswer.Findings) > 0);
end;

function TAtlasCoChangeServer.Query(const AProjectFile: string; const AUnsaved: TArray<string>;
  ATimeoutMs: Integer; out AAnswer: TAtlasGateCoChangeAnswer): Boolean;
var
  mSession: TLspSession;
  mArguments: TJSONArray;
  mProject: TJSONObject;
  mJson: TJSONValue;
begin
  AAnswer := Default(TAtlasGateCoChangeAnswer);
  Result := False;
  mSession := FSession();
  if mSession = nil then
  begin
    Exit;
  end;
  mProject := TJSONObject.Create;
  TJsonBuild.AddText(mProject, 'project', AProjectFile);
  if Length(AUnsaved) > 0 then
  begin
    mProject.AddPair('unsaved', TJsonBuild.Strings(AUnsaved));
  end;
  mArguments := TJSONArray.Create;
  mArguments.Add(mProject);
  // Der Befehl übernimmt die Argumente; die Antwort gehört dem Aufrufer.
  mJson := mSession.ExecuteCommand(cCommand, mArguments, Cardinal(ATimeoutMs));
  try
    Result := ReadAnswer(mJson, AAnswer);
  finally
    mJson.Free;
  end;
end;

end.
