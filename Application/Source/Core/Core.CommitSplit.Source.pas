/// <summary>Nicht übertragene Änderungen für die Aufteilung in Commits laden (#2589).</summary>
/// <remarks>
/// Host-Rolle Core. Git: aus git status je Datei bis zu zwei Einträge, zuerst HEAD gegen Index (schon ausgewählt), dann
/// Index gegen Platte; die Stände kommen als Bytes, viele Dateien mit einem Aufruf von git
/// (TAtlasVcsContentReader). SVN: BASE gegen Platte (TVcsChanges.Items), ein Aufruf je Datei. Dateien
/// mit einem Nullzeichen im Text gelten als binär und haben keine Zeilen, ebenso Submodule; Ordner mit eigenem
/// Repository und Submodule, in denen nur Dateien geändert sind, fehlen. Passen die Blöcke nicht zu den Bytes beider
/// Stände (andere Kodierung, BOM, Filter von Git), zählt die Datei als Ganzes: Aus ihren Zeilen ließe sich kein Stand
/// dazwischen bauen. Scheitert git beim Lesen der Stände, gibt es keinen Vorschlag: Ohne sie stünden geänderte Dateien
/// als neu da. Ebenso, wenn sich eine Datei auf der Platte nicht öffnen lässt; die Meldung nennt sie.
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
  System.Math,
  System.Diagnostics,
  System.Generics.Collections,
  Atlas.Common.Documents.FileEncoding,
  Atlas.Common.History.ChangedFiles,
  Atlas.Common.Localization.Texts,
  Atlas.Text.Lines,
  Atlas.VersionControl.Repository.CommitSplit,
  Atlas.VersionControl.Repository.Contents,
  Atlas.VersionControl.Repository.Contract.CommitSplit,
  Atlas.VersionControl.Repository.Contract.Contents,
  Atlas.VersionControl.Repository.Contract.Staging,
  Core.BreakingChange.Blocks;

type
{$SCOPEDENUMS ON}
  /// <summary>Texte der Meldungen.</summary>
  TCommitSplitSourceText = (Conflict, StatusFailed, Unreadable, TooSlow, ContentsFailed);
{$SCOPEDENUMS OFF}

const
  cTexts: array[TCommitSplitSourceText] of TAtlasText = (
    (De: '%s hat einen ungelösten Konflikt; erst danach lassen sich die Änderungen aufteilen';
     En: '%s has an unresolved conflict; resolve it before splitting the changes'),
    (De: 'git status ist fehlgeschlagen'; En: 'git status failed'),
    (De: '%s lässt sich nicht lesen, vielleicht hält ein anderes Programm die Datei offen';
     En: '%s cannot be read, another program may be keeping it open'),
    (De: 'Das Zeitlimit des Servers (requestTimeoutMs) reichte nur für %d von %d geänderten Dateien';
     En: 'The time limit of the server (requestTimeoutMs) was enough for only %d of %d changed files'),
    (De: 'git konnte den Stand der geänderten Dateien nicht lesen (%s)';
     En: 'git could not read the content of the changed files (%s)'));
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

/// <summary>Setzt den Ausgangsstand von ATexts auf AContent der Datei AFileName.</summary>
procedure SetOld(var ATexts: TSplitTexts; const AFileName: string; const AContent: TAtlasVcsContent);
begin
  ATexts.HasOld := AContent.Found;
  ATexts.Whole := ATexts.Whole or AContent.TooLarge;
  ATexts.OldBytes := AContent.Bytes;
  ATexts.Old := Decoded(AFileName, AContent.Bytes, ATexts.Whole);
end;

/// <summary>Setzt den neuen Stand von ATexts auf AContent.</summary>
procedure SetNew(var ATexts: TSplitTexts; const AContent: TAtlasVcsContent);
begin
  ATexts.HasNew := AContent.Found;
  ATexts.Whole := ATexts.Whole or AContent.TooLarge;
  ATexts.NewBytes := AContent.Bytes;
  ATexts.New := Decoded(ATexts.Entry.Path, AContent.Bytes, ATexts.Whole);
end;

/// <summary>Setzt den neuen Stand von ATexts auf den der Platte, wenn es die Datei gibt; EVcsChanges, wenn sie sich
/// nicht lesen lässt.</summary>
procedure ReadDisk(var ATexts: TSplitTexts);
var
  mContent: TAtlasVcsContent;
begin
  mContent := Default(TAtlasVcsContent);
  mContent.Found := FileExists(ATexts.Entry.Path);
  if not mContent.Found then
  begin
    Exit;
  end;
  try
    mContent.TooLarge := TFile.GetSize(ATexts.Entry.Path) > TCommitSplitSource.cMaxTextBytes;
    if mContent.TooLarge then
    begin
      ATexts.Stamp := TAtlasVcsSplitContent.StampOfFile(ATexts.Entry.Path);
    end
    else
    begin
      mContent.Bytes := TFileEncoding.ReadAllBytes(ATexts.Entry.Path);
      ATexts.Stamp := TAtlasVcsSplitContent.Stamp(mContent.Bytes);
    end;
    SetNew(ATexts, mContent);
  except
    on EStreamError do
    begin
      raise EVcsChanges.Create(cTexts[TCommitSplitSourceText.Unreadable].Fmt([ExtractFileName(ATexts.Entry.Path)]));
    end;
  end;
end;

/// <summary>Pfad des Ausgangsstands von AFile.</summary>
function OldPathOf(const AFile: TSplitTexts): string;
begin
  Result := AFile.Entry.OldPath;
  if Result = '' then
  begin
    Result := AFile.Entry.Path;
  end;
end;

/// <summary>Inhalte zu AAsks, höchstens AMaxBytes groß; EVcsChanges, wenn git scheitert.</summary>
function ReadContents(const AVcs: IAtlasVersionControl; const AAsks: TArray<TAtlasVcsContentAsk>;
  AMaxBytes: Integer): TArray<TAtlasVcsContent>;
var
  mOutcome: TAtlasVcsOutcome;
begin
  mOutcome := TAtlasVcsContentReader.Read(AVcs, AAsks, AMaxBytes, Result);
  if mOutcome <> TAtlasVcsOutcome.Ok then
  begin
    raise EVcsChanges.Create(cTexts[TCommitSplitSourceText.ContentsFailed].Fmt([AtlasVcsOutcomeName(mOutcome)]));
  end;
end;

/// <summary>Pfade des schon ausgewählten Teils von AChange.</summary>
function StagedEntry(const AChange: TAtlasVcsChange): TSplitTexts;
begin
  Result := Default(TSplitTexts);
  Result.Entry.Path := AChange.Path;
  // Eine Kopie ist neu, ihre Vorlage bleibt stehen.
  if AChange.Kind = TAtlasVcsChangeKind.Renamed then
  begin
    Result.Entry.OldPath := AChange.OldPath;
  end;
end;

/// <summary>Schon ausgewählte Teile der Änderungen AChanges: HEAD gegen Index. ATotal: Zahl aller Änderungen.</summary>
function StagedTexts(const AVcs: IAtlasVersionControl; const AChanges: TArray<TAtlasVcsChange>; ALimit: TLoadLimit;
  ATotal: Integer): TArray<TSplitTexts>;
var
  mAsks: TArray<TAtlasVcsContentAsk>;
  mContents: TArray<TAtlasVcsContent>;
  mFrom, mCount, mIndex: Integer;
begin
  Result := nil;
  SetLength(Result, Length(AChanges));
  mFrom := 0;
  while mFrom < Length(AChanges) do
  begin
    ALimit.Check(mFrom, ATotal);
    mCount := Min(TAtlasVcsContentReader.BatchSize(AVcs), Length(AChanges) - mFrom);
    // Je Datei erst HEAD, dann Index.
    SetLength(mAsks, 2 * mCount);
    for mIndex := 0 to mCount - 1 do
    begin
      Result[mFrom + mIndex] := StagedEntry(AChanges[mFrom + mIndex]);
      mAsks[2 * mIndex] := TAtlasVcsContentAsk.InRevision(OldPathOf(Result[mFrom + mIndex]), '');
      mAsks[2 * mIndex + 1] := TAtlasVcsContentAsk.InIndex(AChanges[mFrom + mIndex].Path);
    end;
    mContents := ReadContents(AVcs, mAsks, TCommitSplitSource.cMaxTextBytes);
    for mIndex := 0 to mCount - 1 do
    begin
      SetOld(Result[mFrom + mIndex], mAsks[2 * mIndex].FileName, mContents[2 * mIndex]);
      SetNew(Result[mFrom + mIndex], mContents[2 * mIndex + 1]);
    end;
    Inc(mFrom, mCount);
  end;
end;

/// <summary>Übriger Teil von AChange ohne den Ausgangsstand; HasOld sagt, ob es ihn im Index geben soll.</summary>
function DiskPart(const AChange: TAtlasVcsChange): TSplitTexts;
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
end;

/// <summary>Liest zu den Dateien AFiles ab AFrom, höchstens ACount, die Ausgangsstände aus dem Index. Zählt eine Datei
/// schon als Ganzes, braucht niemand ihren alten Stand.</summary>
procedure ReadIndex(const AVcs: IAtlasVersionControl; var AFiles: TArray<TSplitTexts>; AFrom, ACount: Integer);
var
  mAsks: TArray<TAtlasVcsContentAsk>;
  mPlaces: TArray<Integer>;
  mContents: TArray<TAtlasVcsContent>;
  mIndex: Integer;
begin
  mAsks := nil;
  mPlaces := nil;
  for mIndex := AFrom to AFrom + ACount - 1 do
  begin
    if AFiles[mIndex].HasOld and not AFiles[mIndex].Whole then
    begin
      mAsks := mAsks + [TAtlasVcsContentAsk.InIndex(OldPathOf(AFiles[mIndex]))];
      mPlaces := mPlaces + [mIndex];
    end;
  end;
  mContents := ReadContents(AVcs, mAsks, TCommitSplitSource.cMaxTextBytes);
  for mIndex := 0 to High(mPlaces) do
  begin
    SetOld(AFiles[mPlaces[mIndex]], mAsks[mIndex].FileName, mContents[mIndex]);
  end;
end;

/// <summary>AFiles ohne die nur mit git add -N vorgemerkten und wieder gelöschten: Der Index kennt sie leer, HEAD gar
/// nicht, es gibt nichts zu übertragen. AFiles sind die übrigen Teile von AChanges.</summary>
function WithoutVanished(const AVcs: IAtlasVersionControl; const AChanges: TArray<TAtlasVcsChange>;
  const AFiles: TArray<TSplitTexts>): TArray<TSplitTexts>;
var
  mAsks: TArray<TAtlasVcsContentAsk>;
  mInHead: TArray<TAtlasVcsContent>;
  mSuspect: TArray<Boolean>;
  mIndex, mNext, mCount: Integer;
begin
  mAsks := nil;
  SetLength(mSuspect, Length(AFiles));
  for mIndex := 0 to High(AFiles) do
  begin
    mSuspect[mIndex] := not AChanges[mIndex].Staged and not AFiles[mIndex].HasNew and (AFiles[mIndex].OldBytes = nil);
    if mSuspect[mIndex] then
    begin
      mAsks := mAsks + [TAtlasVcsContentAsk.InRevision(AFiles[mIndex].Entry.Path, '')];
    end;
  end;
  mInHead := ReadContents(AVcs, mAsks, 0);
  Result := nil;
  SetLength(Result, Length(AFiles));
  mNext := 0;
  mCount := 0;
  for mIndex := 0 to High(AFiles) do
  begin
    if mSuspect[mIndex] then
    begin
      Inc(mNext);
      if not mInHead[mNext - 1].Found then
      begin
        Continue;
      end;
    end;
    Result[mCount] := AFiles[mIndex];
    Inc(mCount);
  end;
  SetLength(Result, mCount);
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

/// <summary>Änderungen aus AChanges, deren Datei git gegenüber dem Index übertragen würde.</summary>
function OpenChanges(const AStaging: IAtlasVcsStaging;
  const AChanges: TArray<TAtlasVcsChange>): TArray<TAtlasVcsChange>;
var
  mPaths: TArray<string>;
  mDifferent: TDictionary<string, Boolean>;
  mChange: TAtlasVcsChange;
  mAll: Boolean;
begin
  Result := nil;
  mAll := AStaging.UnstagedPaths(mPaths) <> TAtlasVcsOutcome.Ok;
  mDifferent := PathSet(mPaths);
  try
    for mChange in AChanges do
    begin
      if mChange.Unstaged and not mChange.DirtySubmodule and (mAll or
        (mChange.Kind = TAtlasVcsChangeKind.Untracked) or mDifferent.ContainsKey(AnsiLowerCase(mChange.Path))) then
      begin
        Result := Result + [mChange];
      end;
    end;
  finally
    mDifferent.Free;
  end;
end;

/// <summary>Übrige Teile der Änderungen AChanges (OpenChanges): Index gegen Platte. ATotal: Zahl aller Änderungen.
/// </summary>
function UnstagedTexts(const AVcs: IAtlasVersionControl; const AChanges: TArray<TAtlasVcsChange>;
  ALimit: TLoadLimit; ATotal: Integer): TArray<TSplitTexts>;
var
  mFrom, mCount, mIndex: Integer;
begin
  Result := nil;
  SetLength(Result, Length(AChanges));
  mFrom := 0;
  while mFrom < Length(AChanges) do
  begin
    mCount := Min(TAtlasVcsContentReader.BatchSize(AVcs), Length(AChanges) - mFrom);
    for mIndex := mFrom to mFrom + mCount - 1 do
    begin
      ALimit.Check(mIndex, ATotal);
      Result[mIndex] := DiskPart(AChanges[mIndex]);
    end;
    ReadIndex(AVcs, Result, mFrom, mCount);
    Inc(mFrom, mCount);
  end;
  Result := WithoutVanished(AVcs, AChanges, Result);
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
  mChanges, mFiles, mStaged: TArray<TAtlasVcsChange>;
  mChange: TAtlasVcsChange;
begin
  mFiles := nil;
  mStaged := nil;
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
      mStaged := mStaged + [mChange];
    end;
  end;
  Result := StagedTexts(AVcs, mStaged, ALimit, Length(mFiles));
  AStaged := Length(Result);
  Result := Result + UnstagedTexts(AVcs, OpenChanges(AStaging, mFiles), ALimit, Length(mFiles));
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
      AChanges.BaseText(OldPathOf(mTexts), mTexts.Old));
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
