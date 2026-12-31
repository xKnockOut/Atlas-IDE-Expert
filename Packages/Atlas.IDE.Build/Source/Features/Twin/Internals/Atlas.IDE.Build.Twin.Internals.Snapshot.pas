/// <summary>Bau-Zwilling: legt vor dem Bau die Kopie des Arbeitsstands an.</summary>
/// <remarks>
/// Bau-Zwilling (#2303), Vorbereitung eines Laufs ohne VCL und Open Tools API: findet die Wurzel der Arbeitskopie und
/// was die Versionsverwaltung ignoriert, gleicht die Kopie ab (Atlas.IDE.Build.Twin.Internals.CopyFiles) und sagt,
/// welches Projekt die zweite IDE öffnet.
/// - Ohne Versionsverwaltung wird der Ordner des Projekts bzw. der Gruppe kopiert.
/// - Ein ganz ignorierter Ordner (Ausgaben) bleibt weg. git nennt aber auch einen Ordner, in dem nur einzeln ignorierte
///   Dateien liegen (*.res), und dazu seinen Inhalt: Den durchsucht der Abgleich, der Compiler braucht die Dateien.
///   Vor Version 2.27 nannte git den Inhalt nicht; ein solcher Ordner fehlt dann in der Kopie.
/// - Nennt das Projekt einen Pfad, der in der Kopie nicht gilt (relativ aus der Wurzel hinaus oder fest in sie hinein),
///   baut der Zwilling im Arbeitsordner und sagt das: In der Kopie fände der Compiler die Dateien nicht oder schriebe
///   seine Ausgaben in den Arbeitsordner. Ebenso, wenn die Wurzel ohne Versionsverwaltung ein ganzes Laufwerk wäre.
/// - Feste Ausgabeordner außerhalb der Wurzel hindern den Bau aus der Kopie nicht; die Zeile über den Abgleich nennt
///   sie, weil Zwilling und eigene IDE dort dieselben Dateien schreiben.
/// - Ein Projekt ohne Datei (die Vorgabegruppe der IDE) startet nicht.
/// - Dazu nennt sie Revision, geänderte und ungespeicherte Dateien des Stands, aus dem gebaut wird (für das Fenster).
///   Ungespeicherte Dateien außerhalb der Wurzel (etwa eine Bibliothek mit festem Suchpfad) gehören nicht dazu: Der
///   Compiler liest sie von der Platte. Ihre Zahl steht in der Zeile über den Abgleich.
/// - Vor dem Abgleich nimmt sie die Sperre der Kopie und gibt sie mit dem Ergebnis weiter; der Ablauf hält sie bis zum
///   Ende des Laufs. Hat ein anderer Lauf sie (zweite IDE mit derselben Arbeitskopie), bleibt die Kopie unberührt.
/// - Lässt sich der Stand nicht kopieren, startet der Lauf nicht: Ein Ergebnis aus einem halben Stand wäre falsch.
/// Nur aus einem Hintergrund-Thread aufrufen (Dateien, Prozess der Versionsverwaltung).</remarks>
unit Atlas.IDE.Build.Twin.Internals.Snapshot;

interface

uses
  System.SysUtils,
  Atlas.IDE.Build.Twin.Contract.Run,
  Atlas.VersionControl.Repository.Contract,
  Atlas.IDE.Build.Twin.Contract;

type
  /// <summary>Auftrag für die Vorbereitung eines Laufs.</summary>
  TAtlasTwinSnapshotRequest = record
    /// <summary>Gruppe oder Projekt, das gebaut werden soll.</summary>
    Project: string;
    /// <summary>Ordner, unter dem die Kopien liegen.</summary>
    Base: string;
    /// <summary>Ungespeicherte Puffer der IDE.</summary>
    Buffers: TArray<TAtlasTwinBuffer>;
    /// <summary>Öffnet die Arbeitskopie eines Ordners; nil bzw. Ergebnis ohne Arbeitskopie = keine.</summary>
    Open: TFunc<string, IAtlasVersionControl>;
    /// <summary>Soll die Vorbereitung enden? nil = nie.</summary>
    Cancelled: TFunc<Boolean>;
  end;

  /// <summary>Bereitet einen Lauf vor.</summary>
  TAtlasTwinPreparation = class
  public const
    /// <summary>So viele Tage bleibt eine unbenutzte Kopie liegen.</summary>
    cKeepDays = 30;
  public
    /// <summary>Gleicht die Kopie ab und liefert, woraus der Lauf baut.</summary>
    class function Prepare(const ARequest: TAtlasTwinSnapshotRequest): TAtlasTwinPrepared; static;
  end;

implementation

uses
  System.Classes,
  System.StrUtils,
  System.DateUtils,
  System.Generics.Collections,
  Atlas.Text.Files,
  Atlas.Text.Names,
  Atlas.Plugin.Files.FolderNames,
  Atlas.IDE.Build.Twin.Internals.CopyLock,
  Atlas.IDE.Build.Twin.Internals.CopyFiles,
  Atlas.IDE.Build.Twin.Internals.Texts;

/// <summary>Liegt die Datei AFileName in einem der ignorierten Ordner AIgnored unter ARoot?</summary>
function LiesInIgnored(const AFileName, ARoot: string; const AIgnored: TArray<string>): Boolean;
var
  mRelative, mPath: string;
begin
  Result := False;
  mRelative := TTextNames.RelativeTo(ARoot, AFileName).Replace('\', '/');
  for mPath in AIgnored do
  begin
    Result := Result or StartsText(mPath + '/', mRelative);
  end;
end;

/// <summary>Die Pfade AIgnored ohne Ordner, aus denen auch der Inhalt darin steht: Ignoriert ist dort nur, was einzeln
/// genannt ist.</summary>
function WithoutListedFolders(const AIgnored: TArray<string>): TArray<string>;
var
  mFolders: TDictionary<string, Boolean>;
  mKept: TList<string>;
  mPath: string;
  mAt: Integer;
begin
  mFolders := TDictionary<string, Boolean>.Create;
  mKept := TList<string>.Create;
  try
    for mPath in AIgnored do
    begin
      mAt := mPath.LastIndexOf('/');
      while mAt > 0 do
      begin
        mFolders.AddOrSetValue(mPath.Substring(0, mAt), True);
        mAt := mPath.Substring(0, mAt).LastIndexOf('/');
      end;
    end;
    for mPath in AIgnored do
    begin
      if not mFolders.ContainsKey(mPath) then
      begin
        mKept.Add(mPath);
      end;
    end;
    Result := mKept.ToArray;
  finally
    mKept.Free;
    mFolders.Free;
  end;
end;

/// <summary>Arbeitskopie, zu der das Projekt gehört; nil ohne.</summary>
function WorkingCopyOf(const ARequest: TAtlasTwinSnapshotRequest): IAtlasVersionControl;
begin
  Result := nil;
  if Assigned(ARequest.Open) then
  begin
    Result := ARequest.Open(ExtractFileDir(ARequest.Project));
  end;
  if (Result <> nil) and (Result.WorkingCopy.Root = '') then
  begin
    Result := nil;
  end;
end;

/// <summary>Setzt Wurzel und Ausschlüsse in AOrder: die Arbeitskopie AVcs, ohne sie (oder wenn das Projekt selbst
/// ignoriert ist) den Ordner des Projekts.</summary>
procedure FindRoot(const ARequest: TAtlasTwinSnapshotRequest; const AVcs: IAtlasVersionControl;
  var AOrder: TAtlasTwinSnapshotOrder);
var
  mIgnored: IAtlasVcsIgnored;
begin
  AOrder.Root := ExtractFileDir(ARequest.Project);
  AOrder.Versioned := False;
  if AVcs = nil then
  begin
    Exit;
  end;
  // Ohne Antwort der Versionsverwaltung gilt die Wurzel trotzdem; Ausgaben bleiben dann nach ihrer Endung weg.
  AOrder.Versioned := Supports(AVcs, IAtlasVcsIgnored, mIgnored) and
    (mIgnored.IgnoredPaths(AOrder.Ignored) = TAtlasVcsOutcome.Ok);
  if LiesInIgnored(ARequest.Project, AVcs.WorkingCopy.Root, AOrder.Ignored) then
  begin
    AOrder.Versioned := False;
    // Die Pfade gelten ab der Wurzel der Arbeitskopie, nicht ab dem Ordner des Projekts.
    AOrder.Ignored := nil;
    Exit;
  end;
  AOrder.Root := AVcs.WorkingCopy.Root;
  AOrder.Ignored := WithoutListedFolders(AOrder.Ignored);
end;

/// <summary>Die Puffer aus ABuffers, deren Datei unter ARoot liegt; nur sie kommen in die Kopie.</summary>
function BuffersBelow(const ARoot: string; const ABuffers: TArray<TAtlasTwinBuffer>): TArray<TAtlasTwinBuffer>;
var
  mBuffer: TAtlasTwinBuffer;
begin
  Result := nil;
  for mBuffer in ABuffers do
  begin
    if not SameFileName(TTextNames.RelativeTo(ARoot, mBuffer.FileName), mBuffer.FileName) then
    begin
      Result := Result + [mBuffer];
    end;
  end;
end;

/// <summary>Trägt in APrepared ein, welcher Stand gebaut wird: Revision, geänderte Dateien und davon die
/// ungespeicherten ABuffers.</summary>
procedure DescribeState(const AVcs: IAtlasVersionControl; const ABuffers: TArray<TAtlasTwinBuffer>;
  var APrepared: TAtlasTwinPrepared);
var
  mHead: TAtlasVcsHead;
  mChanges: TArray<TAtlasVcsChange>;
  mChange: TAtlasVcsChange;
  mBuffer: TAtlasTwinBuffer;
  mFiles: TStringList;
begin
  mFiles := TStringList.Create;
  try
    mFiles.CaseSensitive := False;
    mFiles.Sorted := True;
    mFiles.Duplicates := dupIgnore;
    if (AVcs <> nil) and (AVcs.Head(mHead) = TAtlasVcsOutcome.Ok) then
    begin
      APrepared.Revision := mHead.Revision;
    end;
    if (AVcs <> nil) and (AVcs.Changes(mChanges) = TAtlasVcsOutcome.Ok) then
    begin
      for mChange in mChanges do
      begin
        mFiles.Add(mChange.Path);
      end;
    end;
    for mBuffer in ABuffers do
    begin
      mFiles.Add(mBuffer.FileName);
    end;
    APrepared.Changed := mFiles.Count;
    APrepared.Unsaved := Length(ABuffers);
  finally
    mFiles.Free;
  end;
end;

/// <summary>Warum der Zwilling AProject im Arbeitsordner statt in der Kopie nach AOrder baut; '' = er baut die Kopie.
/// </summary>
function WhyInPlace(const AProject: string; const AOrder: TAtlasTwinSnapshotOrder): string;
var
  mOutside: TArray<string>;
begin
  Result := '';
  if not AOrder.Versioned and TAtlasTwinSnapshot.IsWholeDrive(AOrder.Root) then
  begin
    Result := TAtlasTwinStrings.Fmt(TAtlasTwinTextId.MsgSnapshotWholeDrive, [AOrder.Root]);
    Exit;
  end;
  mOutside := TAtlasTwinSnapshot.OutsidePaths(AProject, AOrder.Root);
  if Length(mOutside) > 0 then
  begin
    Result := TAtlasTwinStrings.Fmt(TAtlasTwinTextId.MsgSnapshotOutside, [mOutside[0]]);
  end;
end;

/// <summary>Zeile für das Meldungsfenster über den Abgleich ACopied; AForeign ungespeicherte Dateien liegen außerhalb
/// seiner Wurzel.</summary>
function CopiedNote(const ACopied: TAtlasTwinSnapshotResult; AForeign: Integer): string;
begin
  Result := TAtlasTwinStrings.Fmt(TAtlasTwinTextId.MsgSnapshot, [ACopied.Files, ACopied.Copied, ACopied.Buffers]);
  if ACopied.Skipped + ACopied.Links > 0 then
  begin
    Result := Result + TAtlasTwinStrings.Fmt(TAtlasTwinTextId.MsgSnapshotMissing, [ACopied.Skipped, ACopied.Links]);
  end;
  if AForeign > 0 then
  begin
    Result := Result + TAtlasTwinStrings.Fmt(TAtlasTwinTextId.MsgSnapshotForeign, [AForeign]);
  end;
end;

/// <summary>Satz über feste Ausgabeordner von AProject außerhalb von ARoot; '' ohne solche.</summary>
function FixedOutputsNote(const AProject, ARoot: string): string;
var
  mFolders: TArray<string>;
begin
  Result := '';
  mFolders := TAtlasTwinSnapshot.FixedOutputs(AProject, ARoot);
  if Length(mFolders) > 0 then
  begin
    Result := TAtlasTwinStrings.Fmt(TAtlasTwinTextId.MsgSnapshotFixed, [string.Join(', ', mFolders)]);
  end;
end;

/// <summary>Warum aus dem Abgleich ACopied nicht gebaut werden kann; '' = es geht.</summary>
function WhyUnusable(const ACopied: TAtlasTwinSnapshotResult): string;
begin
  Result := '';
  if ACopied.Error <> '' then
  begin
    Result := TAtlasTwinStrings.Fmt(TAtlasTwinTextId.MsgSnapshotFailed, [ACopied.Error]);
  end
  else if ACopied.Cancelled then
  begin
    Result := TAtlasTwinStrings.Text(TAtlasTwinTextId.MsgSnapshotAborted);
  end;
end;

/// <summary>Sperrt die Kopie nach AOrder für diesen Lauf; ohne Sperre steht der Grund in APrepared.</summary>
function LockCopy(const AOrder: TAtlasTwinSnapshotOrder; out ALock: IAtlasTwinCopyLock;
  var APrepared: TAtlasTwinPrepared): Boolean;
var
  mOpened: TTextExclusiveOpen;
  mError: string;
begin
  mOpened := TAtlasTwinCopyLocks.Take(AOrder.Target, ALock, mError);
  Result := mOpened = TTextExclusiveOpen.Opened;
  APrepared.CopyInUse := mOpened = TTextExclusiveOpen.Locked;
  if APrepared.CopyInUse then
  begin
    APrepared.Error := TAtlasTwinStrings.Fmt(TAtlasTwinTextId.MsgCopyInUse, [AOrder.Root]);
  end
  else if not Result then
  begin
    APrepared.Error := TAtlasTwinStrings.Fmt(TAtlasTwinTextId.MsgSnapshotFailed, [mError]);
  end;
end;

{ TAtlasTwinPreparation }

class function TAtlasTwinPreparation.Prepare(const ARequest: TAtlasTwinSnapshotRequest): TAtlasTwinPrepared;
var
  mOrder: TAtlasTwinSnapshotOrder;
  mCopied: TAtlasTwinSnapshotResult;
  mVcs: IAtlasVersionControl;
  mLock: IAtlasTwinCopyLock;
begin
  Result := Default(TAtlasTwinPrepared);
  if not FileExists(ARequest.Project) then
  begin
    Result.Error := TAtlasTwinStrings.Fmt(TAtlasTwinTextId.MsgProjectMissing, [ARequest.Project]);
    Exit;
  end;
  mVcs := WorkingCopyOf(ARequest);
  mOrder := Default(TAtlasTwinSnapshotOrder);
  mOrder.Cancelled := ARequest.Cancelled;
  FindRoot(ARequest, mVcs, mOrder);
  mOrder.Buffers := BuffersBelow(mOrder.Root, ARequest.Buffers);
  Result.Note := WhyInPlace(ARequest.Project, mOrder);
  if Result.Note <> '' then
  begin
    Result.Project := ARequest.Project;
    // Gebaut wird der gespeicherte Stand.
    DescribeState(mVcs, nil, Result);
    Exit;
  end;
  mOrder.Target := TAtlasFolderNames.Below(ARequest.Base, mOrder.Root);
  TAtlasTwinSnapshot.DeleteOld(ARequest.Base, TTimeZone.Local.ToUniversalTime(Now), cKeepDays);
  if not LockCopy(mOrder, mLock, Result) then
  begin
    Exit;
  end;
  mCopied := TAtlasTwinSnapshot.Update(mOrder);
  Result.Error := WhyUnusable(mCopied);
  if Result.Error <> '' then
  begin
    // Aus dieser Kopie baut niemand.
    mLock.Release;
    Exit;
  end;
  DescribeState(mVcs, mOrder.Buffers, Result);
  Result.Lock := mLock;
  Result.Root := mOrder.Root;
  Result.Copy := mOrder.Target;
  Result.Project := TAtlasTwinSnapshot.Moved(ARequest.Project, mOrder.Root, mOrder.Target);
  Result.Note := CopiedNote(mCopied, Length(ARequest.Buffers) - Length(mOrder.Buffers)) +
    FixedOutputsNote(ARequest.Project, mOrder.Root);
end;

end.
