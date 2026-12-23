/// <summary>Vorschlag einer Commit-Nachricht aus den Änderungen seit dem letzten Commit (#2587).</summary>
/// <remarks>
/// Host-Rolle Core: Vorschlag einer Commit-Nachricht (#2587) für suggest_commit_message. Holt die nicht
/// übertragenen Änderungen über TVcsChanges (Git oder SVN nach vcs.provider): bei Git Index, Arbeitsverzeichnis und
/// neue Dateien gegenüber HEAD, bei SVN gegenüber BASE samt unversionierter Dateien. Je geänderter Datei liest es
/// den Text auf der Platte und den Stand davor (git show bzw. svn cat), bei umbenannten den unter dem alten Namen; den
/// Text baut Atlas.Common.CommitMessage.Text, für Git und SVN gleich. Gelöschte Dateien stehen mit ihrem letzten
/// Stand darin, unlesbare fehlen und stehen im Protokoll. Vor dem ersten Commit ist alles neu.
/// SuggestSplit schlägt eine Aufteilung in Commits vor (#2589, Core.CommitSplit), ohne etwas zu übernehmen.</remarks>
unit Core.CommitMessage;

interface

uses
  Atlas.Common.Configuration.Contract,
  Atlas.Common.CommitMessage.Symbols,
  Atlas.Common.Logging.Contract,
  Core.CommitSplit.Source,
  Core.VersionControlChanges;

type
  /// <summary>Vorschlag einer Commit-Nachricht über git bzw. svn.</summary>
  TCoreCommitMessage = class
  private
    /// <summary>Git oder SVN zu AWorkingDir nach den Einstellungen vcs.*, noch nicht geladen; der Aufrufer gibt es
    /// frei.</summary>
    class function Detected(const AAccess: TCoreVcsAccess; const ASettings: TServerSettings;
      const AWorkingDir: string): TVcsChanges; static;
    /// <summary>Nicht übertragene Änderungen der Arbeitskopie zu AWorkingDir, geladen; der Aufrufer gibt sie frei.
    /// </summary>
    class function Loaded(const AAccess: TCoreVcsAccess; const ASettings: TServerSettings;
      const AWorkingDir: string): TVcsChanges; static;
  public const
    /// <summary>Verglichener Stand bei Git; SVN vergleicht ohne eigene Basis immer mit BASE.</summary>
    cHeadRef = 'HEAD';
  public
    /// <summary>Geänderte, neue, umbenannte und gelöschte Dateien aus AChanges (nach Load), die für die Nachricht
    /// zählen, mit dem Text auf der Platte und dem Stand davor; unlesbare Dateien fehlen, ALogger (nil erlaubt) nennt
    /// sie.</summary>
    class function Files(AChanges: TVcsChanges; const ALogger: ILogger): TArray<TCommitFile>; static;
    /// <summary>Nachricht mit dem Titel ATitle zu allen nicht übertragenen Änderungen der Arbeitskopie zu
    /// AWorkingDir; EVcsChanges ohne Arbeitskopie. ALogger nennt Dateien, die sich nicht lesen ließen.</summary>
    class function Suggest(const AAccess: TCoreVcsAccess; const ASettings: TServerSettings;
      const AWorkingDir, ATitle: string; const ALogger: ILogger = nil): string; overload; static;
    /// <summary>Wie oben; AFiles nennt die Dateien, aus denen die Nachricht entstand, umbenannte auch mit dem alten
    /// Namen.</summary>
    class function Suggest(const AAccess: TCoreVcsAccess; const ASettings: TServerSettings;
      const AWorkingDir, ATitle: string; out AFiles: TArray<string>; const ALogger: ILogger = nil): string; overload;
      static;
    /// <summary>Nicht übertragene Änderungen der Arbeitskopie zu AWorkingDir für die Aufteilung in Commits (#2589).
    /// EVcsChanges ohne Arbeitskopie, bei ungelösten Konflikten oder wenn das Lesen länger dauert als ALimitMs (0: ohne
    /// Grenze).</summary>
    class function LoadSplit(const AAccess: TCoreVcsAccess; const ASettings: TServerSettings;
      const AWorkingDir: string; ALimitMs: Integer = 0): TCommitSplitState; static;
    /// <summary>Vorschlag, die nicht übertragenen Änderungen der Arbeitskopie zu AWorkingDir in Commits
    /// aufzuteilen (#2589), als Text von TCommitSplit; übernommen wird nichts. EVcsChanges ohne Arbeitskopie.
    /// </summary>
    class function SuggestSplit(const AAccess: TCoreVcsAccess; const ASettings: TServerSettings;
      const AWorkingDir: string): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.CommitMessage.Text,
  Atlas.Common.History.ChangedFiles,
  Atlas.Text.LogMarks,
  Core.Bootstrap,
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
  // Ohne den Stand davor stünde die ganze Datei als neu da.
  Result := TCoreBootstrap.ReadSourceText(AItem.Path, mNew) and (mHasOld or (AItem.Kind = TChangedFileKind.Added));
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

class function TCoreCommitMessage.Detected(const AAccess: TCoreVcsAccess; const ASettings: TServerSettings;
  const AWorkingDir: string): TVcsChanges;
begin
  Result := TVcsChanges.Detect(AAccess, AWorkingDir, ASettings.VcsProvider, ASettings.VcsGitPath,
    ASettings.VcsSvnPath, ASettings.VcsTimeoutSeconds);
end;

class function TCoreCommitMessage.Loaded(const AAccess: TCoreVcsAccess; const ASettings: TServerSettings;
  const AWorkingDir: string): TVcsChanges;
begin
  Result := Detected(AAccess, ASettings, AWorkingDir);
  try
    // Wie die Tests beim Speichern (#1775): gegenüber dem letzten Commit, nicht Übertragenes und neue Dateien
    // eingeschlossen; die geänderten Zeilen bestimmen die Aufrufer aus beiden Ständen.
    if (Result is TGitChanges) and not TGitChanges(Result).HasCommit then
    begin
      Result.Load(TGitChanges.cEmptyTree, False, True, True, False);
    end
    else
    begin
      Result.Load(cHeadRef, True, True, True, False);
    end;
  except
    Result.Free;
    raise;
  end;
end;

class function TCoreCommitMessage.Files(AChanges: TVcsChanges; const ALogger: ILogger): TArray<TCommitFile>;
var
  mItem: TChangedFile;
  mFile: TCommitFile;
begin
  Result := nil;
  for mItem in AChanges.Items do
  begin
    // Andere Dateien (Doku, Ressourcen) trügen nichts bei: nicht lesen.
    if not TCommitMessage.Concerns(mItem.Path) then
    begin
      Continue;
    end;
    if TryCommitFile(AChanges, mItem, mFile) then
    begin
      Result := Result + [mFile];
    end
    else if ALogger <> nil then
    begin
      ALogger.Warning(Format('Commit-Nachricht: %s nicht lesbar, fehlt im Vorschlag', // german-ok: Protokoll
        [TLogMarks.Path(ExtractFileName(mItem.Path))]));
    end;
  end;
end;

class function TCoreCommitMessage.Suggest(const AAccess: TCoreVcsAccess; const ASettings: TServerSettings;
  const AWorkingDir, ATitle: string; const ALogger: ILogger): string;
var
  mFiles: TArray<string>;
begin
  Result := Suggest(AAccess, ASettings, AWorkingDir, ATitle, mFiles, ALogger);
end;

class function TCoreCommitMessage.Suggest(const AAccess: TCoreVcsAccess; const ASettings: TServerSettings;
  const AWorkingDir, ATitle: string; out AFiles: TArray<string>; const ALogger: ILogger): string;
var
  mChanges: TVcsChanges;
  mFiles: TArray<TCommitFile>;
begin
  mChanges := Loaded(AAccess, ASettings, AWorkingDir);
  try
    mFiles := Files(mChanges, ALogger);
  finally
    mChanges.Free;
  end;
  AFiles := NamesOf(mFiles);
  Result := TCommitMessage.Build(ATitle, mFiles);
end;

class function TCoreCommitMessage.LoadSplit(const AAccess: TCoreVcsAccess; const ASettings: TServerSettings;
  const AWorkingDir: string; ALimitMs: Integer): TCommitSplitState;
var
  mChanges: TVcsChanges;
begin
  mChanges := Detected(AAccess, ASettings, AWorkingDir);
  try
    Result := TCommitSplitSource.Load(mChanges, ALimitMs);
  finally
    mChanges.Free;
  end;
end;

class function TCoreCommitMessage.SuggestSplit(const AAccess: TCoreVcsAccess; const ASettings: TServerSettings;
  const AWorkingDir: string): string;
var
  mState: TCommitSplitState;
begin
  mState := LoadSplit(AAccess, ASettings, AWorkingDir);
  Result := TCommitSplit.Text(TCommitSplit.Propose(mState.Input), mState.Input, AWorkingDir);
end;

end.
