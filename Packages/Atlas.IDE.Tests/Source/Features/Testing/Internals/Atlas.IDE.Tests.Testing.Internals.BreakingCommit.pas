/// <summary>„Zum Commit“ und „Vergleich“ der Suche nach dem verursachenden Commit: Dateien und Unterschiede.</summary>
/// <remarks>
/// Verursachender Commit (#3932): Dateien im Fenster „Atlas-Ergebnisse“ bzw. Unterschiede gegenüber dem ersten
/// Vorgänger als vereinigter Diff. Gelesen wird im Hintergrund über die Versionsverwaltung (je Datei zwei Aufrufe von
/// Git, deshalb höchstens cMaxFiles Dateien im Diff); Antworten nach dem Ende des Objekts verfallen.
/// Die öffentlichen Methoden nur im Hauptthread.</remarks>
unit Atlas.IDE.Tests.Testing.Internals.BreakingCommit;

interface

uses
  System.SysUtils,
  Atlas.VersionControl.Repository.Contract,
  Atlas.Plugin.Results.Model,
  Atlas.Plugin.Diagnostics.WorkerSlot,
  Atlas.IDE.Tests.Testing.Internals.BreakingResult;

type
  /// <summary>Was ein Commit geändert hat.</summary>
  TAtlasBreakingCommitContent = record
    /// <summary>Ergebnis der Abfrage; ohne Ok sind die Listen leer.</summary>
    Outcome: TAtlasVcsOutcome;
    /// <summary>Geänderte Dateien, volle Pfade.</summary>
    Files: TArray<string>;
    /// <summary>Vereinigter Diff aller Dateien; leer, wenn er nicht verlangt war.</summary>
    Diff: TArray<string>;
  end;

  /// <summary>Was die Anzeige von der IDE braucht.</summary>
  TAtlasBreakingCommitHooks = record
    /// <summary>Versionsverwaltung zum Ordner; auch aus dem Hintergrund.</summary>
    VcsFor: TFunc<string, IAtlasVersionControl>;
    /// <summary>Zeile in der Meldungsansicht.</summary>
    Say: TProc<string>;
    /// <summary>Fundstellen unter einem Titel in „Atlas-Ergebnisse“ zeigen.</summary>
    ShowFiles: TProc<string, TArray<TAtlasResultEntry>>;
    /// <summary>Unterschiede unter einem Titel zeigen.</summary>
    ShowDiff: TProc<string, TArray<string>>;
  end;

  /// <summary>Zeigt Dateien und Unterschiede eines Commits.</summary>
  TAtlasIdeBreakingCommit = class
  public const
    /// <summary>So viele Dateien zeigt der Diff höchstens.</summary>
    cMaxFiles = 100;
  private const
    /// <summary>Unveränderte Zeilen um jeden Block des Diffs.</summary>
    cContextLines = 3;
  private type
    /// <summary>Lebt, solange die Anzeige lebt; späte Antworten prüfen es.</summary>
    TAlive = class(TInterfacedObject)
    public
      /// <summary>Gibt es das Objekt noch?</summary>
      Alive: Boolean;
    end;
  private
    /// <summary>Dienste der IDE.</summary>
    FHooks: TAtlasBreakingCommitHooks;
    /// <summary>Threads der Abfragen.</summary>
    FWorkers: TAtlasWorkerSlot;
    /// <summary>Merker für späte Antworten.</summary>
    FAlive: TAlive;
    /// <summary>Hält FAlive.</summary>
    FAliveRef: IInterface;
    /// <summary>Commit ACommit im Repository ARoot im Hintergrund lesen, dann ADone im Hauptthread; Fehler meldet die
    /// Methode selbst. Danach in beiden Fällen AAfter (darf nil sein).</summary>
    procedure Fetch(const ARoot: string; const ACommit: TAtlasBreakingCommit; AWithDiff: Boolean;
      const ADone: TProc<TAtlasBreakingCommitContent>; const AAfter: TProc);
    /// <summary>Diff der Dateien AChanges des Commits AId im Repository ARoot; False, wenn eine nicht zu lesen
    /// ist.</summary>
    class function DiffOf(const AHistory: IAtlasVcsHistory; const ARoot, AId: string;
      const AChanges: TArray<TAtlasVcsChange>; out ALines: TArray<string>): TAtlasVcsOutcome; static;
    /// <summary>Diff der Datei AFile des Commits AId; bei Binärdateien nur der Kopf.</summary>
    class function FileDiff(const AHistory: IAtlasVcsHistory; const AId: string; const AFile: TAtlasVcsLogFile;
      out ALines: TArray<string>): TAtlasVcsOutcome; static;
  public
    /// <summary>AHooks: alle Felder gesetzt.</summary>
    constructor Create(const AHooks: TAtlasBreakingCommitHooks);
    /// <summary>Wartet auf laufende Abfragen; ihre Antworten verfallen.</summary>
    destructor Destroy; override;
    /// <summary>Dateien von ACommit im Repository ARoot zeigen.</summary>
    procedure Show(const ARoot: string; const ACommit: TAtlasBreakingCommit);
    /// <summary>Unterschiede von ACommit im Repository ARoot zeigen; AAfter, wenn ihr Fenster wieder zu ist oder der
    /// Commit nicht zu lesen war.</summary>
    procedure Compare(const ARoot: string; const ACommit: TAtlasBreakingCommit; const AAfter: TProc);
    /// <summary>Commit AId im Repository ARoot über AVcs lesen, mit AWithDiff auch die Unterschiede. Startet
    /// Prozesse: nur im Hintergrund.</summary>
    class function Read(const AVcs: IAtlasVersionControl; const ARoot, AId: string;
      AWithDiff: Boolean): TAtlasBreakingCommitContent; static;
  end;

implementation

uses
  System.Classes,
  System.Math,
  Atlas.Text.Diff,
  Atlas.Text.Lines,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Diagnostics.MainThread,
  Atlas.Plugin.Files.TextFile,
  Atlas.IDE.Tests.Testing.Internals.BreakingTexts;

/// <summary>Dateien AFiles des Commits ACommit als Fundstellen.</summary>
function EntriesOf(const ACommit: TAtlasBreakingCommit; const AFiles: TArray<string>): TArray<TAtlasResultEntry>;
var
  mIndex: Integer;
begin
  Result := nil;
  SetLength(Result, Length(AFiles));
  for mIndex := 0 to High(AFiles) do
  begin
    Result[mIndex] := TAtlasResultEntry.Create(AFiles[mIndex], 0, 0);
    Result[mIndex].Text := TAtlasBreakingStrings.Fmt(TAtlasBreakingTextId.CommitFile, [ACommit.ShortId]);
  end;
end;

/// <summary>Zeilen aus dem Inhalt ABytes; leer ohne Inhalt. ABinary: Der Inhalt ist kein Text.</summary>
function LinesOf(const ABytes: TBytes; var ABinary: Boolean): TArray<string>;
var
  mText: string;
begin
  Result := nil;
  if Length(ABytes) = 0 then
  begin
    Exit;
  end;
  mText := TAtlasTextFile.Decode(ABytes).Text;
  if mText.IndexOf(#0) >= 0 then
  begin
    ABinary := True;
    Exit;
  end;
  Result := TTextLines.SplitLines(mText);
end;

/// <summary>Arbeit AWork eines Threads; was sie nicht selbst fängt, meldet der Wächter.</summary>
function Guarded(const AWork: TProc): TProc;
begin
  Result :=
    procedure
    begin
      TAtlasGuard.Run(TAtlasFeature.Build, AWork);
    end;
end;

{ TAtlasIdeBreakingCommit }

constructor TAtlasIdeBreakingCommit.Create(const AHooks: TAtlasBreakingCommitHooks);
begin
  inherited Create;
  FHooks := AHooks;
  FWorkers := TAtlasWorkerSlot.Create(HInstance);
  FAlive := TAlive.Create;
  FAlive.Alive := True;
  FAliveRef := FAlive;
end;

destructor TAtlasIdeBreakingCommit.Destroy;
begin
  if FAlive <> nil then
  begin
    FAlive.Alive := False;
  end;
  FreeAndNil(FWorkers);
  FAliveRef := nil;
  inherited;
end;

procedure TAtlasIdeBreakingCommit.Fetch(const ARoot: string; const ACommit: TAtlasBreakingCommit;
  AWithDiff: Boolean; const ADone: TProc<TAtlasBreakingCommitContent>; const AAfter: TProc);
var
  mAlive: TAlive;
  mKeep: IInterface;
  mHooks: TAtlasBreakingCommitHooks;
  mRoot: string;
  mCommit: TAtlasBreakingCommit;
  mDone: TProc<TAtlasBreakingCommitContent>;
  mAfter: TProc;
begin
  mAlive := FAlive;
  mKeep := FAliveRef;
  mHooks := FHooks;
  mRoot := ARoot;
  mCommit := ACommit;
  mDone := ADone;
  mAfter := AAfter;
  FWorkers.Start(TThread.CreateAnonymousThread(Guarded(
    procedure
    var
      mContent: TAtlasBreakingCommitContent;
    begin
      mContent := Read(mHooks.VcsFor(mRoot), mRoot, mCommit.Id, AWithDiff);
      TAtlasMainThread.Queue(TAtlasFeature.Build,
        procedure
        begin
          // mKeep hält den Merker, bis der Hauptthread hier war.
          if (mKeep = nil) or not mAlive.Alive then
          begin
            Exit;
          end;
          if mContent.Outcome <> TAtlasVcsOutcome.Ok then
          begin
            mHooks.Say(TAtlasBreakingStrings.Fmt(TAtlasBreakingTextId.CommitFailed,
              [mCommit.ShortId, AtlasVcsOutcomeName(mContent.Outcome)]));
          end
          else
          begin
            mDone(mContent);
          end;
          if Assigned(mAfter) then
          begin
            mAfter();
          end;
        end);
    end)));
end;

procedure TAtlasIdeBreakingCommit.Show(const ARoot: string; const ACommit: TAtlasBreakingCommit);
var
  mCommit: TAtlasBreakingCommit;
begin
  mCommit := ACommit;
  Fetch(ARoot, ACommit, False,
    procedure(AContent: TAtlasBreakingCommitContent)
    begin
      FHooks.ShowFiles(TAtlasBreakingStrings.Fmt(TAtlasBreakingTextId.CommitTitle, [mCommit.ShortId,
        mCommit.Title]), EntriesOf(mCommit, AContent.Files));
    end, nil);
end;

procedure TAtlasIdeBreakingCommit.Compare(const ARoot: string; const ACommit: TAtlasBreakingCommit;
  const AAfter: TProc);
var
  mCommit: TAtlasBreakingCommit;
begin
  mCommit := ACommit;
  Fetch(ARoot, ACommit, True,
    procedure(AContent: TAtlasBreakingCommitContent)
    begin
      FHooks.ShowDiff(TAtlasBreakingStrings.Fmt(TAtlasBreakingTextId.CompareTitle, [mCommit.ShortId]),
        AContent.Diff);
    end, AAfter);
end;

class function TAtlasIdeBreakingCommit.Read(const AVcs: IAtlasVersionControl; const ARoot, AId: string;
  AWithDiff: Boolean): TAtlasBreakingCommitContent;
var
  mLocal: IAtlasVcsLocalWork;
  mHistory: IAtlasVcsHistory;
  mChanges: TArray<TAtlasVcsChange>;
  mIndex: Integer;
begin
  Result := Default(TAtlasBreakingCommitContent);
  Result.Outcome := TAtlasVcsOutcome.Failed;
  if not Supports(AVcs, IAtlasVcsLocalWork, mLocal) or not Supports(AVcs, IAtlasVcsHistory, mHistory) then
  begin
    Exit;
  end;
  Result.Outcome := mLocal.ChangesIn(AId, mChanges);
  if Result.Outcome <> TAtlasVcsOutcome.Ok then
  begin
    Exit;
  end;
  SetLength(Result.Files, Length(mChanges));
  for mIndex := 0 to High(mChanges) do
  begin
    Result.Files[mIndex] := mChanges[mIndex].Path;
  end;
  if AWithDiff then
  begin
    Result.Outcome := DiffOf(mHistory, ARoot, AId, mChanges, Result.Diff);
  end;
end;

class function TAtlasIdeBreakingCommit.DiffOf(const AHistory: IAtlasVcsHistory; const ARoot, AId: string;
  const AChanges: TArray<TAtlasVcsChange>; out ALines: TArray<string>): TAtlasVcsOutcome;
var
  mFile: TAtlasVcsLogFile;
  mLines: TArray<string>;
  mIndex: Integer;
begin
  ALines := nil;
  Result := TAtlasVcsOutcome.Ok;
  for mIndex := 0 to Min(High(AChanges), cMaxFiles - 1) do
  begin
    mFile := Default(TAtlasVcsLogFile);
    mFile.Path := AChanges[mIndex].Path;
    mFile.Kind := AChanges[mIndex].Kind;
    mFile.RepositoryPath := mFile.Path.Substring(IncludeTrailingPathDelimiter(ARoot).Length).Replace('\', '/');
    Result := FileDiff(AHistory, AId, mFile, mLines);
    if Result <> TAtlasVcsOutcome.Ok then
    begin
      ALines := nil;
      Exit;
    end;
    ALines := ALines + mLines + [''];
  end;
  if Length(AChanges) > cMaxFiles then
  begin
    ALines := ALines + [TAtlasBreakingStrings.Fmt(TAtlasBreakingTextId.CompareMore, [Length(AChanges) - cMaxFiles])];
  end;
end;

class function TAtlasIdeBreakingCommit.FileDiff(const AHistory: IAtlasVcsHistory; const AId: string;
  const AFile: TAtlasVcsLogFile; out ALines: TArray<string>): TAtlasVcsOutcome;
var
  mBefore, mAfter: TBytes;
  mOld, mNew: TArray<string>;
  mBinary: Boolean;
  mOldName, mNewName: string;
begin
  ALines := nil;
  Result := AHistory.ContentOf(AId, AFile, True, mBefore);
  if Result = TAtlasVcsOutcome.Ok then
  begin
    Result := AHistory.ContentOf(AId, AFile, False, mAfter);
  end;
  if Result <> TAtlasVcsOutcome.Ok then
  begin
    Exit;
  end;
  mBinary := False;
  mOld := LinesOf(mBefore, mBinary);
  mNew := LinesOf(mAfter, mBinary);
  mOldName := 'a/' + AFile.RepositoryPath;
  mNewName := 'b/' + AFile.RepositoryPath;
  if not mBinary then
  begin
    ALines := TTextDiff.Unified(mOldName, mNewName, mOld, mNew, cContextLines);
  end;
  if Length(ALines) = 0 then
  begin
    ALines := TArray<string>.Create('--- ' + mOldName, '+++ ' + mNewName);
  end;
end;

end.
