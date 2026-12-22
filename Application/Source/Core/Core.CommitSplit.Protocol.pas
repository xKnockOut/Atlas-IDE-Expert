/// <summary>Befehl atlas.server.commitSplit: Aufteilung der Änderungen in Commits für das Plugin (#2589).</summary>
/// <remarks>
/// Host-Rolle Core, nebenläufig im Arbeitsthread. Übernommen wird hier nichts; Commits legt das Plugin an.
///
///   Argument: {"uri": Datei oder Ordner in der Arbeitskopie}; für eine geänderte Aufteilung dazu "stamp" aus der
///     Antwort davor und "groups": [{"kind", "title", "reason", "blocks": [Index …]}] in der Reihenfolge der Commits
///   Antwort: {"vcs": true, "kind": "git" oder "svn", "root": Ordner, "stamp": Kennung der Stände,
///     "stale": true, wenn sich seit "stamp" etwas geändert hat (dann ist die Aufteilung neu vorgeschlagen),
///     "files": [{"path", "old": alter Pfad, "staged": true im Index, "whole": true ohne Zeilen}],
///     "blocks": [{"file": Index, "oldStart", "oldCount", "newStart", "newCount" (0-basiert), "symbol": Routine,
///       "text": Zeilen mit "-" bzw. "+" davor, LF getrennt, gekürzt nach cMaxLines Zeilen}],
///     "groups": [{"kind": change, staged, rename, files, docs oder formatting, "title", "reason", "message",
///       "blocks": [Index …], "needs": [{"group": Index, "name": Bezeichner}]}]}
///   "files" und "blocks" fehlen in der Antwort auf eine geänderte Aufteilung, solange "stale" fehlt.
///   Ohne Arbeitskopie, bei Konflikten oder wenn git bzw. svn scheitert {"vcs": false, "message": Grund}
///
/// Die Stände des letzten Vorschlags bleiben gemerkt: Eine geänderte Aufteilung liest sie nicht noch einmal. Haben sich
/// die Dateien inzwischen geändert, merkt es das Plugin beim Anlegen der Commits.</remarks>
unit Core.CommitSplit.Protocol;

interface

uses
  System.JSON,
  Core.CommitSplit.Source;

type
  /// <summary>Stände zur Arbeitskopie von AFileName; False mit dem Grund in AError.</summary>
  TCommitSplitLoad = reference to function(const AFileName: string; out AState: TCommitSplitState;
    out AError: string): Boolean;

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
    /// <summary>Schützt FLast.</summary>
    FLock: TObject;
    /// <summary>Stände des letzten Vorschlags; Stamp '' ohne.</summary>
    FLast: TCommitSplitState;
    /// <summary>Stände zu AStamp, gemerkt oder zu AFileName neu geladen; AStale: Sie haben eine andere Kennung.
    /// False mit dem Grund in AError.</summary>
    function StateFor(const AFileName, AStamp: string; out AState: TCommitSplitState; out AStale: Boolean;
      out AError: string): Boolean;
  public
    /// <summary>Befehl, der die Stände mit ALoad lädt.</summary>
    constructor Create(const ALoad: TCommitSplitLoad);
    destructor Destroy; override;
    /// <inheritdoc/>
    function Execute(const AArguments: TJSONArray): TJSONValue;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.Generics.Collections, // Inline-Funktionen von TJSONArray (H2443)
  Atlas.Common.Documents.Uris,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.TreeCache,
  Atlas.Common.Semantics.Hierarchies,
  Atlas.Text.Json,
  Atlas.Text.Lines.Contract,
  Atlas.Text.Locked,
  Atlas.VersionControl.Repository.Contract,
  Core.BreakingChange.Blocks,
  Core.CommitSplit,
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

/// <summary>Routine, in der die Zeilen AStart..AStart+ACount-1 von ALines stehen; ATree ist der Baum dazu. '' außerhalb
/// von Routinen.</summary>
function RoutineOf(ATree: TSyntaxTree; const AFileName: string; const ALines: TArray<string>; AStart,
  ACount: Integer): string;
var
  mLine: Integer;
  mItem: THierarchyItem;
begin
  for mLine := AStart to AStart + ACount - 1 do
  begin
    if (Trim(ALines[mLine]) <> '') and THierarchies.RoutineAt(ATree, AFileName,
      TTextPosition.Create(mLine, Length(ALines[mLine]) - Length(TrimLeft(ALines[mLine]))), mItem) then
    begin
      Exit(mItem.QualifiedName);
    end;
  end;
  Result := '';
end;

/// <summary>Setzt in ASymbols zu jedem Block der Datei AFileIndex aus AInput die Routine, in der er steht.</summary>
procedure AddSymbols(const AInput: TCommitSplitInput; AFileIndex: Integer; var ASymbols: TArray<string>);
var
  mBlock: Integer;
  mFile: TBreakingChangeFile;
  mTree: TSyntaxTree;
begin
  mFile := AInput.Files[AFileIndex];
  // Die gelöschte Datei hat nur den alten Stand.
  if mFile.NewLines = nil then
  begin
    mFile.NewLines := mFile.OldLines;
  end;
  mTree := TSyntaxTreeCache.Parse(string.Join(#10, mFile.NewLines));
  try
    for mBlock := 0 to High(AInput.Blocks) do
    begin
      if AInput.Blocks[mBlock].FileIndex <> AFileIndex then
      begin
        Continue;
      end;
      if AInput.Files[AFileIndex].NewLines = nil then
      begin
        ASymbols[mBlock] := RoutineOf(mTree, mFile.Path, mFile.NewLines, AInput.Blocks[mBlock].OldStart,
          AInput.Blocks[mBlock].OldCount);
      end
      else
      begin
        ASymbols[mBlock] := RoutineOf(mTree, mFile.Path, mFile.NewLines, AInput.Blocks[mBlock].NewStart,
          AInput.Blocks[mBlock].NewCount);
      end;
    end;
  finally
    mTree.Free;
  end;
end;

/// <summary>Je Block von AInput die Routine, in der er steht; '' außerhalb von Routinen, in anderen Dateien als
/// Pascal-Quelltext und wo nur Zeilen entfernt sind.</summary>
function SymbolsOf(const AInput: TCommitSplitInput): TArray<string>;
var
  mFile: Integer;
begin
  Result := nil;
  SetLength(Result, Length(AInput.Blocks));
  for mFile := 0 to High(AInput.Files) do
  begin
    if MatchText(ExtractFileExt(AInput.Files[mFile].Path), cPascalExtensions) then
    begin
      AddSymbols(AInput, mFile, Result);
    end;
  end;
end;

/// <summary>Blöcke von AInput.</summary>
function BlocksOf(const AInput: TCommitSplitInput): TJSONArray;
var
  mBlock: Integer;
  mEntry: TJSONObject;
  mSymbols: TArray<string>;
begin
  Result := TJSONArray.Create;
  mSymbols := SymbolsOf(AInput);
  for mBlock := 0 to High(AInput.Blocks) do
  begin
    mEntry := TJSONObject.Create;
    Result.AddElement(mEntry);
    TJsonBuild.AddNumber(mEntry, 'file', AInput.Blocks[mBlock].FileIndex);
    TJsonBuild.AddNumber(mEntry, 'oldStart', AInput.Blocks[mBlock].OldStart);
    TJsonBuild.AddNumber(mEntry, 'oldCount', AInput.Blocks[mBlock].OldCount);
    TJsonBuild.AddNumber(mEntry, 'newStart', AInput.Blocks[mBlock].NewStart);
    TJsonBuild.AddNumber(mEntry, 'newCount', AInput.Blocks[mBlock].NewCount);
    TJsonBuild.AddText(mEntry, 'symbol', mSymbols[mBlock]);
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

/// <summary>Name der Versionsverwaltung in der Antwort.</summary>
function KindName(AKind: TAtlasVcsKind): string;
begin
  Result := 'git';
  if AKind = TAtlasVcsKind.Svn then
  begin
    Result := 'svn';
  end;
end;

{ TCommitSplitProtocol }

constructor TCommitSplitProtocol.Create(const ALoad: TCommitSplitLoad);
begin
  inherited Create;
  FLoad := ALoad;
  FLock := TObject.Create;
end;

destructor TCommitSplitProtocol.Destroy;
begin
  FLock.Free;
  inherited;
end;

function TCommitSplitProtocol.StateFor(const AFileName, AStamp: string; out AState: TCommitSplitState;
  out AStale: Boolean; out AError: string): Boolean;
begin
  AStale := False;
  AError := '';
  AState := TTextLocked.ReadMonitored<TCommitSplitState>(FLock, FLast);
  if (AStamp <> '') and (AState.Stamp = AStamp) then
  begin
    Exit(True);
  end;
  AState := Default(TCommitSplitState);
  Result := FLoad(AFileName, AState, AError);
  if not Result then
  begin
    Exit;
  end;
  AStale := (AStamp <> '') and (AState.Stamp <> AStamp);
  System.TMonitor.Enter(FLock);
  try
    FLast := AState;
  finally
    System.TMonitor.Exit(FLock);
  end;
end;

function TCommitSplitProtocol.Execute(const AArguments: TJSONArray): TJSONValue;
var
  mArgument, mAnswer: TJSONObject;
  mState: TCommitSplitState;
  mStamp, mError: string;
  mStale: Boolean;
begin
  mArgument := nil;
  if (AArguments <> nil) and (AArguments.Count > 0) then
  begin
    mArgument := TJsonRead.AsObject(AArguments.Items[0]);
  end;
  mStamp := TJsonRead.Text(mArgument, 'stamp');
  mAnswer := TJSONObject.Create;
  Result := mAnswer;
  if not StateFor(TDocumentUris.PathOrSelf(TJsonRead.Text(mArgument, 'uri')), mStamp, mState, mStale, mError) then
  begin
    mAnswer.AddPair('vcs', TJSONBool.Create(False));
    TJsonBuild.AddText(mAnswer, 'message', mError);
    Exit;
  end;
  mAnswer.AddPair('vcs', TJSONBool.Create(True));
  TJsonBuild.AddText(mAnswer, 'kind', KindName(mState.Kind));
  TJsonBuild.AddText(mAnswer, 'root', mState.Root);
  TJsonBuild.AddText(mAnswer, 'stamp', mState.Stamp);
  TJsonBuild.AddFlag(mAnswer, 'stale', mStale);
  if (mStamp <> '') and not mStale then
  begin
    mAnswer.AddPair('groups', GroupsOf(TCommitSplit.Arrange(mState.Input, AskedGroups(mArgument))));
    Exit;
  end;
  mAnswer.AddPair('files', FilesOf(mState.Input));
  mAnswer.AddPair('blocks', BlocksOf(mState.Input));
  mAnswer.AddPair('groups', GroupsOf(TCommitSplit.Propose(mState.Input)));
end;

end.
