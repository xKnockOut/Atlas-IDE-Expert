/// <summary>Vorschlag einer Commit-Nachricht aus den Änderungen seit dem letzten Commit (#2587).</summary>
/// <remarks>
/// Host-Rolle Core: Vorschlag einer Commit-Nachricht (#2587) für suggest_commit_message. Holt die nicht
/// übertragenen Änderungen über TVcsChanges (Git oder SVN nach vcs.provider): bei Git Index, Arbeitsverzeichnis und
/// neue Dateien gegenüber HEAD, bei SVN gegenüber BASE samt unversionierter Dateien. Je geänderter Datei liest es
/// den Text auf der Platte und den Stand davor (git show bzw. svn cat), bei umbenannten den unter dem alten Namen; den
/// Text baut Atlas.Common.CommitMessage.Text, für Git und SVN gleich. Gelöschte Dateien stehen mit ihrem letzten
/// Stand darin, unlesbare fehlen. SuggestSplit schlägt aus denselben Änderungen eine Aufteilung in Commits vor (#2589,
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
    /// <summary>Geänderte, neue, umbenannte und gelöschte Dateien aus AChanges (nach Load), die für die Nachricht
    /// zählen, mit dem Text auf der Platte und dem Stand davor; unlesbare Dateien fehlen.</summary>
    class function Files(AChanges: TVcsChanges): TArray<TCommitFile>; static;
    /// <summary>Nachricht mit dem Titel ATitle zu allen nicht übertragenen Änderungen der Arbeitskopie zu
    /// AWorkingDir; EVcsChanges ohne Arbeitskopie.</summary>
    class function Suggest(const AAccess: TCoreVcsAccess; const ASettings: TServerSettings;
      const AWorkingDir, ATitle: string): string; overload; static;
    /// <summary>Wie oben; AFiles nennt die Dateien, aus denen die Nachricht entstand, umbenannte auch mit dem alten
    /// Namen.</summary>
    class function Suggest(const AAccess: TCoreVcsAccess; const ASettings: TServerSettings;
      const AWorkingDir, ATitle: string; out AFiles: TArray<string>): string; overload; static;
    /// <summary>Vorschlag, die nicht übertragenen Änderungen der Arbeitskopie zu AWorkingDir in Commits
    /// aufzuteilen (#2589), als Text von TCommitSplit; übernommen wird nichts. EVcsChanges ohne Arbeitskopie.
    /// </summary>
    class function SuggestSplit(const AAccess: TCoreVcsAccess; const ASettings: TServerSettings;
      const AWorkingDir: string): string; static;
  end;

implementation

uses
  Atlas.Common.CommitMessage.Text,
  Atlas.Common.History.ChangedFiles,
  Atlas.Text.Lines,
  Core.Bootstrap,
  Core.BreakingChange.Blocks,
  Core.CommitSplit;

/// <summary>Stand der Datei AItem vor der Änderung, bei umbenannten unter dem alten Namen; False bei neuen und nicht
/// lesbaren.</summary>
function OldTextOf(AChanges: TVcsChanges; const AItem: TChangedFile; out AText: string): Boolean;
var
  mPath: string;
begin
  AText := '';
  mPath := AItem.Path;
  if AItem.Kind = TChangedFileKind.Moved then
  begin
    mPath := AItem.OldPath;
  end;
  // Neue Dateien nicht erst suchen: Zu einer Kopie (svn copy) nennt svn sonst den Stand der Vorlage.
  Result := (AItem.Kind <> TChangedFileKind.Added) and AChanges.BaseText(mPath, AText);
end;

/// <summary>Alle geänderten Dateien aus AChanges (nach Load) als Zeilen beider Stände; neue ohne alte Zeilen.
/// Gelöschte Dateien und solche ohne lesbaren Stand fehlen.</summary>
function SplitFiles(AChanges: TVcsChanges): TArray<TBreakingChangeFile>;
var
  mItem: TChangedFile;
  mNew, mOld: string;
  mFile: TBreakingChangeFile;
  mHasNew, mHasOld: Boolean;
begin
  Result := nil;
  for mItem in AChanges.Items do
  begin
    if mItem.Kind = TChangedFileKind.Removed then
    begin
      Continue;
    end;
    mHasNew := TCoreBootstrap.ReadSourceText(mItem.Path, mNew);
    mHasOld := OldTextOf(AChanges, mItem, mOld);
    if not mHasNew and not mHasOld then
    begin
      Continue;
    end;
    mFile := Default(TBreakingChangeFile);
    mFile.Path := mItem.Path;
    // Ohne Zeilenumbruch am Ende: Nur er allein geändert soll kein Block sein.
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

/// <summary>AItem aus AChanges mit beiden Ständen in AFile; False, wenn die Datei nicht lesbar ist.</summary>
function TryCommitFile(AChanges: TVcsChanges; const AItem: TChangedFile; out AFile: TCommitFile): Boolean;
var
  mNew, mOld: string;
  mHasOld: Boolean;
begin
  AFile := Default(TCommitFile);
  // Nur verschoben: Der Name genügt, beide Stände sind gleich.
  if (AItem.Kind = TChangedFileKind.Moved) and AItem.Same then
  begin
    AFile := TCommitFile.Moved(AItem.OldPath, AItem.Path, '', '');
    Exit(True);
  end;
  mHasOld := OldTextOf(AChanges, AItem, mOld);
  if AItem.Kind = TChangedFileKind.Removed then
  begin
    AFile := TCommitFile.Removed(AItem.Path, mOld);
    Exit(mHasOld);
  end;
  Result := TCoreBootstrap.ReadSourceText(AItem.Path, mNew);
  if not mHasOld then
  begin
    AFile := TCommitFile.Added(AItem.Path, mNew);
  end
  else if AItem.Kind = TChangedFileKind.Moved then
  begin
    AFile := TCommitFile.Moved(AItem.OldPath, AItem.Path, mOld, mNew);
  end
  else
  begin
    AFile := TCommitFile.Changed(AItem.Path, mOld, mNew);
  end;
end;

/// <summary>Namen der Dateien AFiles, umbenannte auch mit dem alten.</summary>
function NamesOf(const AFiles: TArray<TCommitFile>): TArray<string>;
var
  mFile: TCommitFile;
begin
  Result := nil;
  for mFile in AFiles do
  begin
    Result := Result + [mFile.FileName];
    if mFile.OldFileName <> '' then
    begin
      Result := Result + [mFile.OldFileName];
    end;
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
  mItem: TChangedFile;
  mFile: TCommitFile;
begin
  Result := nil;
  for mItem in AChanges.Items do
  begin
    // Andere Dateien (Doku, Ressourcen) trügen nichts bei: nicht lesen.
    if TCommitMessage.Concerns(mItem.Path) and TryCommitFile(AChanges, mItem, mFile) then
    begin
      Result := Result + [mFile];
    end;
  end;
end;

class function TCoreCommitMessage.Suggest(const AAccess: TCoreVcsAccess; const ASettings: TServerSettings;
  const AWorkingDir, ATitle: string): string;
var
  mFiles: TArray<string>;
begin
  Result := Suggest(AAccess, ASettings, AWorkingDir, ATitle, mFiles);
end;

class function TCoreCommitMessage.Suggest(const AAccess: TCoreVcsAccess; const ASettings: TServerSettings;
  const AWorkingDir, ATitle: string; out AFiles: TArray<string>): string;
var
  mChanges: TVcsChanges;
  mFiles: TArray<TCommitFile>;
begin
  mChanges := Loaded(AAccess, ASettings, AWorkingDir);
  try
    mFiles := Files(mChanges);
  finally
    mChanges.Free;
  end;
  AFiles := NamesOf(mFiles);
  Result := TCommitMessage.Build(ATitle, mFiles);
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
