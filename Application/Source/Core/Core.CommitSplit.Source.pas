/// <summary>Nicht übertragene Änderungen für die Aufteilung in Commits laden (#2589).</summary>
/// <remarks>
/// Host-Rolle Core. Git: aus git status je Datei bis zu zwei Einträge, zuerst HEAD gegen Index (schon ausgewählt), dann
/// Index gegen Platte; die Stände kommen als Bytes aus git show. SVN: BASE gegen Platte (TVcsChanges.Items). Dateien
/// mit einem Nullzeichen im Text gelten als binär und haben keine Zeilen, ebenso Submodule; Ordner mit eigenem
/// Repository und Submodule, in denen nur Dateien geändert sind, fehlen. Passen die Blöcke nicht zu den Bytes beider
/// Stände (andere Kodierung, BOM, Filter von Git), zählt die Datei als Ganzes: Aus ihren Zeilen ließe sich kein Stand
/// dazwischen bauen. Ein Stand, der sich nicht lesen lässt, fehlt in der Datei; beim Anlegen der Commits fällt das
/// auf, weil dort die Bytes noch einmal verglichen werden.</remarks>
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
  end;

  /// <summary>Lädt die Änderungen.</summary>
  TCommitSplitSource = class
  public
    /// <summary>Änderungen der Arbeitskopie zu AChanges (vor Load). EVcsChanges, wenn git bzw. svn scheitert oder eine
    /// Datei einen ungelösten Konflikt hat.</summary>
    class function Load(AChanges: TVcsChanges): TCommitSplitState; static;
  end;

implementation

uses
  System.SysUtils,
  System.Hash,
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
  TCommitSplitSourceText = (Conflict, StatusFailed);
{$SCOPEDENUMS OFF}

const
  cTexts: array[TCommitSplitSourceText] of TAtlasText = (
    (De: '%s hat einen ungelösten Konflikt; erst danach lassen sich die Änderungen aufteilen';
     En: '%s has an unresolved conflict; resolve it before splitting the changes'),
    (De: 'git status ist fehlgeschlagen'; En: 'git status failed'));
  /// <summary>Verglichener Stand von SVN ohne eigene Basis; Git liest HEAD.</summary>
  cHeadRef = 'HEAD';

type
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
    /// <summary>Lassen sich die Zeilen nicht als Bytes teilen (UTF-16)? Dann zählt die Datei als Ganzes.</summary>
    Whole: Boolean;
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

/// <summary>Kennung der Stände AFiles, von denen die ersten AStaged im Index stehen.</summary>
function StampOf(const AFiles: TArray<TSplitTexts>; AStaged: Integer): string;
var
  mHash: THashSHA2;
  mFile: TSplitTexts;
begin
  mHash := THashSHA2.Create;
  mHash.Update(AStaged.ToString);
  for mFile in AFiles do
  begin
    // Längen davor: Kein Text kann in den nächsten übergehen.
    mHash.Update(string.Format('|%s|%s|%d|%d|', [mFile.Entry.Path, mFile.Entry.OldPath, Length(mFile.Old),
      Length(mFile.New)]));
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

/// <summary>Setzt den Ausgangsstand von ATexts auf ABytes der Datei AFileName.</summary>
procedure SetOld(var ATexts: TSplitTexts; const AFileName: string; const ABytes: TBytes);
begin
  ATexts.OldBytes := ABytes;
  ATexts.Old := Decoded(AFileName, ABytes, ATexts.Whole);
end;

/// <summary>Setzt den neuen Stand von ATexts auf ABytes.</summary>
procedure SetNew(var ATexts: TSplitTexts; const ABytes: TBytes);
begin
  ATexts.NewBytes := ABytes;
  ATexts.New := Decoded(ATexts.Entry.Path, ABytes, ATexts.Whole);
end;

/// <summary>Setzt den neuen Stand von ATexts auf den der Platte, wenn es die Datei gibt.</summary>
procedure ReadDisk(var ATexts: TSplitTexts);
begin
  ATexts.HasNew := FileExists(ATexts.Entry.Path);
  if ATexts.HasNew then
  begin
    SetNew(ATexts, TFileEncoding.ReadAllBytes(ATexts.Entry.Path));
    ATexts.Stamp := TAtlasVcsSplitContent.Stamp(ATexts.NewBytes);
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
  if AChange.Kind <> TAtlasVcsChangeKind.Untracked then
  begin
    mOldPath := PathBefore(AChange.Path, Result.Entry.OldPath);
    Result.HasOld := AStaging.StagedContent(mOldPath, mBytes) = TAtlasVcsOutcome.Ok;
    SetOld(Result, mOldPath, mBytes);
  end;
  ReadDisk(Result);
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
function GitTexts(const AVcs: IAtlasVersionControl; const AStaging: IAtlasVcsStaging;
  out AStaged: Integer): TArray<TSplitTexts>;
var
  mChanges: TArray<TAtlasVcsChange>;
  mChange: TAtlasVcsChange;
  mUnstaged: TArray<TSplitTexts>;
begin
  Result := nil;
  mUnstaged := nil;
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
    if mChange.Staged then
    begin
      Result := Result + [StagedPart(AVcs, AStaging, mChange)];
    end;
    if mChange.Unstaged and not mChange.DirtySubmodule then
    begin
      mUnstaged := mUnstaged + [UnstagedPart(AStaging, mChange)];
    end;
  end;
  AStaged := Length(Result);
  Result := Result + mUnstaged;
end;

/// <summary>Änderungen von SVN: BASE gegen Platte; EVcsChanges bei einem Konflikt.</summary>
function SvnTexts(AChanges: TVcsChanges): TArray<TSplitTexts>;
var
  mChanges: TArray<TAtlasVcsChange>;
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
  for mItem in AChanges.Items do
  begin
    mTexts := Default(TSplitTexts);
    mTexts.Entry.Path := mItem.Path;
    if mItem.Kind = TChangedFileKind.Moved then
    begin
      mTexts.Entry.OldPath := mItem.OldPath;
    end;
    // Neue Dateien nicht erst suchen: Zu einer Kopie (svn copy) nennt svn sonst den Stand der Vorlage.
    mTexts.HasOld := (mItem.Kind <> TChangedFileKind.Added) and
      AChanges.BaseText(PathBefore(mItem.Path, mTexts.Entry.OldPath), mTexts.Old);
    if mItem.Kind <> TChangedFileKind.Removed then
    begin
      ReadDisk(mTexts);
    end;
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

class function TCommitSplitSource.Load(AChanges: TVcsChanges): TCommitSplitState;
var
  mStaging: IAtlasVcsStaging;
  mTexts: TArray<TSplitTexts>;
  mStaged: Integer;
begin
  mStaged := 0;
  if Supports(AChanges.Vcs, IAtlasVcsStaging, mStaging) then
  begin
    mTexts := GitTexts(AChanges.Vcs, mStaging, mStaged);
  end
  else
  begin
    mTexts := SvnTexts(AChanges);
  end;
  Result.Kind := AChanges.Vcs.Kind;
  Result.Root := AChanges.Vcs.WorkingCopy.Root;
  Result.Input := InputOf(mTexts, mStaged, mStaging <> nil);
  Result.Stamp := StampOf(mTexts, mStaged);
end;

end.
