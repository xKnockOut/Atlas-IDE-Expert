/// <summary>Nicht übertragene Änderungen für die Aufteilung in Commits laden (#2589).</summary>
/// <remarks>
/// Host-Rolle Core. Git: aus git status je Datei bis zu zwei Einträge, zuerst HEAD gegen Index (schon ausgewählt), dann
/// Index gegen Platte; die Stände kommen als Bytes aus git show. SVN: BASE gegen Platte (TVcsChanges.Items). Dateien
/// mit einem Nullzeichen im Text gelten als binär und haben keine Zeilen, ebenso Submodule; Ordner mit eigenem
/// Repository fehlen. Ein Stand, der sich nicht lesen lässt, fehlt in der Datei; beim Anlegen der Commits fällt das auf,
/// weil dort die Bytes noch einmal verglichen werden.</remarks>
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

/// <summary>Stand der Datei AFileName in HEAD.</summary>
function HeadText(const AVcs: IAtlasVersionControl; const AFileName: string; out AText: string;
  var AWhole: Boolean): Boolean;
var
  mBytes: TBytes;
begin
  Result := AVcs.FileAt(AFileName, '', mBytes) = TAtlasVcsOutcome.Ok;
  AText := Decoded(AFileName, mBytes, AWhole);
end;

/// <summary>Stand der Datei AFileName im Index.</summary>
function IndexText(const AStaging: IAtlasVcsStaging; const AFileName: string; out AText: string;
  var AWhole: Boolean): Boolean;
var
  mBytes: TBytes;
begin
  Result := AStaging.StagedContent(AFileName, mBytes) = TAtlasVcsOutcome.Ok;
  AText := Decoded(AFileName, mBytes, AWhole);
end;

/// <summary>Stand der Datei AFileName auf der Platte; False ohne die Datei.</summary>
function DiskText(const AFileName: string; out AText: string; var AWhole: Boolean): Boolean;
begin
  Result := FileExists(AFileName);
  AText := '';
  if Result then
  begin
    AText := Decoded(AFileName, TFileEncoding.ReadAllBytes(AFileName), AWhole);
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
begin
  Result := Default(TSplitTexts);
  Result.Entry.Path := AChange.Path;
  if AChange.Kind = TAtlasVcsChangeKind.Renamed then
  begin
    Result.Entry.OldPath := AChange.OldPath;
  end;
  // Eine Kopie ist neu, ihre Vorlage bleibt stehen.
  Result.HasOld := HeadText(AVcs, PathBefore(AChange.Path, Result.Entry.OldPath), Result.Old, Result.Whole);
  Result.HasNew := IndexText(AStaging, AChange.Path, Result.New, Result.Whole);
end;

/// <summary>Übriger Teil von AChange: Index gegen Platte.</summary>
function UnstagedPart(const AStaging: IAtlasVcsStaging; const AChange: TAtlasVcsChange): TSplitTexts;
begin
  Result := Default(TSplitTexts);
  Result.Entry.Path := AChange.Path;
  // Steht die Umbenennung schon im Index, gehört sie zum ausgewählten Teil.
  if (AChange.Kind = TAtlasVcsChangeKind.Renamed) and not AChange.Staged then
  begin
    Result.Entry.OldPath := AChange.OldPath;
  end;
  Result.HasOld := (AChange.Kind <> TAtlasVcsChangeKind.Untracked) and
    IndexText(AStaging, PathBefore(AChange.Path, Result.Entry.OldPath), Result.Old, Result.Whole);
  Result.HasNew := DiskText(AChange.Path, Result.New, Result.Whole);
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
  for mChange in mChanges do
  begin
    if mChange.Kind = TAtlasVcsChangeKind.Conflicted then
    begin
      raise EVcsChanges.Create(cTexts[TCommitSplitSourceText.Conflict].Fmt([ExtractFileName(mChange.Path)]));
    end;
    // Ein Ordner mit eigenem Repository steht als Ganzes mit Trenner am Ende da: nie mitnehmen.
    if mChange.Path.EndsWith(PathDelim) then
    begin
      Continue;
    end;
    if mChange.Staged then
    begin
      Result := Result + [StagedPart(AVcs, AStaging, mChange)];
    end;
    if mChange.Unstaged then
    begin
      mUnstaged := mUnstaged + [UnstagedPart(AStaging, mChange)];
    end;
  end;
  AStaged := Length(Result);
  Result := Result + mUnstaged;
end;

/// <summary>Änderungen von SVN: BASE gegen Platte.</summary>
function SvnTexts(AChanges: TVcsChanges): TArray<TSplitTexts>;
var
  mItem: TChangedFile;
  mTexts: TSplitTexts;
begin
  Result := nil;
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
    mTexts.HasNew := (mItem.Kind <> TChangedFileKind.Removed) and
      DiskText(mItem.Path, mTexts.New, mTexts.Whole);
    Result := Result + [mTexts];
  end;
end;

{ TCommitSplitSource }

class function TCommitSplitSource.Load(AChanges: TVcsChanges): TCommitSplitState;
var
  mStaging: IAtlasVcsStaging;
  mTexts: TArray<TSplitTexts>;
  mFiles: TArray<TBreakingChangeFile>;
  mStaged, mIndex: Integer;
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
  SetLength(mFiles, Length(mTexts));
  for mIndex := 0 to High(mTexts) do
  begin
    mFiles[mIndex] := FileOf(mTexts[mIndex]);
  end;
  Result.Kind := AChanges.Vcs.Kind;
  Result.Root := AChanges.Vcs.WorkingCopy.Root;
  Result.Input := TCommitSplitInput.Create(mFiles, mStaged);
  Result.Stamp := StampOf(mTexts, mStaged);
end;

end.
