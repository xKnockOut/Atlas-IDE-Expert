/// <summary>Vorschlag einer Commit-Nachricht aus den Änderungen seit dem letzten Commit (#2587).</summary>
/// <remarks>
/// Host-Rolle Core: Vorschlag einer Commit-Nachricht (#2587) für suggest_commit_message. Holt die nicht
/// übertragenen Änderungen über TVcsChanges (Git oder SVN nach vcs.provider): bei Git Index, Arbeitsverzeichnis und
/// neue Dateien gegenüber HEAD, bei SVN gegenüber BASE samt unversionierter Dateien. Je geänderter Datei liest es
/// den Text auf der Platte und den Stand davor (git show bzw. svn cat); den Text baut
/// Atlas.Common.CommitMessage.Text, für Git und SVN gleich. Gelöschte Dateien stehen mit ihrem letzten Stand darin,
/// unlesbare fehlen. SuggestSplit schlägt aus denselben Änderungen eine Aufteilung in Commits vor (#2589,
/// Core.CommitSplit), ohne etwas zu übernehmen.</remarks>
unit Core.CommitMessage;

interface

uses
  Atlas.Common.Configuration.Contract,
  Atlas.Common.CommitMessage.Symbols,
  Core.VersionControlChanges;

type
  /// <summary>Vorschlag einer Commit-Nachricht über git bzw. svn.</summary>
  TCoreCommitMessage = class
  private
    /// <summary>Nicht übertragene Änderungen der Arbeitskopie zu AWorkingDir, geladen; der Aufrufer gibt sie frei.
    /// </summary>
    class function Loaded(const AAccess: TCoreVcsAccess; const ASettings: TServerSettings;
      const AWorkingDir: string): TVcsChanges; static;
  public const
    /// <summary>Verglichener Stand bei Git; SVN vergleicht ohne eigene Basis immer mit BASE.</summary>
    cHeadRef = 'HEAD';
  public
    /// <summary>Geänderte, neue und gelöschte Dateien aus AChanges (nach Load), die für die Nachricht zählen, mit
    /// dem Text auf der Platte und dem Stand davor; unlesbare Dateien fehlen.</summary>
    class function Files(AChanges: TVcsChanges): TArray<TCommitFile>; static;
    /// <summary>Nachricht mit dem Titel ATitle zu allen nicht übertragenen Änderungen der Arbeitskopie zu
    /// AWorkingDir; EVcsChanges ohne Arbeitskopie.</summary>
    class function Suggest(const AAccess: TCoreVcsAccess; const ASettings: TServerSettings;
      const AWorkingDir, ATitle: string): string; static;
    /// <summary>Vorschlag, die nicht übertragenen Änderungen der Arbeitskopie zu AWorkingDir in Commits
    /// aufzuteilen (#2589), als Text von TCommitSplit; übernommen wird nichts. EVcsChanges ohne Arbeitskopie.
    /// </summary>
    class function SuggestSplit(const AAccess: TCoreVcsAccess; const ASettings: TServerSettings;
      const AWorkingDir: string): string; static;
  end;

implementation

uses
  Atlas.Common.CommitMessage.Text,
  Atlas.Text.Lines,
  Core.Bootstrap,
  Core.BreakingChange.Blocks,
  Core.CommitSplit;

/// <summary>Alle geänderten Dateien aus AChanges (nach Load) als Zeilen beider Stände; gelöschte ohne neue, neue
/// ohne alte Zeilen. Dateien ohne lesbaren Stand fehlen.</summary>
function SplitFiles(AChanges: TVcsChanges): TArray<TBreakingChangeFile>;
var
  mPath, mNew, mOld: string;
  mFile: TBreakingChangeFile;
  mHasNew, mHasOld: Boolean;
begin
  Result := nil;
  for mPath in AChanges.Files do
  begin
    mHasNew := TCoreBootstrap.ReadSourceText(mPath, mNew);
    mHasOld := AChanges.BaseText(mPath, mOld);
    if not mHasNew and not mHasOld then
    begin
      Continue;
    end;
    mFile := Default(TBreakingChangeFile);
    mFile.Path := mPath;
    // Ohne Zeilenumbruch am Ende: BaseText liest den Stand zeilenweise und verliert ihn, sonst wäre das Dateiende
    // ein Block.
    if mHasOld then
    begin
      mFile.OldLines := TTextLines.SplitLikeStrings(mOld);
    end;
    if mHasNew then
    begin
      mFile.NewLines := TTextLines.SplitLikeStrings(mNew);
    end;
    Result := Result + [mFile];
  end;
end;

{ TCoreCommitMessage }

class function TCoreCommitMessage.Loaded(const AAccess: TCoreVcsAccess; const ASettings: TServerSettings;
  const AWorkingDir: string): TVcsChanges;
begin
  Result := TVcsChanges.Detect(AAccess, AWorkingDir, ASettings.VcsProvider, ASettings.VcsGitPath,
    ASettings.VcsSvnPath, ASettings.VcsTimeoutSeconds);
  try
    // Wie die Tests beim Speichern (#1775): gegenüber dem letzten Commit, nicht Übertragenes und neue Dateien
    // eingeschlossen; die geänderten Zeilen bestimmen die Aufrufer aus beiden Ständen.
    Result.Load(cHeadRef, True, True, True, False);
  except
    Result.Free;
    raise;
  end;
end;

class function TCoreCommitMessage.Files(AChanges: TVcsChanges): TArray<TCommitFile>;
var
  mFile, mNew, mOld: string;
begin
  Result := nil;
  for mFile in AChanges.Files do
  begin
    // Andere Dateien (Doku, Ressourcen) trügen nichts bei: nicht lesen.
    if not TCommitMessage.Concerns(mFile) or not TCoreBootstrap.ReadSourceText(mFile, mNew) then
    begin
      Continue;
    end;
    if AChanges.BaseText(mFile, mOld) then
    begin
      Result := Result + [TCommitFile.Changed(mFile, mOld, mNew)];
    end
    else
    begin
      Result := Result + [TCommitFile.Added(mFile, mNew)];
    end;
  end;
  for mFile in AChanges.RemovedFiles do
  begin
    if TCommitMessage.Concerns(mFile) and AChanges.BaseText(mFile, mOld) then
    begin
      Result := Result + [TCommitFile.Removed(mFile, mOld)];
    end;
  end;
end;

class function TCoreCommitMessage.Suggest(const AAccess: TCoreVcsAccess; const ASettings: TServerSettings;
  const AWorkingDir, ATitle: string): string;
var
  mChanges: TVcsChanges;
begin
  mChanges := Loaded(AAccess, ASettings, AWorkingDir);
  try
    Result := TCommitMessage.Build(ATitle, Files(mChanges));
  finally
    mChanges.Free;
  end;
end;

class function TCoreCommitMessage.SuggestSplit(const AAccess: TCoreVcsAccess; const ASettings: TServerSettings;
  const AWorkingDir: string): string;
var
  mChanges: TVcsChanges;
  mFiles: TArray<TBreakingChangeFile>;
  mBlocks: TArray<TBreakingChangeBlock>;
begin
  mChanges := Loaded(AAccess, ASettings, AWorkingDir);
  try
    mFiles := SplitFiles(mChanges);
  finally
    mChanges.Free;
  end;
  mBlocks := TBreakingChangeBlocks.Split(mFiles);
  Result := TCommitSplit.Text(TCommitSplit.Propose(mFiles, mBlocks), mFiles, mBlocks, AWorkingDir);
end;

end.
