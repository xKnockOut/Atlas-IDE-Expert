/// <summary>Fragt die Befunde der geänderten Dateien Datei für Datei ab, für die Prüfung beim Beenden.</summary>
/// <remarks>
/// Prüfung beim Beenden eines Issues (#2053), ohne VCL und Open Tools API: höchstens cParallel Anfragen zugleich. Ist
/// eine Antwort nur ein Zwischenstand des Servers oder fehlt sie, bleibt die Datei bis Retry liegen; bis dahin gelten
/// die schon gemeldeten Befunde. Wann wiederholt wird und wie lange, bestimmt
/// Atlas.IDE.Tracker.Issues.Internals.FinishRun. Hauptthread.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.FinishFiles;

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Plugin.Problems.NewCode,
  Atlas.IDE.Tracker.Issues.Contract.FinishCheck;

type
  /// <summary>Stellt die Anfrage AMethod; ADone nur, solange die Prüfung läuft. False = nicht gestellt.</summary>
  TAtlasFinishAsk = reference to function(const AMethod, AParamsJson: string; const ADone: TProc<string>): Boolean;

  /// <summary>Wege nach außen.</summary>
  TAtlasFinishFilesHooks = record
    /// <summary>Anfrage an den Server.</summary>
    Ask: TAtlasFinishAsk;
    /// <summary>Eine Datei wartet auf Retry.</summary>
    Postponed: TProc;
    /// <summary>Jede Datei ist beantwortet oder ließ sich nicht fragen.</summary>
    Finished: TProc;
  end;

  /// <summary>Befunde der geänderten Dateien in deren Reihenfolge.</summary>
  TAtlasFinishFiles = class
  public const
    /// <summary>So viele Dateien fragt die Prüfung zugleich.</summary>
    cParallel = 4;
  private
    FHooks: TAtlasFinishFilesHooks;
    /// <summary>Geänderte Zeilen aller Dateien.</summary>
    FLines: IAtlasNewCodeLines;
    /// <summary>Geänderte Quelltextdateien und je Datei ihre Befunde.</summary>
    FFiles: TArray<string>;
    FFound: TArray<TArray<TAtlasFinishFinding>>;
    /// <summary>Noch zu fragende Dateien und die mit unvollständiger Antwort.</summary>
    FWaiting: TList<Integer>;
    FRetry: TList<Integer>;
    /// <summary>Zahl der offenen Anfragen.</summary>
    FOpen: Integer;
    /// <summary>Mindestens eine Datei ließ sich nicht fragen.</summary>
    FRefused: Boolean;
    FFinished: Boolean;
    /// <summary>Schreibzugriff nur intern; siehe Includes.</summary>
    FIncludes: Integer;
    /// <summary>Quelltextdateien mit geänderten Zeilen aus AAnswer.</summary>
    class function SourcesOf(const AAnswer: TAtlasChangedAnswer): TArray<string>; static;
    /// <summary>Zahl der Include-Dateien mit geänderten Zeilen aus AAnswer.</summary>
    class function IncludesOf(const AAnswer: TAtlasChangedAnswer): Integer; static;
    /// <summary>Befunde der Datei AIndex verlangen; False = nicht gestellt.</summary>
    function AskFile(AIndex: Integer): Boolean;
    /// <summary>Befunde der Datei AIndex aus AJson übernehmen.</summary>
    procedure Answered(AIndex: Integer; const AJson: string);
    /// <summary>Ist noch eine Datei ohne vollständige Antwort?</summary>
    function Pending: Boolean;
  public
    /// <summary>Dateien und geänderte Zeilen aus AAnswer; fragt erst mit Ask.</summary>
    constructor Create(const AAnswer: TAtlasChangedAnswer; const AHooks: TAtlasFinishFilesHooks);
    /// <summary>Gibt die Wartelisten frei.</summary>
    destructor Destroy; override;
    /// <summary>Weitere Dateien fragen, solange Platz ist; ist keine mehr offen, Finished melden (einmal).</summary>
    procedure Ask;
    /// <summary>Die Dateien mit unvollständiger Antwort noch einmal fragen.</summary>
    procedure Retry;
    /// <summary>Bisher Gefundenes in der Reihenfolge der Dateien.</summary>
    function Items: TArray<TAtlasFinishFinding>;
    /// <summary>Hat jede Datei vollständig geantwortet?</summary>
    function Complete: Boolean;
    /// <summary>Zahl der geänderten Include-Dateien. Für sie gibt es keine Befunde: Der Server prüft sie nur in den
    /// Units, die sie einbinden.</summary>
    property Includes: Integer read FIncludes;
  end;

implementation

uses
  Atlas.Plugin.Editor.SourceFiles,
  Atlas.IDE.Tracker.Issues.Internals.FinishRequests;

{ TAtlasFinishFiles }

constructor TAtlasFinishFiles.Create(const AAnswer: TAtlasChangedAnswer; const AHooks: TAtlasFinishFilesHooks);
var
  mIndex: Integer;
begin
  inherited Create;
  FHooks := AHooks;
  FLines := TAtlasNewCodeLines.Create(AAnswer);
  FFiles := SourcesOf(AAnswer);
  FIncludes := IncludesOf(AAnswer);
  SetLength(FFound, Length(FFiles));
  FRetry := TList<Integer>.Create;
  FWaiting := TList<Integer>.Create;
  for mIndex := 0 to High(FFiles) do
  begin
    FWaiting.Add(mIndex);
  end;
end;

destructor TAtlasFinishFiles.Destroy;
begin
  FWaiting.Free;
  FRetry.Free;
  inherited Destroy;
end;

class function TAtlasFinishFiles.SourcesOf(const AAnswer: TAtlasChangedAnswer): TArray<string>;
var
  mFile: TAtlasChangedFile;
  mFiles: TList<string>;
begin
  mFiles := TList<string>.Create;
  try
    for mFile in AAnswer.Files do
    begin
      if (mFile.Whole or (mFile.Spans <> nil)) and TAtlasSourceFiles.IsCompiled(mFile.FileName) then
      begin
        mFiles.Add(mFile.FileName);
      end;
    end;
    Result := mFiles.ToArray;
  finally
    mFiles.Free;
  end;
end;

class function TAtlasFinishFiles.IncludesOf(const AAnswer: TAtlasChangedAnswer): Integer;
var
  mFile: TAtlasChangedFile;
begin
  Result := 0;
  for mFile in AAnswer.Files do
  begin
    if (mFile.Whole or (mFile.Spans <> nil)) and TAtlasSourceFiles.IsPascal(mFile.FileName) and
      not TAtlasSourceFiles.IsCompiled(mFile.FileName) then
    begin
      Inc(Result);
    end;
  end;
end;

procedure TAtlasFinishFiles.Ask;
var
  mIndex: Integer;
begin
  while (FOpen < cParallel) and (FWaiting.Count > 0) do
  begin
    mIndex := FWaiting[0];
    FWaiting.Delete(0);
    Inc(FOpen);
    if not AskFile(mIndex) then
    begin
      Dec(FOpen);
      FRefused := True;
    end;
  end;
  if not Pending and not FFinished then
  begin
    FFinished := True;
    FHooks.Finished();
  end;
end;

function TAtlasFinishFiles.AskFile(AIndex: Integer): Boolean;
var
  mIndex: Integer;
begin
  mIndex := AIndex;
  Result := FHooks.Ask(TAtlasFinishRequests.cDiagnostics, TAtlasFinishRequests.DiagnosticParams(FFiles[AIndex]),
    procedure(AJson: string)
    begin
      Answered(mIndex, AJson);
    end);
end;

procedure TAtlasFinishFiles.Answered(AIndex: Integer; const AJson: string);
var
  mComplete: Boolean;
  mFound: TArray<TAtlasFinishFinding>;
begin
  Dec(FOpen);
  mComplete := TAtlasFinishRequests.ReadFindings(AJson, FFiles[AIndex], FLines, mFound);
  // Eine fehlende Antwort nimmt nichts zurück.
  if mComplete or (mFound <> nil) then
  begin
    FFound[AIndex] := mFound;
  end;
  if not mComplete then
  begin
    FRetry.Add(AIndex);
    FHooks.Postponed();
  end;
  Ask;
end;

procedure TAtlasFinishFiles.Retry;
begin
  if FRetry.Count > 0 then
  begin
    FWaiting.AddRange(FRetry);
    FRetry.Clear;
    Ask;
  end;
end;

function TAtlasFinishFiles.Pending: Boolean;
begin
  Result := (FOpen > 0) or (FWaiting.Count > 0) or (FRetry.Count > 0);
end;

function TAtlasFinishFiles.Items: TArray<TAtlasFinishFinding>;
var
  mFound: TArray<TAtlasFinishFinding>;
  mAll: TList<TAtlasFinishFinding>;
begin
  mAll := TList<TAtlasFinishFinding>.Create;
  try
    for mFound in FFound do
    begin
      mAll.AddRange(mFound);
    end;
    Result := mAll.ToArray;
  finally
    mAll.Free;
  end;
end;

function TAtlasFinishFiles.Complete: Boolean;
begin
  Result := not FRefused and not Pending;
end;

end.
