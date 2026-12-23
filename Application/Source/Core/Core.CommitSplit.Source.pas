/// <summary>Nicht übertragene Änderungen für die Aufteilung in Commits laden (#2589).</summary>
/// <remarks>
/// Host-Rolle Core. Git: aus git status je Datei bis zu zwei Einträge, zuerst HEAD gegen Index (schon ausgewählt), dann
/// Index gegen Platte; die Stände kommen als Bytes aus git show. SVN: BASE gegen Platte (TVcsChanges.Items). Dateien
/// mit einem Nullzeichen im Text gelten als binär und haben keine Zeilen, ebenso Submodule; Ordner mit eigenem
/// Repository und Submodule, in denen nur Dateien geändert sind, fehlen. Passen die Blöcke nicht zu den Bytes beider
/// Stände (andere Kodierung, BOM, Filter von Git), zählt die Datei als Ganzes: Aus ihren Zeilen ließe sich kein Stand
/// dazwischen bauen. Ein Stand, der sich nicht lesen lässt, fehlt in der Datei; beim Anlegen der Commits fällt das
/// auf, weil dort die Bytes noch einmal verglichen werden. Eine Datei auf der Platte, die sich nicht öffnen lässt,
/// verhindert dagegen den Vorschlag; die Meldung nennt sie.
/// Weggelassen sind Dateien, die git status nennt, obwohl git nichts zu übertragen hat: nur andere Zeilenenden mit
/// core.autocrlf, vorgemerkte (git add -N) und wieder gelöschte. Unter SVN fehlen Ordner; ihre Dateien stehen einzeln
/// da. Dateien über cMaxTextBytes zählen als Ganzes und werden nicht dekodiert.</remarks>
unit Core.CommitSplit.Source;

interface

uses
  Atlas.VersionControl.Repository.Contract,
  Core.CommitSplit,
  Core.VersionControlChanges;

type
  /// <summary>Geladene Änderungen einer Arbeitskopie.</summary>
  TCommitSplitState = record
    /// <summary>Git oder SVN.</summary>
    Kind: TAtlasVcsKind;
    /// <summary>Wurzel der Arbeitskopie.</summary>
    Root: string;
    /// <summary>Dateien und Blöcke.</summary>
    Input: TCommitSplitInput;
    /// <summary>Kennung aller Stände: gleich, solange sich nichts geändert hat.</summary>
    Stamp: string;
    /// <summary>Kennung des ausgewählten Teils (IAtlasVcsStaging.StagedStamp); '' unter SVN und vor dem ersten Commit.
    /// </summary>
    StagedStamp: string;
  end;

  /// <summary>Lädt die Änderungen.</summary>
  TCommitSplitSource = class
  public const
    /// <summary>Größere Dateien zählen nur als Ganzes.</summary>
    cMaxTextBytes = 5 * 1024 * 1024;
  public
    /// <summary>Änderungen der Arbeitskopie zu AChanges (vor Load). EVcsChanges, wenn git bzw. svn scheitert, eine
    /// Datei einen ungelösten Konflikt hat oder sich nicht lesen lässt oder das Lesen länger dauert als ALimitMs (0:
    /// ohne Grenze).</summary>
    class function Load(AChanges: TVcsChanges; ALimitMs: Integer = 0): TCommitSplitState; static;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.Hash,
  System.Diagnostics,
  System.Generics.Collections,
  Atlas.Common.Documents.FileEncoding,
  Atlas.Common.History.ChangedFiles,
  Atlas.Common.Localization.Texts,
  Atlas.Text.Lines,
  Atlas.VersionControl.Repository.CommitSplit,
  Atlas.VersionControl.Repository.Contract.CommitSplit,
  Atlas.VersionControl.Repository.Contract.Staging,
  Core.BreakingChange.Blocks;

type
{$SCOPEDENUMS ON}
  /// <summary>Texte der Meldungen.</summary>
  TCommitSplitSourceText = (Conflict, StatusFailed, Unreadable, TooSlow);
{$SCOPEDENUMS OFF}

const
  cTexts: array[TCommitSplitSourceText] of TAtlasText = (
    (De: '%s hat einen ungelösten Konflikt; erst danach lassen sich die Änderungen aufteilen';
     En: '%s has an unresolved conflict; resolve it before splitting the changes'),
    (De: 'git status ist fehlgeschlagen'; En: 'git status failed'),
    (De: '%s lässt sich nicht lesen, vielleicht hält ein anderes Programm die Datei offen';
     En: '%s cannot be read, another program may be keeping it open'),
    (De: 'Das Zeitlimit des Servers (requestTimeoutMs) reichte nur für %d von %d geänderten Dateien';
     En: 'The time limit of the server (requestTimeoutMs) was enough for only %d of %d changed files'));
  /// <summary>Verglichener Stand von SVN ohne eigene Basis; Git liest HEAD.</summary>
  cHeadRef = 'HEAD';

type
  /// <summary>Zeitgrenze für das Lesen der Dateien.</summary>
  TLoadLimit = record
    /// <summary>Läuft seit Beginn des Ladens.</summary>
    Watch: TStopwatch;
    /// <summary>Erlaubte Dauer; 0: ohne Grenze.</summary>
    LimitMs: Integer;
    /// <summary>EVcsChanges, wenn die Grenze überschritten ist und erst ADone von ATotal Dateien gelesen sind.
    /// </summary>
    procedure Check(ADone, ATotal: Integer);
  end;

  /// <summary>Beide Stände einer Datei als Text.</summary>
  TSplitTexts = record
    /// <summary>Pfade; Zeilen setzt FileOf.</summary>
    Entry: TBreakingChangeFile;
    /// <summary>Ausgangsstand; nur mit HasOld.</summary>
    Old: string;
    /// <summary>Neuer Stand; nur mit HasNew.</summary>
    New: string;
    /// <summary>Bytes zu Old.</summary>
    OldBytes: TBytes;
    /// <summary>Bytes zu New.</summary>
    NewBytes: TBytes;
    /// <summary>Kennung des Standes auf der Platte; '' im Index und ohne die Datei.</summary>
    Stamp: string;
    /// <summary>Gibt es den Ausgangsstand?</summary>
    HasOld: Boolean;
    /// <summary>Gibt es den neuen Stand?</summary>
    HasNew: Boolean;
    /// <summary>Lassen sich die Zeilen nicht als Bytes teilen (UTF-16), oder ist die Datei zu groß? Dann zählt sie als
    /// Ganzes.</summary>
    Whole: Boolean;
  end;

{ TLoadLimit }

procedure TLoadLimit.Check(ADone, ATotal: Integer);
begin
  if (LimitMs > 0) and (Watch.ElapsedMilliseconds > LimitMs) then
  begin
    raise EVcsChanges.Create(cTexts[TCommitSplitSourceText.TooSlow].Fmt([ADone, ATotal]));
  end;
end;

/// <summary>Endet eine Zeile von AText nur mit CR? Beim Anlegen der Commits zählen Zeilen bis zum LF.</summary>
function HasLoneCr(const AText: string): Boolean;
var
  mPos: Integer;
begin
  mPos := AText.IndexOf(#13);
  while (mPos >= 0) and (mPos + 1 < Length(AText)) and (AText.Chars[mPos + 1] = #10) do
  begin
    mPos := AText.IndexOf(#13, mPos + 1);
  end;
  Result := mPos >= 0;
end;

/// <summary>Zählt eine Datei mit dem Inhalt AText nur als Ganzes?</summary>
function HasNoLines(const AText: string): Boolean;
begin
  Result := (Pos(#0, AText) > 0) or HasLoneCr(AText);
end;

/// <summary>Datei zu ATexts: Zeilen je vorhandenem Stand, ohne Zeilen, wenn einer davon nur als Ganzes zählt (binär,
/// UTF-16, einzelne CR).</summary>
function FileOf(const ATexts: TSplitTexts): TBreakingChangeFile;
begin
  Result := ATexts.Entry;
  if ATexts.Whole or HasNoLines(ATexts.Old) or HasNoLines(ATexts.New) then
  begin
    Exit;
  end;
  if ATexts.HasOld then
  begin
    Result.OldLines := TTextLines.SplitLikeStrings(ATexts.Old);
  end;
  if ATexts.HasNew then
  begin
    Result.NewLines := TTextLines.SplitLikeStrings(ATexts.New);
  end;
end;

/// <summary>Kennung der Stände AFiles, von denen die ersten AStaged im Index stehen; AStagedStamp ist die Kennung des
/// Index.</summary>
function StampOf(const AFiles: TArray<TSplitTexts>; AStaged: Integer; const AStagedStamp: string): string;
var
  mHash: THashSHA2;
  mFile: TSplitTexts;
begin
  mHash := THashSHA2.Create;
  mHash.Update(AStaged.ToString + AStagedStamp);
  for mFile in AFiles do
  begin
    // Längen davor: Kein Text kann in den nächsten übergehen.
    mHash.Update(string.Format('|%s|%s|%s|%d|%d|', [mFile.Entry.Path, mFile.Entry.OldPath, mFile.Stamp,
      Length(mFile.Old), Length(mFile.New)]));
    mHash.Update(BoolToStr(mFile.HasOld) + mFile.Old);
    mHash.Update(BoolToStr(mFile.HasNew) + mFile.New);
  end;
  Result := mHash.HashAsString;
end;

/// <summary>ABytes der Datei AFileName als Text, dekodiert wie die Datei auf der Platte; bei UTF-16 wird AWhole True.
/// </summary>
function Decoded(const AFileName: string; const ABytes: TBytes; var AWhole: Boolean): string;
var
  mFormat: TFileFormat;
begin
  Result := TFileEncoding.DecodeWithCodePage(ABytes, mFormat, TFileEncodingDefaults.CodePageFor(AFileName));
  if mFormat.Encoding in [TFileEncodingKind.Utf16LE, TFileEncodingKind.Utf16BE] then
  begin
    AWhole := True;
  end;
end;

/// <summary>Ist ein Stand mit ABytes zu groß für Zeilen? Dann zählt die Datei in ATexts als Ganzes.</summary>
function IsLarge(const ABytes: TBytes; var ATexts: TSplitTexts): Boolean;
begin
  Result := Length(ABytes) > TCommitSplitSource.cMaxTextBytes;
  ATexts.Whole := ATexts.Whole or Result;
end;

/// <summary>Setzt den Ausgangsstand von ATexts auf ABytes der Datei AFileName.</summary>
procedure SetOld(var ATexts: TSplitTexts; const AFileName: string; const ABytes: TBytes);
begin
  if not IsLarge(ABytes, ATexts) then
  begin
    ATexts.OldBytes := ABytes;
    ATexts.Old := Decoded(AFileName, ABytes, ATexts.Whole);
  end;
end;

/// <summary>Setzt den neuen Stand von ATexts auf ABytes.</summary>
procedure SetNew(var ATexts: TSplitTexts; const ABytes: TBytes);
begin
  if not IsLarge(ABytes, ATexts) then
  begin
    ATexts.NewBytes := ABytes;
    ATexts.New := Decoded(ATexts.Entry.Path, ABytes, ATexts.Whole);
  end;
end;

/// <summary>Setzt den neuen Stand von ATexts auf den der Platte, wenn es die Datei gibt; EVcsChanges, wenn sie sich
/// nicht lesen lässt.</summary>
procedure ReadDisk(var ATexts: TSplitTexts);
begin
  ATexts.HasNew := FileExists(ATexts.Entry.Path);
  if not ATexts.HasNew then
  begin
    Exit;
  end;
  try
    if TFile.GetSize(ATexts.Entry.Path) > TCommitSplitSource.cMaxTextBytes then
    begin
      ATexts.Whole := True;
      ATexts.Stamp := TAtlasVcsSplitContent.StampOfFile(ATexts.Entry.Path);
    end
    else
    begin
      SetNew(ATexts, TFileEncoding.ReadAllBytes(ATexts.Entry.Path));
      ATexts.Stamp := TAtlasVcsSplitContent.Stamp(ATexts.NewBytes);
    end;
  except
    on EStreamError do
    begin
      raise EVcsChanges.Create(cTexts[TCommitSplitSourceText.Unreadable].Fmt([ExtractFileName(ATexts.Entry.Path)]));
    end;
  end;
end;

/// <summary>AOldPath, sonst APath.</summary>
function PathBefore(const APath, AOldPath: string): string;
begin
  Result := AOldPath;
  if Result = '' then
  begin
    Result := APath;
  end;
end;

/// <summary>Schon ausgewählter Teil von AChange: HEAD gegen Index.</summary>
function StagedPart(const AVcs: IAtlasVersionControl; const AStaging: IAtlasVcsStaging;
  const AChange: TAtlasVcsChange): TSplitTexts;
var
  mBytes: TBytes;
  mOldPath: string;
begin
  Result := Default(TSplitTexts);
  Result.Entry.Path := AChange.Path;
  if AChange.Kind = TAtlasVcsChangeKind.Renamed then
  begin
    Result.Entry.OldPath := AChange.OldPath;
  end;
  // Eine Kopie ist neu, ihre Vorlage bleibt stehen.
  mOldPath := PathBefore(AChange.Path, Result.Entry.OldPath);
  Result.HasOld := AVcs.FileAt(mOldPath, '', mBytes) = TAtlasVcsOutcome.Ok;
  SetOld(Result, mOldPath, mBytes);
  Result.HasNew := AStaging.StagedContent(AChange.Path, mBytes) = TAtlasVcsOutcome.Ok;
  SetNew(Result, mBytes);
end;

/// <summary>Übriger Teil von AChange: Index gegen Platte.</summary>
function UnstagedPart(const AStaging: IAtlasVcsStaging; const AChange: TAtlasVcsChange): TSplitTexts;
var
  mBytes: TBytes;
  mOldPath: string;
begin
  Result := Default(TSplitTexts);
  Result.Entry.Path := AChange.Path;
  // Steht die Umbenennung schon im Index, gehört sie zum ausgewählten Teil.
  if (AChange.Kind = TAtlasVcsChangeKind.Renamed) and not AChange.Staged then
  begin
    Result.Entry.OldPath := AChange.OldPath;
  end;
  ReadDisk(Result);
  Result.HasOld := AChange.Kind <> TAtlasVcsChangeKind.Untracked;
  // Zählt die Datei schon als Ganzes, braucht niemand den alten Stand.
  if Result.HasOld and not Result.Whole then
  begin
    mOldPath := PathBefore(AChange.Path, Result.Entry.OldPath);
    Result.HasOld := AStaging.StagedContent(mOldPath, mBytes) = TAtlasVcsOutcome.Ok;
    SetOld(Result, mOldPath, mBytes);
  end;
end;

/// <summary>Nur mit git add -N vorgemerkt und wieder gelöscht? Der Index kennt die Datei dann leer, HEAD gar nicht: Es
/// gibt nichts zu übertragen. AFile ist ihr übriger Teil.</summary>
function IsVanished(const AVcs: IAtlasVersionControl; const AChange: TAtlasVcsChange;
  const AFile: TSplitTexts): Boolean;
var
  mBytes: TBytes;
begin
  Result := not AChange.Staged and not AFile.HasNew and (AFile.OldBytes = nil) and
    (AVcs.FileAt(AChange.Path, '', mBytes) <> TAtlasVcsOutcome.Ok);
end;

/// <summary>Pfade APaths in Kleinschreibung als Menge; der Aufrufer gibt sie frei.</summary>
function PathSet(const APaths: TArray<string>): TDictionary<string, Boolean>;
var
  mPath: string;
begin
  Result := TDictionary<string, Boolean>.Create;
  for mPath in APaths do
  begin
    Result.AddOrSetValue(AnsiLowerCase(mPath), True);
  end;
end;

/// <summary>Übrige Teile der Änderungen AChanges von Git, soweit git etwas zu übertragen hat.</summary>
function UnstagedTexts(const AVcs: IAtlasVersionControl; const AStaging: IAtlasVcsStaging;
  const AChanges: TArray<TAtlasVcsChange>; ALimit: TLoadLimit): TArray<TSplitTexts>;
var
  mPaths: TArray<string>;
  mDifferent: TDictionary<string, Boolean>;
  mChange: TAtlasVcsChange;
  mFile: TSplitTexts;
  mAll: Boolean;
  mIndex: Integer;
begin
  Result := nil;
  mAll := AStaging.UnstagedPaths(mPaths) <> TAtlasVcsOutcome.Ok;
  mDifferent := PathSet(mPaths);
  try
    for mIndex := 0 to High(AChanges) do
    begin
      ALimit.Check(mIndex, Length(AChanges));
      mChange := AChanges[mIndex];
      if not mChange.Unstaged or mChange.DirtySubmodule or not (mAll or
        (mChange.Kind = TAtlasVcsChangeKind.Untracked) or mDifferent.ContainsKey(AnsiLowerCase(mChange.Path))) then
      begin
        Continue;
      end;
      mFile := UnstagedPart(AStaging, mChange);
      if not IsVanished(AVcs, mChange, mFile) then
      begin
        Result := Result + [mFile];
      end;
    end;
  finally
    mDifferent.Free;
  end;
end;

/// <summary>Löst EVcsChanges aus, wenn eine Datei aus AChanges im Konflikt steht.</summary>
procedure RefuseConflicts(const AChanges: TArray<TAtlasVcsChange>);
var
  mChange: TAtlasVcsChange;
begin
  for mChange in AChanges do
  begin
    if mChange.Kind = TAtlasVcsChangeKind.Conflicted then
    begin
      raise EVcsChanges.Create(cTexts[TCommitSplitSourceText.Conflict].Fmt([ExtractFileName(mChange.Path)]));
    end;
  end;
end;

/// <summary>Änderungen von Git; AStaged zählt die Dateien im Index am Anfang.</summary>
function GitTexts(const AVcs: IAtlasVersionControl; const AStaging: IAtlasVcsStaging; ALimit: TLoadLimit;
  out AStaged: Integer): TArray<TSplitTexts>;
var
  mChanges, mFiles: TArray<TAtlasVcsChange>;
  mChange: TAtlasVcsChange;
begin
  Result := nil;
  mFiles := nil;
  if AVcs.Changes(mChanges) <> TAtlasVcsOutcome.Ok then
  begin
    raise EVcsChanges.Create(cTexts[TCommitSplitSourceText.StatusFailed].Text);
  end;
  RefuseConflicts(mChanges);
  for mChange in mChanges do
  begin
    // Ein Ordner mit eigenem Repository steht als Ganzes mit Trenner am Ende da: nie mitnehmen.
    if mChange.Path.EndsWith(PathDelim) then
    begin
      Continue;
    end;
    mFiles := mFiles + [mChange];
    if mChange.Staged then
    begin
      ALimit.Check(Length(Result), Length(mChanges));
      Result := Result + [StagedPart(AVcs, AStaging, mChange)];
    end;
  end;
  AStaged := Length(Result);
  Result := Result + UnstagedTexts(AVcs, AStaging, mFiles, ALimit);
end;

/// <summary>Einträge AItems von svn status ohne Ordner: solche auf der Platte und gelöschte oder verschobene, unter
/// denen weitere Einträge liegen. svn nimmt Ordner in keine Änderungsliste auf.</summary>
function WithoutFolders(const AItems: TArray<TChangedFile>): TArray<TChangedFile>;
var
  mFolders: TDictionary<string, Boolean>;
  mItem: TChangedFile;
  mFolder: string;
begin
  Result := nil;
  mFolders := TDictionary<string, Boolean>.Create;
  try
    for mItem in AItems do
    begin
      mFolder := AnsiLowerCase(ExtractFileDir(mItem.Path));
      while (mFolder <> ExtractFileDir(mFolder)) and not mFolders.ContainsKey(mFolder) do
      begin
        mFolders.Add(mFolder, True);
        mFolder := ExtractFileDir(mFolder);
      end;
    end;
    for mItem in AItems do
    begin
      if not DirectoryExists(mItem.Path) and not mFolders.ContainsKey(AnsiLowerCase(mItem.Path)) then
      begin
        Result := Result + [mItem];
      end;
    end;
  finally
    mFolders.Free;
  end;
end;

/// <summary>Änderungen von SVN: BASE gegen Platte; EVcsChanges bei einem Konflikt.</summary>
function SvnTexts(AChanges: TVcsChanges; ALimit: TLoadLimit): TArray<TSplitTexts>;
var
  mChanges: TArray<TAtlasVcsChange>;
  mItems: TArray<TChangedFile>;
  mItem: TChangedFile;
  mTexts: TSplitTexts;
begin
  Result := nil;
  // Scheitert svn status, meldet Load den Grund.
  if AChanges.Vcs.Changes(mChanges) = TAtlasVcsOutcome.Ok then
  begin
    RefuseConflicts(mChanges);
  end;
  AChanges.Load(cHeadRef, True, True, True, False);
  mItems := WithoutFolders(AChanges.Items);
  for mItem in mItems do
  begin
    ALimit.Check(Length(Result), Length(mItems));
    mTexts := Default(TSplitTexts);
    mTexts.Entry.Path := mItem.Path;
    if mItem.Kind = TChangedFileKind.Moved then
    begin
      mTexts.Entry.OldPath := mItem.OldPath;
    end;
    if mItem.Kind <> TChangedFileKind.Removed then
    begin
      ReadDisk(mTexts);
    end;
    // Neue Dateien nicht erst suchen: Zu einer Kopie (svn copy) nennt svn sonst den Stand der Vorlage.
    mTexts.HasOld := (mItem.Kind <> TChangedFileKind.Added) and (mTexts.Whole or
      AChanges.BaseText(PathBefore(mItem.Path, mTexts.Entry.OldPath), mTexts.Old));
    Result := Result + [mTexts];
  end;
end;

/// <summary>Blöcke von AInput je Datei, wie sie der Plan nennt.</summary>
function BlocksByFile(const AInput: TCommitSplitInput): TArray<TArray<TAtlasVcsSplitBlock>>;
var
  mSource: TBreakingChangeBlock;
  mBlock: TAtlasVcsSplitBlock;
begin
  Result := nil;
  SetLength(Result, Length(AInput.Files));
  mBlock.Commit := TAtlasVcsSplitBlock.cNoCommit;
  for mSource in AInput.Blocks do
  begin
    mBlock.OldStart := mSource.OldStart;
    mBlock.OldCount := mSource.OldCount;
    mBlock.NewStart := mSource.NewStart;
    mBlock.NewCount := mSource.NewCount;
    Result[mSource.FileIndex] := Result[mSource.FileIndex] + [mBlock];
  end;
end;

/// <summary>Nimmt den Dateien in AFiles die Zeilen, deren Blöcke aus AInput nicht zu den Bytes in ATexts passen. True,
/// wenn es eine gab.</summary>
function DropMisfits(const ATexts: TArray<TSplitTexts>; const AInput: TCommitSplitInput;
  var AFiles: TArray<TBreakingChangeFile>): Boolean;
var
  mBlocks: TArray<TArray<TAtlasVcsSplitBlock>>;
  mIndex: Integer;
begin
  Result := False;
  mBlocks := BlocksByFile(AInput);
  for mIndex := 0 to High(AFiles) do
  begin
    // Neue und gelöschte Dateien kommen nur ganz oder gar nicht in einen Commit.
    if (AFiles[mIndex].OldLines <> nil) and (AFiles[mIndex].NewLines <> nil) and
      not TAtlasVcsSplitContent.Fits(ATexts[mIndex].OldBytes, ATexts[mIndex].NewBytes, mBlocks[mIndex]) then
    begin
      AFiles[mIndex].OldLines := nil;
      AFiles[mIndex].NewLines := nil;
      Result := True;
    end;
  end;
end;

/// <summary>Eingabe zu ATexts, von denen die ersten AStaged im Index stehen. Mit AByBytes müssen Dateien mit Zeilen
/// auch als Bytes zu ihren Blöcken passen; SVN verteilt nur ganze Dateien.</summary>
function InputOf(const ATexts: TArray<TSplitTexts>; AStaged: Integer; AByBytes: Boolean): TCommitSplitInput;
var
  mFiles: TArray<TBreakingChangeFile>;
  mStamps: TArray<string>;
  mIndex: Integer;
begin
  mFiles := nil;
  mStamps := nil;
  SetLength(mFiles, Length(ATexts));
  SetLength(mStamps, Length(ATexts));
  for mIndex := 0 to High(ATexts) do
  begin
    mFiles[mIndex] := FileOf(ATexts[mIndex]);
    mStamps[mIndex] := ATexts[mIndex].Stamp;
  end;
  Result := TCommitSplitInput.Create(mFiles, AStaged);
  if AByBytes and DropMisfits(ATexts, Result, mFiles) then
  begin
    Result := TCommitSplitInput.Create(mFiles, AStaged);
  end;
  Result.Stamps := mStamps;
end;

{ TCommitSplitSource }

class function TCommitSplitSource.Load(AChanges: TVcsChanges; ALimitMs: Integer): TCommitSplitState;
var
  mLimit: TLoadLimit;
  mStaging: IAtlasVcsStaging;
  mTexts: TArray<TSplitTexts>;
  mStaged: Integer;
begin
  Result := Default(TCommitSplitState);
  mStaged := 0;
  mLimit.Watch := TStopwatch.StartNew;
  mLimit.LimitMs := ALimitMs;
  if Supports(AChanges.Vcs, IAtlasVcsStaging, mStaging) then
  begin
    // Vor dem Lesen: Kommt währenddessen etwas dazu, fällt es beim Anlegen auf.
    mStaging.StagedStamp(Result.StagedStamp);
    mTexts := GitTexts(AChanges.Vcs, mStaging, mLimit, mStaged);
  end
  else
  begin
    mTexts := SvnTexts(AChanges, mLimit);
  end;
  Result.Kind := AChanges.Vcs.Kind;
  Result.Root := AChanges.Vcs.WorkingCopy.Root;
  Result.Input := InputOf(mTexts, mStaged, mStaging <> nil);
  Result.Stamp := StampOf(mTexts, mStaged, Result.StagedStamp);
end;

end.
