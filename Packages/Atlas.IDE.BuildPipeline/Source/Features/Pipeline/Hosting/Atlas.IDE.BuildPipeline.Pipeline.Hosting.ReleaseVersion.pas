/// <summary>Abfrage der Versionsquelle des Release-Wächters in der IDE (Konstante beim Server oder Tag).</summary>
/// <remarks>
/// Abfrage der Versionsquelle des Release-Wächters in der IDE (#2642); die Entscheidung trifft
/// Atlas.IDE.BuildPipeline.Pipeline.Providers.ReleaseVersion.
/// - Konstante: Serverbefehl atlas.server.constantValue über die laufende Sitzung (Argument: der Pfad der Konstanten,
///   Antwort found/value/error). Ohne Sitzung gibt es keine Abfrage; Atlas startet den Server dafür nicht. Zeitlimit
///   cConstantTimeoutMs, danach gilt die Version als nicht bestimmbar (der Build wartet nicht länger).
/// - Texte: Herkunft der Version („Konstante X“, „Tag v1.2“) und der Grund, wenn sie sich nicht bestimmen lässt. Der
///   Tag kommt nicht von hier, sondern aus dem Stand der Versionsverwaltung in der Projekt-Zusammenfassung.</remarks>
unit Atlas.IDE.BuildPipeline.Pipeline.Hosting.ReleaseVersion;

interface

uses
  System.SysUtils,
  System.JSON,
  Atlas.Plugin.Lsp.Session,
  Atlas.IDE.BuildPipeline.Pipeline.Contract.ReleaseGuard;

type
  TAtlasIdeReleaseVersion = class
  public const
    cConstantCommand = 'atlas.server.constantValue';
    cConstantTimeoutMs = 3000;
  public
    /// <summary>Liest die Antwort des Servers: True mit AValue bei found, sonst AError (auch bei unlesbarer
    /// Antwort).</summary>
    class function ConstantOfAnswer(const AAnswer: TJSONValue; out AValue, AError: string): Boolean; static;
    /// <summary>Abfrage der Konstanten über ASession; nil ohne Sitzung (dann ServerMissing).</summary>
    class function ConstantLookup(const ASession: TLspSession): TAtlasVersionConstantFunc; static;
    /// <summary>Herkunft der Version in der Meldung: „Konstante X“ bzw. „Tag v1.2“.</summary>
    class function OriginText(const AVersion: TAtlasResolvedVersion): string; static;
    /// <summary>Grund, warum die Version nicht bestimmbar ist; '' ohne Problem.</summary>
    class function ProblemText(const AVersion: TAtlasResolvedVersion): string; static;
  end;

implementation

uses
  System.Generics.Collections, // Inline-Funktionen von TJSONObject (H2443)
  Atlas.Text.Json,
  Atlas.IDE.BuildPipeline.Pipeline.Hosting.Texts;

class function TAtlasIdeReleaseVersion.ConstantOfAnswer(const AAnswer: TJSONValue; out AValue,
  AError: string): Boolean;
var
  mObject: TJSONObject;
  mFound: Boolean;
begin
  AValue := '';
  AError := '';
  Result := False;
  mObject := TJsonRead.AsObject(AAnswer);
  if (mObject = nil) or not mObject.TryGetValue<Boolean>('found', mFound) then
  begin
    Exit;
  end;
  if mFound then
  begin
    AValue := TJsonRead.Text(mObject, 'value');
    Result := AValue <> '';
  end
  else
  begin
    AError := TJsonRead.Text(mObject, 'error');
  end;
end;

class function TAtlasIdeReleaseVersion.ConstantLookup(const ASession: TLspSession): TAtlasVersionConstantFunc;
var
  mSession: TLspSession;
begin
  Result := nil;
  if ASession = nil then
  begin
    Exit;
  end;
  mSession := ASession;
  Result :=
    function(const APath: string; out AValue, AError: string): Boolean
    var
      mArguments: TJSONArray;
      mAnswer: TJSONValue;
    begin
      AValue := '';
      AError := '';
      Result := False;
      mArguments := TJSONArray.Create;
      mArguments.Add(APath);
      try
        // Der Befehl übernimmt die Argumente; die Antwort gehört dem Aufrufer.
        mAnswer := mSession.ExecuteCommand(cConstantCommand, mArguments, cConstantTimeoutMs);
        try
          Result := ConstantOfAnswer(mAnswer, AValue, AError);
        finally
          mAnswer.Free;
        end;
      except
        // Zeitlimit oder Server weg: die Version gilt als nicht bestimmbar, der Build läuft (#493).
        on E: ELspClientError do
          AError := E.Message;
      end;
    end;
end;

class function TAtlasIdeReleaseVersion.OriginText(const AVersion: TAtlasResolvedVersion): string;
begin
  if AVersion.IsTag then
  begin
    Result := TAtlasBuildPipelineTexts.Fmt(TAtlasBuildPipelineTextId.ReleaseOriginTag, [AVersion.Name]);
  end
  else
  begin
    Result := TAtlasBuildPipelineTexts.Fmt(TAtlasBuildPipelineTextId.ReleaseOriginConstant, [AVersion.Name]);
  end;
end;

/// <summary>Text des Servers; ohne Text (Zeitlimit, Verbindung weg) „keine Antwort“.</summary>
function ServerReason(const AText: string): string;
begin
  Result := AText;
  if Result = '' then
  begin
    Result := TAtlasBuildPipelineTexts.Text(TAtlasBuildPipelineTextId.ReleaseVersionNoServer);
  end;
end;

class function TAtlasIdeReleaseVersion.ProblemText(const AVersion: TAtlasResolvedVersion): string;
begin
  case AVersion.Problem of
    TAtlasVersionProblem.ServerMissing:
      Result := TAtlasBuildPipelineTexts.Text(TAtlasBuildPipelineTextId.ReleaseVersionNoServer);
    TAtlasVersionProblem.ConstantFailed:
      Result := ServerReason(AVersion.Detail);
    TAtlasVersionProblem.NoTag:
      Result := TAtlasBuildPipelineTexts.Text(TAtlasBuildPipelineTextId.ReleaseVersionNoTag);
    TAtlasVersionProblem.NoNumber:
      Result := TAtlasBuildPipelineTexts.Fmt(TAtlasBuildPipelineTextId.ReleaseVersionNoNumber, [AVersion.Detail]);
  else
    Result := '';
  end;
end;

end.
