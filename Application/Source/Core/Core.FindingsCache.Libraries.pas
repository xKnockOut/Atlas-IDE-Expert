/// <summary>Stand der Bibliotheken eines Projekts für den Befund-Cache: Lizenzdateien und ausgecheckter Git-Stand.
/// </summary>
/// <remarks>
/// Host-Rolle Core: was sbom-component-incomplete (#3614), license-not-allowed und license-review (#3615) von einer
/// Bibliothek lesen, für den Stand des Projekts im Befund-Cache (#3957). Die Stückliste selbst zu bilden dauerte in
/// großen Projekten Sekunden und stünde in keinem Verhältnis zu einem Lauf, der alles übernimmt; gestempelt wird
/// deshalb, was sie liest:
/// - Bibliotheksordner findet die Suche wie TSbomRoots: von jedem Ordner mit Units und jedem Such- und Bibliothekspfad
///   nach oben bis zum ersten Kennzeichen (.git, .svn, LICENSE*, LICENCE*, COPYING*, .nuspec, .dspec, außerhalb des
///   eigenen Projekts auch README* und .groupproj), im eigenen Projekt nur bis zur Wurzel seines Repositorys. Dazu der
///   Paketordner von GetIt. Ein Ordner zu viel kostet höchstens einen Treffer.
/// - Je Bibliotheksordner zählen die Namen der Kennzeichen, der Inhalt der Lizenz- und README-Dateien und der
///   Git-Stand: ausgecheckter Commit und alle Tags, denn die Version ist der Tag auf diesem Commit. Gelesen aus den
///   Dateien unter .git (auch Submodul und Worktree); git selbst startet hier nie.
/// - Die Wurzel des eigenen Repositorys ist keine Bibliothek: Ein eigener Commit ändert den Stand nicht. Liegen die
///   Projekte in verschiedenen Repositorys, ist jedes für die anderen eine.
/// - Programme ohne eigenen Arbeitsbereich (#4338): Jede .dproj wertet der Stand so aus wie die Stückliste (Release und
///   Win32, wenn es sie gibt) und nimmt ihre Suchpfade und die Ordner ihrer Units dazu. Eine Datei, die sich nicht
///   auswerten lässt, zählt nur mit ihrem Inhalt; aus ihr entsteht auch keine Stückliste.
/// - Die Map-Datei neben der exe (#4338) sagt, welche Units gelinkt sind. Die Stückliste nimmt sie nur, wenn keine
///   Quelldatei jünger ist; deshalb zählen ihr Inhalt und die Namen der Quelldateien, die jünger sind. Nur hier
///   entscheidet der Zeitstempel, und nur bei Projekten mit Map-Datei.
/// </remarks>
unit Core.FindingsCache.Libraries;

interface

uses
  System.SysUtils,
  System.Classes,
  System.Generics.Collections,
  Core.FindingsCache.Stamps;

type
  /// <summary>Sammelt Ordner und bildet den Stand der Bibliotheken, zu denen sie gehören.</summary>
  TCoreFindingsLibraries = class
  private type
    /// <summary>Kennzeichen eines Ordners.</summary>
    TMarks = record
      /// <summary>Kennzeichnet überall eine Bibliothek.</summary>
      Strong: Boolean;
      /// <summary>Kennzeichnet nur außerhalb des eigenen Projekts eine Bibliothek.</summary>
      Weak: Boolean;
      /// <summary>Namen aller Kennzeichen; hinter Lizenz- und README-Dateien steht ihr Inhalt erst in LinesOf.
      /// </summary>
      Names: TArray<string>;
    end;
  private
    FStamps: ICoreContentStamps;
    /// <summary>Ordner mit Units und Suchpfade, je einmal.</summary>
    FFolders: TDictionary<string, Boolean>;
    /// <summary>Wurzeln der eigenen Projekte.</summary>
    FOwnRoots: TDictionary<string, Boolean>;
    /// <summary>Ordner → Kennzeichen, je Ordner einmal gelesen.</summary>
    FMarks: TDictionary<string, TMarks>;
    /// <summary>Projektdateien (.dproj), deren Programme eine Stückliste haben können.</summary>
    FProjects: TDictionary<string, Boolean>;
    /// <summary>Quelldateien der Projekte, für das Alter der Map-Dateien.</summary>
    FSources: TDictionary<string, Boolean>;
    /// <summary>Dateien aus FSources mit ihrer Änderungszeit, erst für die erste Map-Datei gelesen; nil = noch nicht.
    /// </summary>
    FSourceTimes: TArray<TPair<string, TDateTime>>;
    FVariables: TArray<TPair<string, string>>;
    FCheckpoint: TProc;
    /// <summary>Kennzeichen des Ordners AFolder.</summary>
    function MarksOf(const AFolder: string): TMarks;
    /// <summary>Wurzel des Repositorys, in dem AFolder liegt; ohne Repository der Ordner selbst.</summary>
    function RepositoryOf(const AFolder: string): string;
    /// <summary>Nimmt den Bibliotheksordner zu AFolder in AFound auf, gesehen vom eigenen Projekt AOwnRoot aus. ASeen:
    /// Ordner, von denen aus schon gesucht wurde.</summary>
    procedure FindFrom(const AFolder, AOwnRoot: string; ASeen, AFound: TDictionary<string, Boolean>);
    /// <summary>Wertet die Projektdateien aus: nimmt ihre Suchpfade und die Ordner ihrer Units auf und den Stand ihrer
    /// Map-Dateien in ALines.</summary>
    procedure AddProjects(ALines: TStrings);
    /// <summary>Änderungszeiten der Dateien aus FSources.</summary>
    function SourceTimes: TArray<TPair<string, TDateTime>>;
    /// <summary>Stand der Map-Datei AMapFile in ALines, dazu AMainSource (.dpr, .dpk) und die Quellen, die jünger sind
    /// (dann gilt sie für die Stückliste nicht); ohne Datei nichts.</summary>
    procedure AddMap(const AMapFile, AMainSource: string; ALines: TStrings);
    /// <summary>Stand des Bibliotheksordners AFolder: Kennzeichen, Lizenztexte und Git-Stand.</summary>
    procedure AddLines(const AFolder: string; ALines: TStrings);
    /// <summary>Ausgecheckter Commit und Tags der Arbeitskopie in AFolder.</summary>
    procedure AddRepository(const AFolder: string; ALines: TStrings);
    /// <summary>Stand aller Dateien unter AFolder samt Unterordnern (einzeln abgelegte Tags).</summary>
    procedure AddTags(const AFolder: string; ALines: TStrings);
  public
    /// <summary>Ohne Ordner; AStamps liefert den Inhalt der Dateien.</summary>
    constructor Create(const AStamps: ICoreContentStamps);
    destructor Destroy; override;
    /// <summary>Nimmt den Ordner AFolder auf (absolut; '' zählt nicht): Er enthält Units oder ist ein Suchpfad.
    /// </summary>
    procedure AddFolder(const AFolder: string);
    /// <summary>Nimmt den Ordner AFolder eines geprüften Projekts auf: Sein Repository ist eigener Code.</summary>
    procedure AddOwnFolder(const AFolder: string);
    /// <summary>Nimmt das Projekt AProjectFile auf (absolut; '' und fehlende Dateien zählen nicht): seine Suchpfade,
    /// die Ordner seiner Units und die Map-Datei neben seiner exe.</summary>
    procedure AddProject(const AProjectFile: string);
    /// <summary>Nimmt die Quelldatei AFileName auf: Ist sie jünger als eine Map-Datei, gilt diese nicht.</summary>
    procedure AddSource(const AFileName: string);
    /// <summary>Variablen für die Auswertung der Projekte aus AddProject; die zuerst genannten gelten.</summary>
    procedure AddVariables(const AVariables: TArray<TPair<string, string>>);
    /// <summary>Stand aller Bibliotheken und Map-Dateien als Zeilen, unabhängig von der Reihenfolge der Ordner; leer
    /// ohne Bibliothek und Map-Datei oder ohne eigenes Projekt.</summary>
    function Lines: TArray<string>;
    /// <summary>Wird vor jedem Ordner gerufen, dessen Kennzeichen gelesen werden, und darf mit EAbort abbrechen; nil =
    /// nie.</summary>
    property Checkpoint: TProc read FCheckpoint write FCheckpoint;
  end;

implementation

uses
  System.StrUtils,
  Atlas.Text.Files,
  Atlas.Text.PathKeys,
  Atlas.Common.Projects.Contract,
  Atlas.Common.Projects.DprojReader,
  Atlas.Common.Projects.Paths,
  Atlas.Common.Sbom.Root,
  Atlas.Common.Sbom.Roots,
  Core.Sbom;

const
  /// <summary>Ordner bzw. Dateien einer Arbeitskopie.</summary>
  cGit = '.git';
  cSvn = '.svn';
  /// <summary>Anfänge der Dateinamen, deren Inhalt zählt: Lizenzen, dahinter README (sagt bei zwei Lizenzen, ob eine
  /// davon genügt).</summary>
  cLicensePrefixes: array[0..2] of string = ('LICENSE', 'LICENCE', 'COPYING');
  cReadmePrefix = 'README';
  cStrongExtensions: array[0..1] of string = ('.nuspec', '.dspec');
  cWeakExtension = '.groupproj';
  /// <summary>So viele Ebenen nach oben sucht RepositoryOf, wie TSbomRoots.</summary>
  cMaxLevels = 8;
  cGitFolderPrefix = 'gitdir:';
  cReferencePrefix = 'ref:';
  cMapExtension = '.map';

/// <summary>True, wenn der Dateiname AName mit einem Eintrag aus cLicensePrefixes beginnt.</summary>
function IsLicense(const AName: string): Boolean;
var
  mPrefix: string;
begin
  Result := False;
  for mPrefix in cLicensePrefixes do
  begin
    Result := Result or StartsText(mPrefix, AName);
  end;
end;

/// <summary>Ordner über AFolder; '' an der Wurzel.</summary>
function ParentOf(const AFolder: string): string;
begin
  Result := TProjectPaths.DirectoryOf(AFolder);
  if TPathKeys.Same(Result, AFolder) then
  begin
    Result := '';
  end;
end;

/// <summary>Ordner, den der Text einer Verweisdatei nennt, relativ zu AFolder; '' ohne.</summary>
function LinkedFolder(const AFolder, AText: string): string;
begin
  Result := Trim(AText);
  if Result <> '' then
  begin
    Result := TProjectPaths.Combine(AFolder, Result);
  end;
end;

/// <summary>Wertet AFileName mit AVariables so aus wie die Stückliste ohne Angaben; False, wenn die Datei fehlt oder
/// sich nicht auswerten lässt.</summary>
function TryLoad(const AFileName: string; const AVariables: TArray<TPair<string, string>>;
  out AProject: TProjectInfo): Boolean;
var
  mOptions: TDprojOptions;
begin
  Result := False;
  AProject := Default(TProjectInfo);
  if not FileExists(AFileName) then
  begin
    Exit;
  end;
  mOptions := Default(TDprojOptions);
  mOptions.Variables := AVariables;
  mOptions.FileExists :=
    function(AName: string): Boolean
    begin
      Result := FileExists(AName);
    end;
  try
    AProject := TDprojReader.Load(AFileName, mOptions, nil);
    TCoreSbom.DefaultTarget(AProject, mOptions.Config, mOptions.Platform);
    if (mOptions.Config <> '') or (mOptions.Platform <> '') then
    begin
      AProject := TDprojReader.Load(AFileName, mOptions, nil);
    end;
    Result := True;
  except
    // Ungültiges XML oder gerade gesperrt: Auch die Stückliste kommt nicht zustande.
    on EProjectError do
      Result := False;
    on EStreamError do
      Result := False;
  end;
end;

{ TCoreFindingsLibraries }

constructor TCoreFindingsLibraries.Create(const AStamps: ICoreContentStamps);
begin
  inherited Create;
  FStamps := AStamps;
  FFolders := TDictionary<string, Boolean>.Create;
  FOwnRoots := TDictionary<string, Boolean>.Create;
  FMarks := TDictionary<string, TMarks>.Create;
  FProjects := TDictionary<string, Boolean>.Create;
  FSources := TDictionary<string, Boolean>.Create;
end;

destructor TCoreFindingsLibraries.Destroy;
begin
  FSources.Free;
  FProjects.Free;
  FMarks.Free;
  FOwnRoots.Free;
  FFolders.Free;
  inherited Destroy;
end;

procedure TCoreFindingsLibraries.AddFolder(const AFolder: string);
begin
  if AFolder <> '' then
  begin
    FFolders.AddOrSetValue(TProjectPaths.Normalize(AFolder), True);
  end;
end;

procedure TCoreFindingsLibraries.AddOwnFolder(const AFolder: string);
begin
  if AFolder <> '' then
  begin
    FOwnRoots.AddOrSetValue(RepositoryOf(TProjectPaths.Normalize(AFolder)), True);
  end;
end;

procedure TCoreFindingsLibraries.AddProject(const AProjectFile: string);
begin
  if AProjectFile <> '' then
  begin
    FProjects.AddOrSetValue(TProjectPaths.Normalize(AProjectFile), True);
  end;
end;

procedure TCoreFindingsLibraries.AddSource(const AFileName: string);
begin
  FSources.AddOrSetValue(AFileName, True);
  FSourceTimes := nil;
end;

procedure TCoreFindingsLibraries.AddVariables(const AVariables: TArray<TPair<string, string>>);
begin
  if Length(FVariables) = 0 then
  begin
    FVariables := AVariables;
  end;
end;

function TCoreFindingsLibraries.SourceTimes: TArray<TPair<string, TDateTime>>;
var
  mSource: string;
  mTime: TDateTime;
  mCount: Integer;
begin
  if FSourceTimes = nil then
  begin
    SetLength(FSourceTimes, FSources.Count);
    mCount := 0;
    for mSource in FSources.Keys do
    begin
      if TTextFiles.LastWriteUtc(mSource, mTime) then
      begin
        FSourceTimes[mCount] := TPair<string, TDateTime>.Create(mSource, mTime);
        Inc(mCount);
      end;
    end;
    SetLength(FSourceTimes, mCount);
  end;
  Result := FSourceTimes;
end;

procedure TCoreFindingsLibraries.AddMap(const AMapFile, AMainSource: string; ALines: TStrings);
var
  mStamp: string;
  mSource: TPair<string, TDateTime>;
  mMapTime, mTime: TDateTime;
begin
  mStamp := FStamps.StampOf(AMapFile);
  if mStamp = '' then
  begin
    Exit;
  end;
  ALines.Add(AMapFile + '|' + mStamp);
  TTextFiles.LastWriteUtc(AMapFile, mMapTime);
  if TTextFiles.LastWriteUtc(AMainSource, mTime) and (mTime > mMapTime) then
  begin
    ALines.Add(AMapFile + '|' + AMainSource);
  end;
  for mSource in SourceTimes do
  begin
    if mSource.Value > mMapTime then
    begin
      ALines.Add(AMapFile + '|' + mSource.Key);
    end;
  end;
end;

procedure TCoreFindingsLibraries.AddProjects(ALines: TStrings);
var
  mFile, mFolder: string;
  mProject: TProjectInfo;
  mUnit: TProjectUnit;
begin
  for mFile in FProjects.Keys do
  begin
    if Assigned(FCheckpoint) then
    begin
      FCheckpoint();
    end;
    if not TryLoad(mFile, FVariables, mProject) then
    begin
      Continue;
    end;
    for mFolder in mProject.SearchPaths do
    begin
      AddFolder(mFolder);
    end;
    for mUnit in mProject.Units do
    begin
      AddFolder(TProjectPaths.DirectoryOf(mUnit.FileName));
    end;
    AddMap(TProjectPaths.Combine(TSbom.OutputFolder(mProject), TProjectPaths.BaseName(mFile) + cMapExtension),
      mProject.MainSource, ALines);
  end;
end;

function TCoreFindingsLibraries.MarksOf(const AFolder: string): TMarks;
var
  mSearch: TSearchRec;
  mStrong, mWeak: Boolean;
begin
  if FMarks.TryGetValue(AFolder, Result) then
  begin
    Exit;
  end;
  if Assigned(FCheckpoint) then
  begin
    FCheckpoint();
  end;
  Result := Default(TMarks);
  if FindFirst(IncludeTrailingPathDelimiter(AFolder) + '*', TTextFiles.cAnyEntry, mSearch) = 0 then
  begin
    try
      repeat
        mStrong := MatchText(mSearch.Name, [cGit, cSvn]);
        mWeak := False;
        if (mSearch.Attr and faDirectory) = 0 then
        begin
          mStrong := mStrong or IsLicense(mSearch.Name) or
            MatchText(ExtractFileExt(mSearch.Name), cStrongExtensions);
          mWeak := StartsText(cReadmePrefix, mSearch.Name) or SameText(ExtractFileExt(mSearch.Name), cWeakExtension);
        end;
        if mStrong or mWeak then
        begin
          Result.Names := Result.Names + [mSearch.Name];
        end;
        Result.Strong := Result.Strong or mStrong;
        Result.Weak := Result.Weak or mWeak;
      until FindNext(mSearch) <> 0;
    finally
      FindClose(mSearch);
    end;
  end;
  FMarks.Add(AFolder, Result);
end;

function TCoreFindingsLibraries.RepositoryOf(const AFolder: string): string;
var
  mFolder: string;
  mLevel: Integer;
begin
  mFolder := AFolder;
  for mLevel := 1 to cMaxLevels do
  begin
    if MatchText(cGit, MarksOf(mFolder).Names) or MatchText(cSvn, MarksOf(mFolder).Names) then
    begin
      Exit(mFolder);
    end;
    mFolder := ParentOf(mFolder);
    if mFolder = '' then
    begin
      Break;
    end;
  end;
  Result := AFolder;
end;

procedure TCoreFindingsLibraries.FindFrom(const AFolder, AOwnRoot: string; ASeen, AFound: TDictionary<string, Boolean>);
var
  mFolder: string;
  mInside: Boolean;
  mMarks: TMarks;
begin
  mInside := TSbomRoots.IsInside(AOwnRoot, AFolder);
  mFolder := AFolder;
  while (mFolder <> '') and not ASeen.ContainsKey(mFolder) and not (mInside and TPathKeys.Same(mFolder, AOwnRoot)) do
  begin
    ASeen.Add(mFolder, True);
    mMarks := MarksOf(mFolder);
    if mMarks.Strong or (mMarks.Weak and not mInside) then
    begin
      AFound.AddOrSetValue(mFolder, True);
      Exit;
    end;
    mFolder := ParentOf(mFolder);
  end;
end;

procedure TCoreFindingsLibraries.AddTags(const AFolder: string; ALines: TStrings);
var
  mSearch: TSearchRec;
  mName: string;
begin
  if FindFirst(IncludeTrailingPathDelimiter(AFolder) + '*', TTextFiles.cAnyEntry, mSearch) <> 0 then
  begin
    Exit;
  end;
  try
    repeat
      mName := IncludeTrailingPathDelimiter(AFolder) + mSearch.Name;
      if (mSearch.Attr and faDirectory) = 0 then
      begin
        ALines.Add(mName + '|' + FStamps.StampOf(mName));
      end
      else if not StartsStr('.', mSearch.Name) and not TTextFiles.IsLink(mSearch) then
      begin
        AddTags(mName, ALines);
      end;
    until FindNext(mSearch) <> 0;
  finally
    FindClose(mSearch);
  end;
end;

procedure TCoreFindingsLibraries.AddRepository(const AFolder: string; ALines: TStrings);
var
  mGit, mCommon, mHead, mCommit: string;
begin
  mGit := TProjectPaths.Combine(AFolder, cGit);
  // Submodul und Worktree: .git ist eine Datei, die den Ordner nennt.
  mHead := TTextFiles.ReadQuietly(mGit);
  if StartsText(cGitFolderPrefix, mHead) then
  begin
    mGit := LinkedFolder(AFolder, Copy(mHead, Length(cGitFolderPrefix) + 1, MaxInt));
  end;
  mCommon := LinkedFolder(mGit, TTextFiles.ReadQuietly(TProjectPaths.Combine(mGit, 'commondir')));
  if mCommon = '' then
  begin
    mCommon := mGit;
  end;
  mHead := Trim(TTextFiles.ReadQuietly(TProjectPaths.Combine(mGit, 'HEAD')));
  mCommit := mHead;
  if StartsText(cReferencePrefix, mHead) then
  begin
    // Ohne eigene Datei steht der Branch in packed-refs, das unten ganz zählt; dann sagt sein Name, welcher.
    mCommit := Trim(TTextFiles.ReadQuietly(TProjectPaths.Combine(mCommon,
      Trim(Copy(mHead, Length(cReferencePrefix) + 1, MaxInt)))));
    if mCommit = '' then
    begin
      mCommit := mHead;
    end;
  end;
  ALines.Add(AFolder + '|commit|' + mCommit);
  ALines.Add(AFolder + '|packed|' + FStamps.StampOf(TProjectPaths.Combine(mCommon, 'packed-refs')));
  // Neuere Ablage der Verweise (reftable): Jede Änderung schreibt diese Liste neu.
  ALines.Add(AFolder + '|reftable|' + FStamps.StampOf(TProjectPaths.Combine(mCommon, 'reftable/tables.list')) + '|' +
    FStamps.StampOf(TProjectPaths.Combine(mGit, 'reftable/tables.list')));
  AddTags(TProjectPaths.Combine(mCommon, 'refs/tags'), ALines);
end;

procedure TCoreFindingsLibraries.AddLines(const AFolder: string; ALines: TStrings);
var
  mMarks: TMarks;
  mName, mLine: string;
begin
  mMarks := MarksOf(AFolder);
  for mName in mMarks.Names do
  begin
    mLine := AFolder + '|' + mName;
    if IsLicense(mName) or StartsText(cReadmePrefix, mName) then
    begin
      mLine := mLine + '|' + FStamps.StampOf(TProjectPaths.Combine(AFolder, mName));
    end;
    ALines.Add(mLine);
  end;
  if MatchText(cGit, mMarks.Names) then
  begin
    AddRepository(AFolder, ALines);
  end;
end;

function TCoreFindingsLibraries.Lines: TArray<string>;
var
  mSeen, mFound: TDictionary<string, Boolean>;
  mOwnRoot, mFolder: string;
  mLines: TStringList;
  mIndex: Integer;
begin
  Result := nil;
  mFound := TDictionary<string, Boolean>.Create;
  mLines := TStringList.Create;
  try
    if FOwnRoots.Count > 0 then
    begin
      AddProjects(mLines);
    end;
    for mOwnRoot in FOwnRoots.Keys do
    begin
      mSeen := TDictionary<string, Boolean>.Create;
      try
        for mFolder in FFolders.Keys do
        begin
          FindFrom(mFolder, mOwnRoot, mSeen, mFound);
          FindFrom(TSbomRoots.CatalogPackageOf(mFolder), mOwnRoot, mSeen, mFound);
        end;
      finally
        mSeen.Free;
      end;
    end;
    for mFolder in mFound.Keys do
    begin
      AddLines(mFolder, mLines);
    end;
    mLines.Sort;
    SetLength(Result, mLines.Count);
    for mIndex := 0 to mLines.Count - 1 do
    begin
      Result[mIndex] := mLines[mIndex];
    end;
  finally
    mLines.Free;
    mFound.Free;
  end;
end;

end.
