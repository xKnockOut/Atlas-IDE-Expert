/// <summary>Vorschlag einer Commit-Nachricht aus den Änderungen seit dem letzten Commit (#2587).</summary>
/// <remarks>
/// Host-Rolle Core: Vorschlag einer Commit-Nachricht (#2587) für suggest_commit_message. Holt die nicht
/// übertragenen Änderungen über TVcsChanges (Git oder SVN nach vcs.provider): bei Git Index, Arbeitsverzeichnis und
/// neue Dateien gegenüber HEAD, bei SVN gegenüber BASE samt unversionierter Dateien. Je geänderter Datei liest es
/// den Text auf der Platte und den Stand davor (Git gebündelt, SVN Datei für Datei), bei umbenannten den unter dem
/// alten Namen; den Text baut Atlas.Common.CommitMessage.Text, für Git und SVN gleich. Gelöschte Dateien stehen mit
/// ihrem letzten Stand darin, unlesbare fehlen und stehen im Protokoll. Vor dem ersten Commit ist alles neu.
/// SuggestSplit schlägt eine Aufteilung in Commits vor (#2589, Core.CommitSplit), ohne etwas zu übernehmen.</remarks>
unit Core.CommitMessage;

interface

uses
  Atlas.Common.Configuration.Contract,
  Atlas.Common.CommitMessage.Progress,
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
    /// sie. AStep (nil erlaubt) hört, wie viele gelesen sind.</summary>
    class function Files(AChanges: TVcsChanges; const ALogger: ILogger;
      const AStep: TCommitStep = nil): TArray<TCommitFile>; static;
    /// <summary>Nachricht mit dem Titel ATitle zu allen nicht übertragenen Änderungen der Arbeitskopie zu
    /// AWorkingDir; EVcsChanges ohne Arbeitskopie. ALogger nennt Dateien, die sich nicht lesen ließen.</summary>
    class function Suggest(const AAccess: TCoreVcsAccess; const ASettings: TServerSettings;
      const AWorkingDir, ATitle: string; const ALogger: ILogger = nil): string; overload; static;
    /// <summary>Wie oben; AFiles nennt die Dateien, aus denen die Nachricht entstand, umbenannte auch mit dem alten
    /// Namen. AStep (nil erlaubt) hört, wie weit es ist; seine Ausnahme bricht ab.</summary>
    class function Suggest(const AAccess: TCoreVcsAccess; const ASettings: TServerSettings;
      const AWorkingDir, ATitle: string; out AFiles: TArray<string>; const ALogger: ILogger = nil;
      const AStep: TCommitStep = nil): string; overload; static;
    /// <summary>Nicht übertragene Änderungen der Arbeitskopie zu AWorkingDir für die Aufteilung in Commits (#2589).
    /// EVcsChanges ohne Arbeitskopie und bei ungelösten Konflikten. AStep wie bei Suggest.</summary>
    class function LoadSplit(const AAccess: TCoreVcsAccess; const ASettings: TServerSettings;
      const AWorkingDir: string; const AStep: TCommitStep = nil): TCommitSplitState; static;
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

/// <summary>Nur verschoben? Dann genügt der Name, beide Stände sind gleich.</summary>
function IsMoveOnly(const AItem: TChangedFile): Boolean;
begin
  Result := (AItem.Kind = TChangedFileKind.Moved) and AItem.Same;
end;

/// <summary>Stände der Dateien AItems vor der Änderung, bei umbenannten unter dem alten Namen; nicht vorhanden bei
/// neuen, nur verschobenen und nicht lesbaren.</summary>
function OldTextsOf(AChanges: TVcsChanges; const AItems: TArray<TChangedFile>;
  const AStep: TCommitStep): TArray<TVcsBaseText>;
var
  mPaths: TArray<string>;
  mPlaces: TArray<Integer>;
  mIndex: Integer;
  mTexts: TArray<TVcsBaseText>;
begin
  mPaths := nil;
  mPlaces := nil;
  for mIndex := 0 to High(AItems) do
  begin
    // Neue Dateien nicht erst suchen: Zu einer Kopie (svn copy) nennt svn sonst den Stand der Vorlage.
    if (AItems[mIndex].Kind <> TChangedFileKind.Added) and not IsMoveOnly(AItems[mIndex]) then
    begin
      mPlaces := mPlaces + [mIndex];
      if AItems[mIndex].Kind = TChangedFileKind.Moved then
      begin
        mPaths := mPaths + [AItems[mIndex].OldPath];
      end
      else
      begin
        mPaths := mPaths + [AItems[mIndex].Path];
      end;
    end;
  end;
  mTexts := AChanges.BaseTexts(mPaths, AStep);
  Result := nil;
  SetLength(Result, Length(AItems));
  for mIndex := 0 to High(mPlaces) do
  begin
    Result[mPlaces[mIndex]] := mTexts[mIndex];
  end;
end;

/// <summary>AItem mit dem Stand AOld davor und dem auf der Platte in AFile; False, wenn die Datei nicht lesbar ist.
/// </summary>
function TryCommitFile(const AItem: TChangedFile; const AOld: TVcsBaseText; out AFile: TCommitFile): Boolean;
var
  mNew: string;
begin
  AFile := Default(TCommitFile);
  if IsMoveOnly(AItem) then
  begin
    AFile := TCommitFile.Moved(AItem.OldPath, AItem.Path, '', '');
    Exit(True);
  end;
  if AItem.Kind = TChangedFileKind.Removed then
  begin
    AFile := TCommitFile.Removed(AItem.Path, AOld.Text);
    Exit(AOld.Found);
  end;
  // Ohne den Stand davor stünde die ganze Datei als neu da.
  Result := TCoreBootstrap.ReadSourceText(AItem.Path, mNew) and (AOld.Found or (AItem.Kind = TChangedFileKind.Added));
  if not AOld.Found then
  begin
    AFile := TCommitFile.Added(AItem.Path, mNew);
  end
  else if AItem.Kind = TChangedFileKind.Moved then
  begin
    AFile := TCommitFile.Moved(AItem.OldPath, AItem.Path, AOld.Text, mNew);
  end
  else
  begin
    AFile := TCommitFile.Changed(AItem.Path, AOld.Text, mNew);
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

class function TCoreCommitMessage.Files(AChanges: TVcsChanges; const ALogger: ILogger;
  const AStep: TCommitStep): TArray<TCommitFile>;
var
  mItem: TChangedFile;
  mItems: TArray<TChangedFile>;
  mOld: TArray<TVcsBaseText>;
  mFile: TCommitFile;
  mIndex: Integer;
begin
  mItems := nil;
  for mItem in AChanges.Items do
  begin
    // Andere Dateien (Doku, Ressourcen) trügen nichts bei: nicht lesen.
    if TCommitMessage.Concerns(mItem.Path) then
    begin
      mItems := mItems + [mItem];
    end;
  end;
  mOld := OldTextsOf(AChanges, mItems, AStep);
  Result := nil;
  for mIndex := 0 to High(mItems) do
  begin
    if TryCommitFile(mItems[mIndex], mOld[mIndex], mFile) then
    begin
      Result := Result + [mFile];
    end
    else if ALogger <> nil then
    begin
      ALogger.Warning(Format('Commit-Nachricht: %s nicht lesbar, fehlt im Vorschlag', // german-ok: Protokoll
        [TLogMarks.Path(ExtractFileName(mItems[mIndex].Path))]));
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
  const AWorkingDir, ATitle: string; out AFiles: TArray<string>; const ALogger: ILogger;
  const AStep: TCommitStep): string;
var
  mChanges: TVcsChanges;
  mFiles: TArray<TCommitFile>;
begin
  mChanges := Loaded(AAccess, ASettings, AWorkingDir);
  try
    mFiles := Files(mChanges, ALogger, AStep);
  finally
    mChanges.Free;
  end;
  AFiles := NamesOf(mFiles);
  Result := TCommitMessage.Build(ATitle, mFiles, AStep);
end;

class function TCoreCommitMessage.LoadSplit(const AAccess: TCoreVcsAccess; const ASettings: TServerSettings;
  const AWorkingDir: string; const AStep: TCommitStep): TCommitSplitState;
var
  mChanges: TVcsChanges;
begin
  mChanges := Detected(AAccess, ASettings, AWorkingDir);
  try
    Result := TCommitSplitSource.Load(mChanges, AStep);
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
