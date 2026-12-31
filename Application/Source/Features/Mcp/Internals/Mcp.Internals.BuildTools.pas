/// <summary>Letzter Build aus der IDE für KI-Assistenten.</summary>
/// <remarks>
/// Letzter Build aus der IDE für KI-Assistenten (MCP) (#556). Der LSP-Server bekommt
/// die Build-Ergebnisse vom IDE-Plugin (TIdeBuildTracker, #527/#528) und legt sie
/// als JSON-Datei im Atlas-Cache ab (TIndexCacheDirectory.BuildFileFor); der
/// MCP-Prozess liest sie für das Werkzeug get_last_build. Nur lesend; Meldungen
/// zu Dateien außerhalb des Arbeitsordners bleiben weg (#99), gezählt. Meldungen, zu denen Atlas eine Erklärung
/// kennt, tragen "explain": "explain_compiler_message" (#2621). Der Ablauf des Builds steht als "steps" im Ergebnis
/// (#2302): eine Zeile je Teilnehmer vor dem Compile und der Compile; hat einer abgebrochen, ist das Ergebnis
/// "cancelled" mit "reason", damit ein KI-Assistent sieht, warum kein Build lief.</remarks>
unit Mcp.Internals.BuildTools;

interface

uses
  System.SysUtils,
  System.JSON,
  Atlas.Common.Compiler.Contract.IdeBuild;

type
  TMcpBuildTools = class
  public
    /// <summary>Dateiinhalt für den Austausch zwischen LSP- und MCP-Prozess.</summary>
    class function ToFileText(const ABuild: TIdeBuild): string; static;
    /// <summary>Liest ToFileText; False bei kaputtem Inhalt.</summary>
    class function FromFileText(const AText: string; out ABuild: TIdeBuild): Boolean; static;
    /// <summary>Letzter Build aus der IDE zum Arbeitsordner ARoot; False, wenn keiner bekannt ist.</summary>
    class function LastBuild(const ARoot: string; out ABuild: TIdeBuild): Boolean; static;
    /// <summary>Ergebnis von get_last_build als JSON-Text; AProject filtert (Dateiname oder Pfad, '' = alle),
    /// ARoot begrenzt die Meldungen auf den Arbeitsordner.</summary>
    class function Report(const ABuild: TIdeBuild; const ARoot, AProject: string): string; static;
    /// <summary>Antwort, wenn noch kein Build aus der IDE bekannt ist.</summary>
    class function NoBuild(const ARoot: string): string; static;
  end;

implementation

uses
  Atlas.Text.PathKeys,
  Atlas.Common.Compiler.Contract,
  System.Generics.Collections,
  System.DateUtils,
  System.IOUtils,
  System.StrUtils,
  Mcp.Internals.Paths,
  Mcp.Internals.CompilerMessageTools,
  Atlas.Common.Index.CacheDirectory,
  Atlas.Common.Localization.Texts,
  Atlas.Text.Timestamps,
  Atlas.Common.Compiler.IdeBuild;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Unit in beiden Sprachen (#1458).</summary>
  TBuildToolsText = (NoBuildFromTheIDE, TheLastBuildConcernedNot);

const
  cTexts: array[TBuildToolsText] of TAtlasText = (
    (De: 'Noch kein Build aus der IDE für %s bekannt. Das IDE-Plugin meldet Builds, sobald Atlas in der IDE läuft ' +
      'und dort compiliert wurde.';
     En: 'No build from the IDE known yet for %s. The IDE plugin reports builds as soon as Atlas runs in the IDE and ' +
      'compiled there.'),
    (De: 'Der letzte Build betraf %s, nicht %s.'; En: 'The last build concerned %s, not %s.'));

{$SCOPEDENUMS OFF}

const
  cExplainTool = 'explain_compiler_message';

/// <summary>result von get_last_build: success, failed oder cancelled (kein Compile, weil ein Teilnehmer
/// abbrach).</summary>
function ResultText(const ABuild: TIdeBuild): string;
begin
  if ABuild.Cancelled then
  begin
    Exit('cancelled');
  end;
  Result := IfThen(ABuild.Success, 'success', 'failed');
end;

function SeverityText(ASeverity: TCompilerSeverity): string;
const
  cTexts: array[TCompilerSeverity] of string = ('hint', 'warning', 'error', 'fatal');
begin
  Result := cTexts[ASeverity];
end;

function SeverityOf(const AText: string): TCompilerSeverity;
var
  mSeverity: TCompilerSeverity;
begin
  for mSeverity := Low(TCompilerSeverity) to High(TCompilerSeverity) do
  begin
    if SameText(SeverityText(mSeverity), AText) then
    begin
      Exit(mSeverity);
    end;
  end;
  Result := TCompilerSeverity.Hint;
end;

/// <summary>Schritte als JSON; Fundstellen außerhalb des Arbeitsordners ARoot entfallen, der Schritt bleibt.</summary>
function StepsToJson(const ASteps: TArray<TIdeBuildStep>; const ARoot: string): TJSONArray;
var
  mStep: TIdeBuildStep;
  mItem: TJSONObject;
begin
  Result := TJSONArray.Create;
  for mStep in ASteps do
  begin
    mItem := TJSONObject.Create;
    mItem.AddPair('id', mStep.Id);
    mItem.AddPair('name', mStep.Name);
    mItem.AddPair('result', mStep.Result);
    mItem.AddPair('text', mStep.Text);
    if mStep.Detail <> '' then
    begin
      mItem.AddPair('detail', mStep.Detail);
    end;
    if mStep.DurationMs >= 0 then
    begin
      mItem.AddPair('durationMs', TJSONNumber.Create(mStep.DurationMs));
    end;
    if (mStep.FileName <> '') and ((ARoot = '') or TMcpPathGuard.Contains(ARoot, mStep.FileName)) then
    begin
      mItem.AddPair('file', mStep.FileName);
      mItem.AddPair('line', TJSONNumber.Create(mStep.Line));
      mItem.AddPair('column', TJSONNumber.Create(mStep.Column));
    end;
    Result.AddElement(mItem);
  end;
end;

function MessagesToJson(const AMessages: TArray<TCompilerMessage>; const ARoot: string; AExplain: Boolean;
  out AOmitted: Integer): TJSONArray;
var
  mMessage: TCompilerMessage;
  mItem: TJSONObject;
begin
  Result := TJSONArray.Create;
  AOmitted := 0;
  for mMessage in AMessages do
  begin
    // Meldungen ohne Datei (Linker, Projekt) bleiben.
    if (ARoot <> '') and (mMessage.FileName <> '') and not TMcpPathGuard.Contains(ARoot, mMessage.FileName) then
    begin
      Inc(AOmitted);
      Continue;
    end;
    mItem := TJSONObject.Create;
    mItem.AddPair('file', mMessage.FileName);
    // Für Menschen und Werkzeuge 1-basiert wie in der IDE; 0 = ohne.
    mItem.AddPair('line', TJSONNumber.Create(mMessage.Line + 1));
    mItem.AddPair('column', TJSONNumber.Create(mMessage.Column + 1));
    mItem.AddPair('severity', SeverityText(mMessage.Severity));
    mItem.AddPair('code', mMessage.Code);
    mItem.AddPair('text', mMessage.Text);
    // Hinweis für KI-Assistenten (#2621): Zu dieser Nummer kennt Atlas eine Erklärung.
    if AExplain and TMcpCompilerMessageTools.Explains(mMessage.Code) then
    begin
      mItem.AddPair('explain', cExplainTool);
    end;
    Result.AddElement(mItem);
  end;
end;

{ TMcpBuildTools }

class function TMcpBuildTools.ToFileText(const ABuild: TIdeBuild): string;
var
  mRoot: TJSONObject;
  mOmitted: Integer;
begin
  mRoot := TJSONObject.Create;
  try
    mRoot.AddPair('project', ABuild.Project);
    mRoot.AddPair('kind', ABuild.Kind);
    mRoot.AddPair('configuration', ABuild.Configuration);
    mRoot.AddPair('platform', ABuild.Platform);
    mRoot.AddPair('success', TJSONBool.Create(ABuild.Success));
    mRoot.AddPair('durationMs', TJSONNumber.Create(ABuild.DurationMs));
    mRoot.AddPair('finishedAt', DateToISO8601(ABuild.FinishedAt, False));
    mRoot.AddPair('messages', MessagesToJson(ABuild.Messages, '', False, mOmitted));
    if ABuild.RequestedBy <> '' then
    begin
      mRoot.AddPair('requestedBy', ABuild.RequestedBy);
    end;
    if ABuild.Cancelled then
    begin
      mRoot.AddPair('cancelled', TJSONBool.Create(True));
      mRoot.AddPair('reason', ABuild.Reason);
    end;
    if Length(ABuild.Steps) > 0 then
    begin
      mRoot.AddPair('steps', StepsToJson(ABuild.Steps, ''));
    end;
    Result := mRoot.ToJSON;
  finally
    mRoot.Free;
  end;
end;

class function TMcpBuildTools.LastBuild(const ARoot: string; out ABuild: TIdeBuild): Boolean;
var
  mFileName: string;
begin
  ABuild := Default(TIdeBuild);
  mFileName := TIndexCacheDirectory.BuildFileFor(TIndexCacheDirectory.DefaultRoot, ARoot);
  Result := FileExists(mFileName) and FromFileText(TFile.ReadAllText(mFileName, TEncoding.UTF8), ABuild);
end;

class function TMcpBuildTools.FromFileText(const AText: string; out ABuild: TIdeBuild): Boolean;
var
  mValue, mItem: TJSONValue;
  mRoot: TJSONObject;
  mMessage: TCompilerMessage;
  mItems: TJSONArray;
begin
  ABuild := Default(TIdeBuild);
  mValue := TJSONObject.ParseJSONValue(AText);
  try
    Result := mValue is TJSONObject;
    if not Result then
    begin
      Exit;
    end;
    mRoot := TJSONObject(mValue);
    ABuild.Known := True;
    ABuild.Project := mRoot.GetValue<string>('project', '');
    ABuild.Kind := mRoot.GetValue<string>('kind', '');
    ABuild.Configuration := mRoot.GetValue<string>('configuration', '');
    ABuild.Platform := mRoot.GetValue<string>('platform', '');
    ABuild.Success := mRoot.GetValue<Boolean>('success', False);
    ABuild.DurationMs := mRoot.GetValue<Int64>('durationMs', 0);
    ABuild.FinishedAt := TTextTimestamp.IsoOrZero(mRoot.GetValue<string>('finishedAt', ''), False);
    ABuild.RequestedBy := mRoot.GetValue<string>('requestedBy', '');
    ABuild.Cancelled := mRoot.GetValue<Boolean>('cancelled', False);
    ABuild.Reason := mRoot.GetValue<string>('reason', '');
    ABuild.Steps := TIdeBuildTracker.ParseSteps(mRoot);
    if mRoot.TryGetValue<TJSONArray>('messages', mItems) then
    begin
      for mItem in mItems do
      begin
        if mItem is TJSONObject then
        begin
          mMessage.FileName := TJSONObject(mItem).GetValue<string>('file', '');
          mMessage.Line := TJSONObject(mItem).GetValue<Integer>('line', 0) - 1;
          mMessage.Column := TJSONObject(mItem).GetValue<Integer>('column', 0) - 1;
          mMessage.Severity := SeverityOf(TJSONObject(mItem).GetValue<string>('severity', ''));
          mMessage.Code := TJSONObject(mItem).GetValue<string>('code', '');
          mMessage.Text := TJSONObject(mItem).GetValue<string>('text', '');
          ABuild.Messages := ABuild.Messages + [mMessage];
        end;
      end;
    end;
  finally
    mValue.Free;
  end;
end;

class function TMcpBuildTools.Report(const ABuild: TIdeBuild; const ARoot, AProject: string): string;
var
  mRoot: TJSONObject;
  mCounts: array[TCompilerSeverity] of Integer;
  mMessage: TCompilerMessage;
  mOmitted: Integer;
begin
  if not ABuild.Known then
  begin
    Exit(NoBuild(ARoot));
  end;
  if (AProject <> '') and not TPathKeys.Same(AProject, ABuild.Project) and
    not SameText(AProject, ExtractFileName(ABuild.Project)) and
    not SameText(ChangeFileExt(AProject, ''), ChangeFileExt(ExtractFileName(ABuild.Project), '')) then
  begin
    Exit(cTexts[TBuildToolsText.TheLastBuildConcernedNot].Fmt([ExtractFileName(ABuild.Project), AProject]));
  end;
  FillChar(mCounts, SizeOf(mCounts), 0);
  for mMessage in ABuild.Messages do
  begin
    Inc(mCounts[mMessage.Severity]);
  end;
  mRoot := TJSONObject.Create;
  try
    mRoot.AddPair('result', ResultText(ABuild));
    mRoot.AddPair('kind', ABuild.Kind);
    mRoot.AddPair('finishedAt', DateToISO8601(ABuild.FinishedAt, False));
    mRoot.AddPair('durationMs', TJSONNumber.Create(ABuild.DurationMs));
    mRoot.AddPair('project', ABuild.Project);
    mRoot.AddPair('configuration', ABuild.Configuration);
    mRoot.AddPair('platform', ABuild.Platform);
    // Angestoßen von einem KI-Assistenten (build_project, #261) statt vom Benutzer.
    if ABuild.RequestedBy <> '' then
    begin
      mRoot.AddPair('requestedBy', ABuild.RequestedBy);
    end;
    mRoot.AddPair('errors', TJSONNumber.Create(mCounts[TCompilerSeverity.Error] + mCounts[TCompilerSeverity.Fatal]));
    mRoot.AddPair('warnings', TJSONNumber.Create(mCounts[TCompilerSeverity.Warning]));
    mRoot.AddPair('hints', TJSONNumber.Create(mCounts[TCompilerSeverity.Hint]));
    mRoot.AddPair('messages', MessagesToJson(ABuild.Messages, ARoot, True, mOmitted));
    if mOmitted > 0 then
    begin
      mRoot.AddPair('omittedOutsideWorkspace', TJSONNumber.Create(mOmitted));
    end;
    if ABuild.Cancelled then
    begin
      mRoot.AddPair('reason', ABuild.Reason);
    end;
    if Length(ABuild.Steps) > 0 then
    begin
      mRoot.AddPair('steps', StepsToJson(ABuild.Steps, ARoot));
    end;
    Result := mRoot.Format(2);
  finally
    mRoot.Free;
  end;
end;

class function TMcpBuildTools.NoBuild(const ARoot: string): string;
begin
  Result := cTexts[TBuildToolsText.NoBuildFromTheIDE].Fmt([ARoot]);
end;

initialization
  TAtlasTextTables.Add('Mcp.Internals.BuildTools', cTexts);

end.
