/// <summary>Befehl atlas.server.commitSplit: Aufteilung der Änderungen in Commits für das Plugin (#2589).</summary>
/// <remarks>
/// Host-Rolle Core, nebenläufig im Arbeitsthread. Übernommen wird hier nichts; Commits legt das Plugin an. Dauert es
/// länger, nennt die Antwort nur den Stand und eine Kennung, unter der das Plugin weiterfragt oder abbricht
/// (Core.CommitJobs).
///
///   Argument: {"uri": Datei oder Ordner in der Arbeitskopie}; für eine geänderte Aufteilung dazu "stamp" aus der
///     Antwort davor und "groups": [{"kind", "title", "reason", "blocks": [Index …]}] in der Reihenfolge der Commits;
///     "check": true liest die Dateien neu und vergleicht die Kennung
///   Antwort: {"vcs": true, "kind": "git" oder "svn", "root": Ordner, "stamp": Kennung der Stände,
///     "stagedStamp": Kennung des Index von Git, beim Anlegen verglichen,
///     "stale": true, wenn sich seit "stamp" etwas geändert hat (dann ist die Aufteilung neu vorgeschlagen),
///     "files": [{"path", "old": alter Pfad, "staged": true im Index, "whole": true ohne Zeilen,
///       "stamp": Kennung des Inhalts auf der Platte}],
///     "blocks": [{"file": Index, "oldStart", "oldCount", "newStart", "newCount" (0-basiert), "symbol": Routine,
///       "text": Zeilen mit "-" bzw. "+" davor, LF getrennt, gekürzt nach cMaxLines Zeilen}],
///     "groups": [{"kind": change, staged, rename, files, docs oder formatting, "title", "reason", "message",
///       "blocks": [Index …], "needs": [{"group": Index, "name": Bezeichner}]}]}
///   "files" und "blocks" fehlen in der Antwort auf eine geänderte Aufteilung, solange "stale" fehlt.
///   Ohne Arbeitskopie, bei Konflikten oder wenn git bzw. svn scheitert {"vcs": false, "message": Grund}
///
/// Die Stände des letzten Vorschlags bleiben gemerkt: Eine geänderte Aufteilung liest sie ohne "check" nicht noch
/// einmal. Daneben bleibt der Stand davor, falls das Plugin trotz geänderter Dateien bei seiner Aufteilung bleibt. Was
/// sich danach noch ändert, merkt es beim Anlegen der Commits.</remarks>
unit Core.CommitSplit.Protocol;

interface

uses
  System.JSON,
  Atlas.Common.CommitMessage.Progress,
  Core.CommitJobs,
  Core.CommitSplit,
  Core.CommitSplit.Source;

type
  /// <summary>Stände zur Arbeitskopie von AFileName, mit dem Fortschritt an AStep; False mit dem Grund in AError.
  /// </summary>
  TCommitSplitLoad = reference to function(const AFileName: string; const AStep: TCommitStep;
    out AState: TCommitSplitState; out AError: string): Boolean;

  /// <summary>Argument des Befehls.</summary>
  TCommitSplitRequest = record
    /// <summary>Datei oder Ordner in der Arbeitskopie.</summary>
    FileName: string;
    /// <summary>Kennung aus der Antwort davor; '' für einen neuen Vorschlag.</summary>
    Stamp: string;
    /// <summary>Dateien neu lesen?</summary>
    Check: Boolean;
    /// <summary>Gewünschte Gruppen in der Reihenfolge der Commits.</summary>
    Groups: TArray<TCommitSplitGroup>;
  end;

  /// <summary>Beantwortet den Befehl und merkt sich die Stände des letzten Vorschlags.</summary>
  ICommitSplitProtocol = interface
    ['{0E0A2C0B-6B0C-4C3B-9B57-2F1C6B7E5A41}']
    /// <summary>Antwort auf die Argumente AArguments; sie gehört dem Aufrufer. Aus mehreren Threads erlaubt.</summary>
    function Execute(const AArguments: TJSONArray): TJSONValue;
  end;

  /// <summary>Der Befehl atlas.server.commitSplit.</summary>
  TCommitSplitProtocol = class(TInterfacedObject, ICommitSplitProtocol)
  public const
    /// <summary>Name des Befehls.</summary>
    cCommand = 'atlas.server.commitSplit';
    /// <summary>So viele Zeilen eines Blocks stehen höchstens in der Antwort.</summary>
    cMaxLines = 200;
  private
    FLoad: TCommitSplitLoad;
    FJobs: ICommitJobs;
    /// <summary>Schützt FStates.</summary>
    FLock: TObject;
    /// <summary>Gemerkte Stände: zuerst der des letzten Vorschlags, dann der davor; Stamp '' ohne.</summary>
    FStates: array[0..1] of TCommitSplitState;
    /// <summary>Gemerkter Stand mit der Kennung AStamp.</summary>
    function Remembered(const AStamp: string; out AState: TCommitSplitState): Boolean;
    /// <summary>Merkt sich den neu geladenen AState; von den anderen bleibt der mit der Kennung AStamp, sonst der
    /// letzte.</summary>
    procedure Remember(const AState: TCommitSplitState; const AStamp: string);
    /// <summary>Stände zu ARequest, gemerkt oder neu geladen; AStale: Sie haben eine andere Kennung als verlangt. False
    /// mit dem Grund in AError.</summary>
    function StateFor(const ARequest: TCommitSplitRequest; const AStep: TCommitStep; out AState: TCommitSplitState;
      out AStale: Boolean; out AError: string): Boolean;
    /// <summary>Schreibt die Antwort auf ARequest nach AAnswer.</summary>
    procedure Fill(AAnswer: TJSONObject; const ARequest: TCommitSplitRequest; const AStep: TCommitStep);
    /// <summary>Rechnung zu AArgument für den Auftrag.</summary>
    function WorkFor(AArgument: TJSONObject): TCommitJobWork;
  public
    /// <summary>Befehl, der die Stände mit ALoad lädt; eine Anfrage wartet höchstens AWaitMs auf ihre Antwort.
    /// </summary>
    constructor Create(const ALoad: TCommitSplitLoad; AWaitMs: Integer = TCommitJobs.cWaitMs);
    /// <summary>Bricht laufende Aufträge ab und wartet auf sie.</summary>
    destructor Destroy; override;
    /// <inheritdoc/>
    function Execute(const AArguments: TJSONArray): TJSONValue;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.Math,
  System.Generics.Collections, // Inline-Funktionen von TJSONArray (H2443)
  Atlas.Common.Documents.Uris,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.TreeCache,
  Atlas.Text.Json,
  Atlas.Text.Lines.Contract,
  Atlas.Text.Locked,
  Atlas.VersionControl.Repository.Tools,
  Core.BreakingChange.Blocks,
  Core.CommitSplit.Needs;

const
  /// <summary>Endungen von Pascal-Quelltext.</summary>
  cPascalExtensions: array[0..3] of string = ('.pas', '.dpr', '.dpk', '.inc');
  /// <summary>Namen der Arten in Anfrage und Antwort.</summary>
  cKinds: array[TCommitSplitKind] of string = ('change', 'staged', 'rename', 'files', 'docs', 'formatting');

/// <summary>Art zu ihrem Namen AName; Change, wenn er unbekannt ist.</summary>
function KindOf(const AName: string): TCommitSplitKind;
var
  mKind: TCommitSplitKind;
begin
  for mKind := Low(TCommitSplitKind) to High(TCommitSplitKind) do
  begin
    if cKinds[mKind] = AName then
    begin
      Exit(mKind);
    end;
  end;
  Result := TCommitSplitKind.Change;
end;

/// <summary>AValues als JSON-Array.</summary>
function IntArray(const AValues: TArray<Integer>): TJSONArray;
var
  mValue: Integer;
begin
  Result := TJSONArray.Create;
  for mValue in AValues do
  begin
    Result.Add(mValue);
  end;
end;

/// <summary>Dateien von AInput.</summary>
function FilesOf(const AInput: TCommitSplitInput): TJSONArray;
var
  mFile: Integer;
  mEntry: TJSONObject;
begin
  Result := TJSONArray.Create;
  for mFile := 0 to High(AInput.Files) do
  begin
    mEntry := TJSONObject.Create;
    Result.AddElement(mEntry);
    TJsonBuild.AddText(mEntry, 'path', AInput.Files[mFile].Path);
    TJsonBuild.AddText(mEntry, 'old', AInput.Files[mFile].OldPath);
    TJsonBuild.AddFlag(mEntry, 'staged', mFile < AInput.Staged);
    TJsonBuild.AddFlag(mEntry, 'whole', (AInput.Files[mFile].OldLines = nil) and
      (AInput.Files[mFile].NewLines = nil));
    if mFile <= High(AInput.Stamps) then
    begin
      TJsonBuild.AddText(mEntry, 'stamp', AInput.Stamps[mFile]);
    end;
  end;
end;

/// <summary>Zeilen AStart..AStart+ACount-1 von ALines mit AMark davor, höchstens AMax.</summary>
function Marked(const ALines: TArray<string>; AStart, ACount: Integer; AMark: Char; AMax: Integer): TArray<string>;
var
  mLine: Integer;
begin
  if ACount > AMax then
  begin
    ACount := AMax;
  end;
  SetLength(Result, ACount);
  for mLine := 0 to ACount - 1 do
  begin
    Result[mLine] := AMark + ALines[AStart + mLine];
  end;
end;

/// <summary>Zeilen des Blocks ABlock: erst die entfernten, dann die neuen.</summary>
function TextOf(const AFile: TBreakingChangeFile; const ABlock: TBreakingChangeBlock): string;
var
  mLines: TArray<string>;
begin
  mLines := Marked(AFile.OldLines, ABlock.OldStart, ABlock.OldCount, '-', TCommitSplitProtocol.cMaxLines);
  mLines := mLines + Marked(AFile.NewLines, ABlock.NewStart, ABlock.NewCount, '+',
    TCommitSplitProtocol.cMaxLines - Length(mLines));
  Result := string.Join(#10, mLines);
end;

/// <summary>Stelle des ersten Zeichens, das kein Leerraum ist, in der Zeile ALine mit dem Text AText.</summary>
function CodeStart(ALine: Integer; const AText: string): TTextPosition;
begin
  Result := TTextPosition.Create(ALine, Length(AText) - Length(TrimLeft(AText)));
end;

/// <summary>Je Zeile von ALines die innerste Routine mit Rumpf, in der sie beginnt; '' außerhalb und in leeren Zeilen.
/// Einmal je Datei: Eine Suche je Zeile ginge jedes Mal durch den ganzen Baum.</summary>
function RoutinesByLine(const ALines: TArray<string>): TArray<string>;
var
  mTree: TSyntaxTree;
  mNode: TSyntaxNode;
  mLine: Integer;
  mStart: TTextPosition;
begin
  Result := nil;
  SetLength(Result, Length(ALines));
  mTree := TSyntaxTreeCache.Parse(string.Join(#10, ALines));
  try
    // Lokale Routinen kommen nach der, in der sie liegen, und überschreiben sie.
    for mNode in TSyntaxNode.PreOrder(mTree.Root) do
    begin
      if (mNode.Kind <> TSyntaxKind.RoutineDecl) or (mNode.FindChild(TSyntaxKind.Block) = nil) then
      begin
        Continue;
      end;
      for mLine := mNode.StartPos.Line to Min(mNode.EndPos.Line, High(ALines)) do
      begin
        mStart := CodeStart(mLine, ALines[mLine]);
        if (Trim(ALines[mLine]) <> '') and (TTextPosition.Compare(mNode.StartPos, mStart) <= 0) and
          (TTextPosition.Compare(mStart, mNode.EndPos) < 0) then
        begin
          Result[mLine] := mNode.Name;
        end;
      end;
    end;
  finally
    mTree.Free;
  end;
end;

/// <summary>Erste Routine in den Zeilen AStart..AStart+ACount-1 von ARoutines; '' ohne.</summary>
function FirstRoutine(const ARoutines: TArray<string>; AStart, ACount: Integer): string;
var
  mLine: Integer;
begin
  for mLine := AStart to AStart + ACount - 1 do
  begin
    if ARoutines[mLine] <> '' then
    begin
      Exit(ARoutines[mLine]);
    end;
  end;
  Result := '';
end;

/// <summary>Setzt in ASymbols zu jedem Block der Datei AFileIndex aus AInput die Routine, in der er steht.</summary>
procedure AddSymbols(const AInput: TCommitSplitInput; AFileIndex: Integer; var ASymbols: TArray<string>);
var
  mBlock: Integer;
  mRoutines: TArray<string>;
  mRemoved: Boolean;
begin
  // Die gelöschte Datei hat nur den alten Stand.
  mRemoved := AInput.Files[AFileIndex].NewLines = nil;
  if mRemoved then
  begin
    mRoutines := RoutinesByLine(AInput.Files[AFileIndex].OldLines);
  end
  else
  begin
    mRoutines := RoutinesByLine(AInput.Files[AFileIndex].NewLines);
  end;
  for mBlock := 0 to High(AInput.Blocks) do
  begin
    if AInput.Blocks[mBlock].FileIndex <> AFileIndex then
    begin
      Continue;
    end;
    if mRemoved then
    begin
      ASymbols[mBlock] := FirstRoutine(mRoutines, AInput.Blocks[mBlock].OldStart, AInput.Blocks[mBlock].OldCount);
    end
    else
    begin
      ASymbols[mBlock] := FirstRoutine(mRoutines, AInput.Blocks[mBlock].NewStart, AInput.Blocks[mBlock].NewCount);
    end;
  end;
end;

/// <summary>Je Block von AInput die Routine, in der er steht; '' außerhalb von Routinen, in anderen Dateien als
/// Pascal-Quelltext und wo nur Zeilen entfernt sind. Meldet je Datei den Fortschritt an AStep.</summary>
function SymbolsOf(const AInput: TCommitSplitInput; const AStep: TCommitStep): TArray<string>;
var
  mFile: Integer;
begin
  Result := nil;
  SetLength(Result, Length(AInput.Blocks));
  for mFile := 0 to High(AInput.Files) do
  begin
    TCommitProgress.Report(AStep, TCommitStage.Symbols, mFile, Length(AInput.Files));
    if MatchText(ExtractFileExt(AInput.Files[mFile].Path), cPascalExtensions) then
    begin
      AddSymbols(AInput, mFile, Result);
    end;
  end;
end;

/// <summary>Blöcke von AInput; ASymbols nennt zu jedem seine Routine.</summary>
function BlocksOf(const AInput: TCommitSplitInput; const ASymbols: TArray<string>): TJSONArray;
var
  mBlock: Integer;
  mEntry: TJSONObject;
begin
  Result := TJSONArray.Create;
  for mBlock := 0 to High(AInput.Blocks) do
  begin
    mEntry := TJSONObject.Create;
    Result.AddElement(mEntry);
    TJsonBuild.AddNumber(mEntry, 'file', AInput.Blocks[mBlock].FileIndex);
    TJsonBuild.AddNumber(mEntry, 'oldStart', AInput.Blocks[mBlock].OldStart);
    TJsonBuild.AddNumber(mEntry, 'oldCount', AInput.Blocks[mBlock].OldCount);
    TJsonBuild.AddNumber(mEntry, 'newStart', AInput.Blocks[mBlock].NewStart);
    TJsonBuild.AddNumber(mEntry, 'newCount', AInput.Blocks[mBlock].NewCount);
    TJsonBuild.AddText(mEntry, 'symbol', ASymbols[mBlock]);
    TJsonBuild.AddText(mEntry, 'text', TextOf(AInput.Files[AInput.Blocks[mBlock].FileIndex], AInput.Blocks[mBlock]));
  end;
end;

/// <summary>Bezeichner aus anderen Gruppen.</summary>
function NeedsOf(const ANeeds: TArray<TCommitSplitNeed>): TJSONArray;
var
  mNeed: TCommitSplitNeed;
  mEntry: TJSONObject;
begin
  Result := TJSONArray.Create;
  for mNeed in ANeeds do
  begin
    mEntry := TJSONObject.Create;
    Result.AddElement(mEntry);
    TJsonBuild.AddNumber(mEntry, 'group', mNeed.Group);
    TJsonBuild.AddText(mEntry, 'name', mNeed.Name);
  end;
end;

/// <summary>Gruppen AGroups in der Reihenfolge der Commits.</summary>
function GroupsOf(const AGroups: TArray<TCommitSplitGroup>): TJSONArray;
var
  mGroup: TCommitSplitGroup;
  mEntry: TJSONObject;
begin
  Result := TJSONArray.Create;
  for mGroup in AGroups do
  begin
    mEntry := TJSONObject.Create;
    Result.AddElement(mEntry);
    TJsonBuild.AddText(mEntry, 'kind', cKinds[mGroup.Kind]);
    TJsonBuild.AddText(mEntry, 'title', mGroup.Title);
    TJsonBuild.AddText(mEntry, 'reason', mGroup.Reason);
    TJsonBuild.AddText(mEntry, 'message', mGroup.Message);
    mEntry.AddPair('blocks', IntArray(mGroup.Blocks));
    if mGroup.Needs <> nil then
    begin
      mEntry.AddPair('needs', NeedsOf(mGroup.Needs));
    end;
  end;
end;

/// <summary>Gewünschte Gruppen aus dem Argument AArgument.</summary>
function AskedGroups(AArgument: TJSONObject): TArray<TCommitSplitGroup>;
var
  mEntry: TJSONObject;
  mGroup: TCommitSplitGroup;
begin
  Result := nil;
  for mEntry in TJsonRead.Objects(AArgument, 'groups') do
  begin
    mGroup := Default(TCommitSplitGroup);
    mGroup.Kind := KindOf(TJsonRead.Text(mEntry, 'kind'));
    mGroup.Title := TJsonRead.Text(mEntry, 'title');
    mGroup.Reason := TJsonRead.Text(mEntry, 'reason');
    mGroup.Blocks := TJsonRead.Ints(mEntry, 'blocks');
    Result := Result + [mGroup];
  end;
end;

/// <summary>Liest das Argument AArgument (nil erlaubt).</summary>
function RequestOf(AArgument: TJSONObject): TCommitSplitRequest;
begin
  Result.FileName := TDocumentUris.PathOrSelf(TJsonRead.Text(AArgument, 'uri'));
  Result.Stamp := TJsonRead.Text(AArgument, 'stamp');
  Result.Check := TJsonRead.Flag(AArgument, 'check');
  Result.Groups := AskedGroups(AArgument);
end;

{ TCommitSplitProtocol }

constructor TCommitSplitProtocol.Create(const ALoad: TCommitSplitLoad; AWaitMs: Integer);
begin
  inherited Create;
  FLoad := ALoad;
  FLock := TAtlasSharedLock.New;
  FJobs := TCommitJobs.Create(AWaitMs);
end;

destructor TCommitSplitProtocol.Destroy;
begin
  // Zuerst: Die Threads der Aufträge benutzen dieses Objekt.
  FJobs := nil;
  FLock.Free;
  inherited;
end;

function TCommitSplitProtocol.Remembered(const AStamp: string; out AState: TCommitSplitState): Boolean;
var
  mIndex: Integer;
begin
  Result := False;
  AState := Default(TCommitSplitState);
  if AStamp = '' then
  begin
    Exit;
  end;
  System.TMonitor.Enter(FLock);
  try
    for mIndex := Low(FStates) to High(FStates) do
    begin
      if FStates[mIndex].Stamp = AStamp then
      begin
        AState := FStates[mIndex];
        Result := True;
      end;
    end;
  finally
    System.TMonitor.Exit(FLock);
  end;
end;

procedure TCommitSplitProtocol.Remember(const AState: TCommitSplitState; const AStamp: string);
begin
  System.TMonitor.Enter(FLock);
  try
    if (FStates[0].Stamp <> AState.Stamp) and ((AStamp = '') or (FStates[1].Stamp <> AStamp)) then
    begin
      FStates[1] := FStates[0];
    end;
    FStates[0] := AState;
  finally
    System.TMonitor.Exit(FLock);
  end;
end;

function TCommitSplitProtocol.StateFor(const ARequest: TCommitSplitRequest; const AStep: TCommitStep;
  out AState: TCommitSplitState; out AStale: Boolean; out AError: string): Boolean;
begin
  AStale := False;
  AError := '';
  if not ARequest.Check and Remembered(ARequest.Stamp, AState) then
  begin
    Exit(True);
  end;
  AState := Default(TCommitSplitState);
  Result := FLoad(ARequest.FileName, AStep, AState, AError);
  if Result then
  begin
    AStale := (ARequest.Stamp <> '') and (AState.Stamp <> ARequest.Stamp);
    Remember(AState, ARequest.Stamp);
  end;
end;

procedure TCommitSplitProtocol.Fill(AAnswer: TJSONObject; const ARequest: TCommitSplitRequest;
  const AStep: TCommitStep);
var
  mState: TCommitSplitState;
  mError: string;
  mStale: Boolean;
begin
  if not StateFor(ARequest, AStep, mState, mStale, mError) then
  begin
    AAnswer.AddPair('vcs', TJSONBool.Create(False));
    TJsonBuild.AddText(AAnswer, 'message', mError);
    Exit;
  end;
  AAnswer.AddPair('vcs', TJSONBool.Create(True));
  TJsonBuild.AddText(AAnswer, 'kind', TAtlasVcsTools.ProgramName(mState.Kind));
  TJsonBuild.AddText(AAnswer, 'root', mState.Root);
  TJsonBuild.AddText(AAnswer, 'stamp', mState.Stamp);
  TJsonBuild.AddText(AAnswer, 'stagedStamp', mState.StagedStamp);
  TJsonBuild.AddFlag(AAnswer, 'stale', mStale);
  if (ARequest.Stamp <> '') and not mStale then
  begin
    AAnswer.AddPair('groups', GroupsOf(TCommitSplit.Arrange(mState.Input, ARequest.Groups, AStep)));
    Exit;
  end;
  AAnswer.AddPair('files', FilesOf(mState.Input));
  AAnswer.AddPair('blocks', BlocksOf(mState.Input, SymbolsOf(mState.Input, AStep)));
  AAnswer.AddPair('groups', GroupsOf(TCommitSplit.Propose(mState.Input, AStep)));
end;

function TCommitSplitProtocol.WorkFor(AArgument: TJSONObject): TCommitJobWork;
var
  mRequest: TCommitSplitRequest;
begin
  mRequest := RequestOf(AArgument);
  Result :=
    function(const AStep: TCommitStep): TJSONObject
    begin
      Result := TJSONObject.Create;
      try
        Fill(Result, mRequest, AStep);
      except
        Result.Free;
        raise;
      end;
    end;
end;

function TCommitSplitProtocol.Execute(const AArguments: TJSONArray): TJSONValue;
begin
  Result := FJobs.Execute(AArguments,
    function(AArgument: TJSONObject): TCommitJobWork
    begin
      Result := WorkFor(AArgument);
    end);
end;

end.
