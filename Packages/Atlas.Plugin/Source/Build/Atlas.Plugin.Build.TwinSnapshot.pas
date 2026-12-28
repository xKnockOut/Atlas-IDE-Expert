/// <summary>Bau-Zwilling: Kopie des Arbeitsstands, aus der im Hintergrund gebaut wird.</summary>
/// <remarks>
/// Bau-Zwilling (#2303), Kopie des Arbeitsstands ohne VCL, Open Tools API und Prozesse: MSBuild oder die zweite
/// IDE baut nicht im Arbeitsordner des Benutzers, sondern in einer Kopie. So stört das Weiterschreiben den Bau nicht,
/// ungespeicherte Puffer sind dabei, und Ausgaben mit relativem Ordner landen in der Kopie statt neben denen der
/// eigenen IDE. Feste Ausgabeordner außerhalb der Wurzel (und Packages ohne eigenen Ausgabeordner) teilen sich beide.
/// - Update gleicht die Kopie mit der Wurzel ab. Es kopiert nur Dateien, deren Größe oder Zeit sich seit dem letzten
///   Abgleich geändert hat (Merkdatei .atlas-twin in der Kopie), und löscht nur, was es selbst einmal kopiert hat: Die
///   Ausgaben des Zwillings bleiben liegen, der nächste make übersetzt nur Geändertes.
/// - Eine kopierte Datei bekommt die aktuelle Zeit. make vergleicht die Zeit der Quelle mit der in der .dcu; mit der
///   Zeit des Originals bliebe eine .dcu nach einem Wechsel auf einen älteren Stand gültig.
/// - Weggelassen werden Verwaltungsdaten (.git, .svn, .hg), __history, __recovery, Desktop- und Sicherungsdateien und
///   was die Versionsverwaltung ignoriert; ignorierte Einzeldateien, die der Compiler liest (.inc, .res …), kommen
///   mit. Ohne Versionsverwaltung fehlen Ausgaben nach ihrer Endung.
/// - Verknüpfungen auf Ordner werden nicht verfolgt; das Ergebnis nennt ihre Zahl.
/// - Ein nicht lesbarer Ordner ist ein Fehler, auch wenn die Aufzählung erst mittendrin abbricht (Netzordner fort): Als
///   leer gewertet, verschwänden seine Dateien aus der Kopie.
/// - OutsidePaths nennt Pfade der Projekte, die in der Kopie nicht gelten: relative, die aus der Wurzel hinausführen,
///   zeigten ins Leere, feste in die Wurzel zeigten auf das Original. Der Zwilling baut dann im Original.
/// - FixedOutputs nennt feste Ausgabeordner außerhalb der Wurzel. Der Bau aus der Kopie geht damit, aber Zwilling und
///   eigene IDE schreiben dort dieselben Dateien. Umgelenkt werden sie nicht: Andere Projekte und Programme erwarten
///   sie an ihrer Stelle. Ordner mit einer Variablen vorn bleiben ungenannt, ihren Wert kennt nur der Bau.
/// - Ausgaben eines Submoduls kommen mit, weil die Versionsverwaltung sie nicht als ignoriert nennt; das kostet nur
///   Platz.
/// - Die Kopie gehört genau einem Lauf: Wer Update aufruft, hält ihre Sperre (Atlas.Plugin.Build.TwinCopyLock) vom
///   Abgleich bis zum Ende seines Baus. DeleteOld nimmt sie selbst und lässt eine gesperrte Kopie stehen.
/// Nur aus einem Hintergrund-Thread aufrufen: Update liest und schreibt viele Dateien.</remarks>
unit Atlas.Plugin.Build.TwinSnapshot;

interface

uses
  System.SysUtils;

type
  /// <summary>Ungespeicherter Text einer Datei, fertig in der Kodierung der Datei.</summary>
  TAtlasTwinBuffer = record
    /// <summary>Datei des Originals.</summary>
    FileName: string;
    /// <summary>Inhalt in der Kodierung der Datei.</summary>
    Content: TBytes;
  end;

  /// <summary>Auftrag für einen Abgleich.</summary>
  TAtlasTwinSnapshotOrder = record
    /// <summary>Ordner, der kopiert wird (Wurzel der Arbeitskopie bzw. Ordner des Projekts).</summary>
    Root: string;
    /// <summary>Ordner der Kopie.</summary>
    Target: string;
    /// <summary>Root ist eine Arbeitskopie: Ignored gilt, Ausgaben nach Endung bleiben unbeachtet.</summary>
    Versioned: Boolean;
    /// <summary>Ignorierte Dateien und Ordner relativ zu Root, mit "/"; einen genannten Ordner durchsucht der Abgleich
    /// nicht.</summary>
    Ignored: TArray<string>;
    /// <summary>Ungespeicherte Puffer; sie gehen der Datei auf der Platte vor, außerhalb von Root zählen sie nicht.
    /// </summary>
    Buffers: TArray<TAtlasTwinBuffer>;
    /// <summary>Soll der Abgleich enden? nil = nie.</summary>
    Cancelled: TFunc<Boolean>;
  end;

  /// <summary>Ergebnis eines Abgleichs.</summary>
  TAtlasTwinSnapshotResult = record
    /// <summary>Dateien der Kopie, die aus der Wurzel stammen (samt Puffern).</summary>
    Files: Integer;
    /// <summary>Davon neu geschrieben.</summary>
    Copied: Integer;
    /// <summary>Gelöscht, weil es sie in der Wurzel nicht mehr gibt.</summary>
    Removed: Integer;
    /// <summary>Dateien mit ungespeichertem Text.</summary>
    Buffers: Integer;
    /// <summary>Nicht kopierbar (gesperrt), auch wenn der Bau sie nicht braucht.</summary>
    Skipped: Integer;
    /// <summary>Verknüpfungen auf Ordner; ihnen folgt der Abgleich nicht.</summary>
    Links: Integer;
    /// <summary>Datei und Grund, an denen der Abgleich gescheitert ist; '' = gelungen.</summary>
    Error: string;
    /// <summary>Order.Cancelled hat den Abgleich beendet; die Kopie ist unvollständig.</summary>
    Cancelled: Boolean;
  end;

  /// <summary>Kopie des Arbeitsstands für den Bau-Zwilling.</summary>
  TAtlasTwinSnapshot = class
  public
    /// <summary>Ordner der Kopie von ARoot unter ABase: Name der Wurzel und eine Prüfsumme ihres Pfads.</summary>
    class function TargetFolder(const ABase, ARoot: string): string; static;
    /// <summary>Steht AFolder für ein ganzes Laufwerk oder eine ganze Freigabe? Auch ''.</summary>
    class function IsWholeDrive(const AFolder: string): Boolean; static;
    /// <summary>Steht der Fehlercode ACode von FindNext für das Ende des Ordners? Jeder andere heißt, dass Einträge
    /// fehlen.</summary>
    class function IsEndOfListing(ACode: Integer): Boolean; static;
    /// <summary>Gleicht die Kopie mit der Wurzel ab.</summary>
    class function Update(const AOrder: TAtlasTwinSnapshotOrder): TAtlasTwinSnapshotResult; static;
    /// <summary>AFileName unter ATo statt unter AFrom; Pfade außerhalb von AFrom unverändert.</summary>
    class function Moved(const AFileName, AFrom, ATo: string): string; static;
    /// <summary>Pfade in AProjectFile (bei einer .groupproj auch in ihren Projekten), die in einer Kopie von ARoot
    /// nicht gelten, je Schreibweise einmal: relative, die aus ARoot hinausführen, und feste in ARoot. Angaben für
    /// Debugger und Bereitstellung zählen nicht.</summary>
    class function OutsidePaths(const AProjectFile, ARoot: string): TArray<string>; static;
    /// <summary>Feste Ausgabeordner außerhalb von ARoot aus AProjectFile (bei einer .groupproj aus ihren Projekten),
    /// wie sie im Projekt stehen, je Schreibweise einmal.</summary>
    class function FixedOutputs(const AProjectFile, ARoot: string): TArray<string>; static;
    /// <summary>Löscht Kopien unter ABase, die (gemessen an ANowUtc) seit mehr als ADays Tagen nicht abgeglichen
    /// wurden; Ordner ohne Merkdatei und Kopien, die ein Lauf gerade benutzt, bleiben. Ergebnis: Zahl der gelöschten
    /// Kopien.</summary>
    class function DeleteOld(const ABase: string; const ANowUtc: TDateTime; ADays: Integer): Integer; static;
    /// <summary>Hängt der Formulartext AText von einem Vorfahren ab (geerbtes Formular, eingebetteter Frame)? Der
    /// Stand aus dem Designer kennt nur ganze Komponenten und passt dann nicht an die Stelle der Datei.</summary>
    class function FormHasAncestor(const AText: string): Boolean; static;
  end;

implementation

uses
  System.Classes,
  System.StrUtils,
  System.IOUtils,
  System.DateUtils,
  System.Hash,
  System.Generics.Collections,
  Atlas.Text.Arrays,
  Atlas.Text.Files,
  Atlas.Text.Names,
  Atlas.Text.PathKeys,
  Atlas.Plugin.Build.Contract.Twin,
  Atlas.Plugin.Build.TwinCopyLock;

const
  /// <summary>Versteckt und System zugleich: Ordner von Windows wie „System Volume Information“, für Benutzer nicht
  /// lesbar. Die Namen faHidden und faSysFile gäben W1002.</summary>
  cSystemEntry = $6;
  /// <summary>ERROR_NO_MORE_FILES: Damit endet FindNext unter Windows. Selbst deklariert, die Unit kommt ohne
  /// Winapi.Windows aus.</summary>
  cNoMoreFiles = 18;
  /// <summary>Merkdatei in der Kopie: was zuletzt kopiert wurde.</summary>
  cManifest = '.atlas-twin';
  /// <summary>Stempel eines Puffers in der Merkdatei: Verglichen wird der Inhalt, nicht der Stempel.</summary>
  cBufferStamp = 'puffer';
  /// <summary>Trennt Pfad und Stempel in der Merkdatei.</summary>
  cSeparator = #9;
  /// <summary>So viel vom Namen der Wurzel steht im Namen der Kopie.</summary>
  cMaxNameLength = 30;
  /// <summary>Verwaltungsdaten und Sicherungen; sie kommen nie mit. In einem Worktree und einem Submodul ist .git eine
  /// Datei.</summary>
  cSkippedNames: array[0..4] of string = ('.git', '.svn', '.hg', '__history', '__recovery');
  /// <summary>Von der IDE je Benutzer geschrieben und Sperren von Kopien, für den Bau ohne Bedeutung.</summary>
  cSkippedExtensions: array[0..3] of string = ('.dsk', '.dsv', '.identcache', TAtlasTwinCopyLocks.cExtension);
  /// <summary>Dateien, die der Compiler oder die IDE beim Bauen liest: Sie kommen auch mit, wenn sie einzeln ignoriert
  /// sind, und ohne sie startet der Bau nicht.</summary>
  cCompilerExtensions: array[0..21] of string = ('.pas', '.inc', '.dpr', '.dpk', '.dproj', '.groupproj', '.dfm',
    '.fmx', '.xfm', '.nfm', '.res', '.rc', '.dcr', '.optset', '.cfg', '.tlb', '.ridl', '.manifest', '.ico', '.bmp',
    '.props', '.targets');
  /// <summary>Ausgaben, die ohne Versionsverwaltung wegbleiben.</summary>
  cOutputExtensions: array[0..6] of string = ('.exe', '.bpl', '.map', '.drc', '.rsm', '.tds', '.stat');
  /// <summary>Variablen, die in einem Projekt für seinen Ordner stehen.</summary>
  cProjectFolders: array[0..2] of string = ('$(ProjectDir)', '$(MSBuildProjectDirectory)',
    '$(MSBuildThisFileDirectory)');
  /// <summary>Anfänge der Elemente, die der Compiler nicht liest.</summary>
  cIgnoredElements: array[0..2] of string = ('/', 'Debugger_', 'DeployFile ');

type
  /// <summary>Eine Datei der Quelle.</summary>
  TSourceFile = record
    /// <summary>Pfad relativ zur Wurzel in der Schreibweise des Systems.</summary>
    Relative: string;
    /// <summary>Größe und Zeit bzw. cBufferStamp.</summary>
    Stamp: string;
    /// <summary>Stelle in Order.Buffers; -1 = Datei auf der Platte.</summary>
    Buffer: Integer;
  end;

  /// <summary>Eine Zeile der Merkdatei.</summary>
  TKnownFile = record
    /// <summary>Pfad relativ zur Wurzel in der Schreibweise des Systems.</summary>
    Relative: string;
    /// <summary>'' = beim letzten Abgleich nicht zu Ende kopiert.</summary>
    Stamp: string;
  end;

  /// <summary>Ein Abgleich der Kopie.</summary>
  TSnapshotRun = class
  private
    /// <summary>Auftrag.</summary>
    FOrder: TAtlasTwinSnapshotOrder;
    /// <summary>Bisheriges Ergebnis.</summary>
    FResult: TAtlasTwinSnapshotResult;
    FIgnored: TDictionary<string, Boolean>;
    FKnown: TDictionary<string, TKnownFile>;
    FSources: TDictionary<string, TSourceFile>;
    /// <summary>Hat der Aufrufer abgebrochen?</summary>
    function Stopped: Boolean;
    /// <summary>Schlüssel von ARelative: klein, mit "/".</summary>
    class function KeyOf(const ARelative: string): string; static;
    /// <summary>Liest die Merkdatei der Kopie.</summary>
    procedure ReadManifest;
    /// <summary>Schreibt die Merkdatei; ihre Zeit ist die der letzten Verwendung.</summary>
    procedure WriteManifest;
    /// <summary>Merkt ARelative mit AStamp für die Merkdatei.</summary>
    procedure Remember(const ARelative, AStamp: string);
    /// <summary>Nimmt ARelative mit AStamp in die Quellen auf.</summary>
    procedure AddSource(const ARelative, AStamp: string; ABuffer: Integer);
    /// <summary>Gehört der Ordner AEntry unter dem Pfad ARelative in die Kopie?</summary>
    function WantsFolder(const AEntry: TSearchRec; const ARelative: string): Boolean;
    /// <summary>Gehört die Datei AName unter dem Pfad ARelative in die Kopie?</summary>
    function WantsFile(const AName, ARelative: string): Boolean;
    /// <summary>Sammelt die Dateien unter AFolder (relativ, mit Trenner am Ende oder ''); ein nicht lesbarer Ordner
    /// ist ein Fehler des Abgleichs.</summary>
    procedure Collect(const AFolder: string);
    /// <summary>Geht zum nächsten Eintrag des Ordners AFolder; False am Ende. Bricht die Aufzählung vorher ab, ist das
    /// ein Fehler des Abgleichs.</summary>
    function NextEntry(var AEntry: TSearchRec; const AFolder: string): Boolean;
    /// <summary>Meldet, dass sich der Ordner AFolder nicht bis zum Ende lesen ließ; ACode ist der Fehlercode des
    /// Systems.</summary>
    procedure ListingFailed(const AFolder: string; ACode: Integer);
    /// <summary>Nimmt den gefundenen Eintrag AEntry mit dem Pfad ARelative auf, einen Ordner mit Inhalt.</summary>
    procedure CollectEntry(const AEntry: TSearchRec; const ARelative: string);
    /// <summary>Nimmt übersetzte Units und Packages heraus, deren Quelltext dabei ist (ohne Versionsverwaltung).
    /// </summary>
    procedure DropBuiltUnits;
    /// <summary>Setzt die ungespeicherten Puffer an die Stelle der Dateien.</summary>
    procedure CollectBuffers;
    /// <summary>Muss ASource in die Kopie geschrieben werden?</summary>
    function IsOutdated(const ASource: TSourceFile): Boolean;
    /// <summary>Schreibt ASource in die Kopie; die Datei bekommt die aktuelle Zeit.</summary>
    procedure WriteCopy(const ASource: TSourceFile);
    /// <summary>Schreibt ASource und merkt den Stempel; ein Dateifehler zählt als Fehler des Abgleichs nur bei Dateien,
    /// die der Compiler liest (eine gesperrte Datenbank im Projektordner hält den Bau nicht auf).</summary>
    procedure CopyOne(const ASource: TSourceFile);
    /// <summary>Schreibt die geänderten Dateien.</summary>
    procedure CopyChanged;
    /// <summary>Löscht kopierte Dateien, die es in der Quelle nicht mehr gibt.</summary>
    procedure RemoveGone;
    /// <summary>Sammelt, kopiert und räumt auf.</summary>
    procedure Execute;
  public
    /// <summary>Merkt den Auftrag AOrder.</summary>
    constructor Create(const AOrder: TAtlasTwinSnapshotOrder);
    destructor Destroy; override;
    /// <summary>Führt den Abgleich aus; Dateifehler stehen im Ergebnis.</summary>
    function Run: TAtlasTwinSnapshotResult;
  end;

{ TSnapshotRun }

constructor TSnapshotRun.Create(const AOrder: TAtlasTwinSnapshotOrder);
var
  mPath: string;
begin
  inherited Create;
  FOrder := AOrder;
  FOrder.Root := IncludeTrailingPathDelimiter(AOrder.Root);
  FOrder.Target := IncludeTrailingPathDelimiter(AOrder.Target);
  FIgnored := TDictionary<string, Boolean>.Create;
  FKnown := TDictionary<string, TKnownFile>.Create;
  FSources := TDictionary<string, TSourceFile>.Create;
  for mPath in AOrder.Ignored do
  begin
    FIgnored.AddOrSetValue(KeyOf(mPath), True);
  end;
end;

destructor TSnapshotRun.Destroy;
begin
  FSources.Free;
  FKnown.Free;
  FIgnored.Free;
  inherited Destroy;
end;

class function TSnapshotRun.KeyOf(const ARelative: string): string;
begin
  Result := LowerCase(ARelative.Replace('\', '/'));
end;

function TSnapshotRun.Stopped: Boolean;
begin
  if not FResult.Cancelled and Assigned(FOrder.Cancelled) then
  begin
    FResult.Cancelled := FOrder.Cancelled();
  end;
  Result := FResult.Cancelled;
end;

procedure TSnapshotRun.Remember(const ARelative, AStamp: string);
var
  mKnown: TKnownFile;
begin
  mKnown.Relative := ARelative;
  mKnown.Stamp := AStamp;
  FKnown.AddOrSetValue(KeyOf(ARelative), mKnown);
end;

procedure TSnapshotRun.ReadManifest;
var
  mLines: TArray<string>;
  mLine: string;
  mAt: Integer;
begin
  if not FileExists(FOrder.Target + cManifest) then
  begin
    Exit;
  end;
  mLines := TFile.ReadAllLines(FOrder.Target + cManifest, TEncoding.UTF8);
  for mLine in mLines do
  begin
    mAt := Pos(cSeparator, mLine);
    if mAt > 0 then
    begin
      Remember(Copy(mLine, mAt + 1, MaxInt), Copy(mLine, 1, mAt - 1));
    end;
  end;
end;

procedure TSnapshotRun.WriteManifest;
var
  mLines: TStringList;
  mKnown: TKnownFile;
begin
  mLines := TStringList.Create;
  try
    for mKnown in FKnown.Values do
    begin
      mLines.Add(mKnown.Stamp + cSeparator + mKnown.Relative);
    end;
    ForceDirectories(FOrder.Target);
    mLines.SaveToFile(FOrder.Target + cManifest, TEncoding.UTF8);
  finally
    mLines.Free;
  end;
end;

procedure TSnapshotRun.AddSource(const ARelative, AStamp: string; ABuffer: Integer);
var
  mSource: TSourceFile;
begin
  mSource.Relative := ARelative;
  mSource.Stamp := AStamp;
  mSource.Buffer := ABuffer;
  FSources.AddOrSetValue(KeyOf(ARelative), mSource);
end;

function TSnapshotRun.WantsFolder(const AEntry: TSearchRec; const ARelative: string): Boolean;
begin
  Result := (AEntry.Name <> '.') and (AEntry.Name <> '..') and not MatchText(AEntry.Name, cSkippedNames) and
    ((AEntry.Attr and cSystemEntry) <> cSystemEntry) and
    not FIgnored.ContainsKey(KeyOf(ARelative)) and
    not TPathKeys.Same(FOrder.Root + ARelative, FOrder.Target);
end;

function TSnapshotRun.WantsFile(const AName, ARelative: string): Boolean;
var
  mExtension: string;
begin
  mExtension := ExtractFileExt(AName);
  Result := not mExtension.StartsWith('.~') and not MatchText(mExtension, cSkippedExtensions) and
    not MatchText(AName, cSkippedNames);
  if not Result then
  begin
    Exit;
  end;
  if FOrder.Versioned then
  begin
    Result := MatchText(mExtension, cCompilerExtensions) or not FIgnored.ContainsKey(KeyOf(ARelative));
  end
  else
  begin
    Result := not MatchText(mExtension, cOutputExtensions);
  end;
end;

procedure TSnapshotRun.CollectEntry(const AEntry: TSearchRec; const ARelative: string);
begin
  if (AEntry.Attr and faDirectory) = 0 then
  begin
    if WantsFile(AEntry.Name, ARelative) then
    begin
      AddSource(ARelative, Format('%d:%s', [AEntry.Size, FormatDateTime('yyyymmddhhnnsszzz', AEntry.TimeStamp)]), -1);
    end;
    Exit;
  end;
  if not WantsFolder(AEntry, ARelative) then
  begin
    Exit;
  end;
  if TTextFiles.IsLink(AEntry) then
  begin
    Inc(FResult.Links);
  end
  else
  begin
    Collect(ARelative + PathDelim);
  end;
end;

procedure TSnapshotRun.ListingFailed(const AFolder: string; ACode: Integer);
begin
  FResult.Error := FOrder.Root + AFolder + ': ' + SysErrorMessage(ACode);
end;

function TSnapshotRun.NextEntry(var AEntry: TSearchRec; const AFolder: string): Boolean;
var
  mCode: Integer;
begin
  mCode := FindNext(AEntry);
  Result := mCode = 0;
  if not Result and not TAtlasTwinSnapshot.IsEndOfListing(mCode) then
  begin
    ListingFailed(AFolder, mCode);
  end;
end;

procedure TSnapshotRun.Collect(const AFolder: string);
var
  mSearch: TSearchRec;
  mCode: Integer;
begin
  mCode := FindFirst(FOrder.Root + AFolder + '*', TTextFiles.cAnyEntry, mSearch);
  if mCode <> 0 then
  begin
    ListingFailed(AFolder, mCode);
    Exit;
  end;
  try
    repeat
      CollectEntry(mSearch, AFolder + mSearch.Name);
    until Stopped or (FResult.Error <> '') or not NextEntry(mSearch, AFolder);
  finally
    FindClose(mSearch);
  end;
end;

procedure TSnapshotRun.DropBuiltUnits;
var
  mNames: TDictionary<string, Boolean>;
  mSource: TSourceFile;
begin
  mNames := TDictionary<string, Boolean>.Create;
  try
    for mSource in FSources.Values do
    begin
      if MatchText(ExtractFileExt(mSource.Relative), ['.pas', '.dpk']) then
      begin
        mNames.AddOrSetValue(LowerCase(ChangeFileExt(ExtractFileName(mSource.Relative), '')), True);
      end;
    end;
    for mSource in FSources.Values.ToArray do
    begin
      if MatchText(ExtractFileExt(mSource.Relative), ['.dcu', '.dcp']) and
        mNames.ContainsKey(LowerCase(ChangeFileExt(ExtractFileName(mSource.Relative), ''))) then
      begin
        FSources.Remove(KeyOf(mSource.Relative));
      end;
    end;
  finally
    mNames.Free;
  end;
end;

procedure TSnapshotRun.CollectBuffers;
var
  mIndex: Integer;
  mRelative: string;
begin
  for mIndex := 0 to High(FOrder.Buffers) do
  begin
    mRelative := TTextNames.RelativeTo(FOrder.Root, FOrder.Buffers[mIndex].FileName);
    if not TPathKeys.Same(mRelative, FOrder.Buffers[mIndex].FileName) then
    begin
      AddSource(mRelative, cBufferStamp, mIndex);
      Inc(FResult.Buffers);
    end;
  end;
end;

function TSnapshotRun.IsOutdated(const ASource: TSourceFile): Boolean;
var
  mKnown: TKnownFile;
  mTarget: string;
begin
  mTarget := FOrder.Target + ASource.Relative;
  Result := not FKnown.TryGetValue(KeyOf(ASource.Relative), mKnown) or (mKnown.Stamp <> ASource.Stamp) or
    not FileExists(mTarget);
  if not Result and (ASource.Buffer >= 0) then
  begin
    Result := not TTextArrays.Same<Byte>(TFile.ReadAllBytes(mTarget), FOrder.Buffers[ASource.Buffer].Content);
  end;
end;

procedure TSnapshotRun.WriteCopy(const ASource: TSourceFile);
var
  mFrom, mTo: TFileStream;
  mTarget: string;
begin
  mTarget := FOrder.Target + ASource.Relative;
  ForceDirectories(ExtractFilePath(mTarget));
  if ASource.Buffer >= 0 then
  begin
    TFile.WriteAllBytes(mTarget, FOrder.Buffers[ASource.Buffer].Content);
    Exit;
  end;
  // Kein TFile.Copy: Das übernähme Zeit und Schreibschutz des Originals.
  mFrom := TFileStream.Create(FOrder.Root + ASource.Relative, fmOpenRead or fmShareDenyNone);
  try
    mTo := TFileStream.Create(mTarget, fmCreate);
    try
      mTo.CopyFrom(mFrom, 0);
    finally
      mTo.Free;
    end;
  finally
    mFrom.Free;
  end;
end;

procedure TSnapshotRun.CopyChanged;
var
  mSource: TSourceFile;
  mChanged: TList<TSourceFile>;
begin
  mChanged := TList<TSourceFile>.Create;
  try
    for mSource in FSources.Values do
    begin
      if IsOutdated(mSource) then
      begin
        mChanged.Add(mSource);
        Remember(mSource.Relative, '');
      end;
    end;
    // Vor dem Schreiben festhalten, was unvollständig sein kann: Endet der Prozess mittendrin, kopiert der nächste
    // Abgleich diese Dateien noch einmal.
    WriteManifest;
    for mSource in mChanged do
    begin
      if Stopped then
      begin
        Exit;
      end;
      CopyOne(mSource);
    end;
  finally
    mChanged.Free;
  end;
end;

procedure TSnapshotRun.CopyOne(const ASource: TSourceFile);
begin
  try
    WriteCopy(ASource);
    Remember(ASource.Relative, ASource.Stamp);
    Inc(FResult.Copied);
  except
    on E: Exception do
    begin
      if not TTextFiles.IsFileError(E) then
      begin
        raise;
      end;
      Inc(FResult.Skipped);
      if (FResult.Error = '') and MatchText(ExtractFileExt(ASource.Relative), cCompilerExtensions) then
      begin
        FResult.Error := ASource.Relative + ': ' + E.Message;
      end;
    end;
  end;
end;

procedure TSnapshotRun.RemoveGone;
var
  mKnown: TKnownFile;
begin
  for mKnown in FKnown.Values.ToArray do
  begin
    if FSources.ContainsKey(KeyOf(mKnown.Relative)) then
    begin
      Continue;
    end;
    if FileExists(FOrder.Target + mKnown.Relative) then
    begin
      if not DeleteFile(FOrder.Target + mKnown.Relative) then
      begin
        // Gesperrt: bleibt gemerkt, der nächste Abgleich versucht es wieder.
        Continue;
      end;
      Inc(FResult.Removed);
    end;
    FKnown.Remove(KeyOf(mKnown.Relative));
  end;
end;

procedure TSnapshotRun.Execute;
begin
  ReadManifest;
  Collect('');
  if FResult.Error <> '' then
  begin
    Exit;
  end;
  if not FOrder.Versioned then
  begin
    DropBuiltUnits;
  end;
  CollectBuffers;
  FResult.Files := FSources.Count;
  if Stopped then
  begin
    Exit;
  end;
  CopyChanged;
  if not FResult.Cancelled then
  begin
    RemoveGone;
  end;
  WriteManifest;
end;

function TSnapshotRun.Run: TAtlasTwinSnapshotResult;
begin
  try
    Execute;
  except
    on E: Exception do
    begin
      if not TTextFiles.IsFileError(E) then
      begin
        raise;
      end;
      FResult.Error := E.Message;
    end;
  end;
  Result := FResult;
end;

{ Pfade der Projekte }

/// <summary>APath in der Schreibweise des Systems, eine führende Variable für den Ordner des Projekts durch „.“
/// ersetzt.</summary>
function PlainPath(const APath: string): string;
var
  mVariable: string;
begin
  Result := APath;
  for mVariable in cProjectFolders do
  begin
    if StartsText(mVariable, Result) then
    begin
      Result := '.\' + Copy(Result, Length(mVariable) + 1, MaxInt).TrimLeft(['\', '/']);
    end;
  end;
  Result := Result.Replace('/', PathDelim).Replace('\', PathDelim);
end;

/// <summary>Ist APath (aus PlainPath) ein fester Pfad: mit Laufwerk, Freigabe oder ab dem Hauptordner?</summary>
function IsFixed(const APath: string): Boolean;
begin
  Result := (ExtractFileDrive(APath) <> '') or APath.StartsWith(PathDelim);
end;

/// <summary>Gilt der Pfad APath aus einem Projekt im Ordner AFolder nicht in der Kopie von ARoot (mit Trenner am
/// Ende)? So bei einem relativen, der aus ARoot hinausführt, und einem festen in ARoot.</summary>
function FailsInCopy(const APath, AFolder, ARoot: string): Boolean;
var
  mPath: string;
begin
  mPath := PlainPath(APath);
  if (Length(mPath) < 2) or mPath.StartsWith('$(') then
  begin
    Exit(False);
  end;
  if IsFixed(mPath) then
  begin
    Result := StartsText(ARoot, IncludeTrailingPathDelimiter(ExpandFileName(mPath)));
  end
  else
  begin
    Result := mPath.Contains('..') and
      not StartsText(ARoot, IncludeTrailingPathDelimiter(ExpandFileName(AFolder + mPath)));
  end;
end;

/// <summary>Texte aus den Elementen von AProjectFile, die der Compiler liest: Werte, Attribute und die Teile einer
/// Liste mit Semikolon.</summary>
function ProjectTexts(const AProjectFile: string): TArray<string>;
var
  mElement, mPart, mStart: string;
  mIgnored: Boolean;
  mTexts: TList<string>;
begin
  mTexts := TList<string>.Create;
  try
    for mElement in TTextFiles.ReadQuietly(AProjectFile).Split(['<']) do
    begin
      mIgnored := False;
      for mStart in cIgnoredElements do
      begin
        mIgnored := mIgnored or StartsText(mStart, mElement);
      end;
      if mIgnored then
      begin
        Continue;
      end;
      for mPart in mElement.Split(['"', '''', '>', ';', #13, #10]) do
      begin
        mTexts.Add(mPart.Trim);
      end;
    end;
    Result := mTexts.ToArray;
  finally
    mTexts.Free;
  end;
end;

/// <summary>Projekte der Gruppe AProjectFile, die auch in der Kopie von ARoot (mit Trenner am Ende) an ihrer Stelle
/// liegen; ohne Gruppe keine.</summary>
function MembersOf(const AProjectFile, ARoot: string): TArray<string>;
var
  mPath, mFolder: string;
begin
  Result := nil;
  if not SameText(ExtractFileExt(AProjectFile), '.groupproj') then
  begin
    Exit;
  end;
  mFolder := ExtractFilePath(AProjectFile);
  for mPath in ProjectTexts(AProjectFile) do
  begin
    if SameText(ExtractFileExt(mPath), '.dproj') and not FailsInCopy(mPath, mFolder, ARoot) then
    begin
      TTextArrays.AddText(Result, ExpandFileName(mFolder + mPath.Replace('\', PathDelim)));
    end;
  end;
end;

/// <summary>Sammelt in APaths die Pfade aus AProjectFile, die in der Kopie von ARoot nicht gelten; bei einer Gruppe
/// auch die ihrer Projekte.</summary>
procedure CollectOutside(const AProjectFile, ARoot: string; var APaths: TArray<string>);
var
  mPath, mFolder, mMember: string;
begin
  mFolder := ExtractFilePath(AProjectFile);
  for mPath in ProjectTexts(AProjectFile) do
  begin
    if FailsInCopy(mPath, mFolder, ARoot) then
    begin
      TTextArrays.AddText(APaths, mPath);
    end;
  end;
  for mMember in MembersOf(AProjectFile, ARoot) do
  begin
    CollectOutside(mMember, ARoot, APaths);
  end;
end;

/// <summary>Ausgabeordner aus AElement, dem Text eines Elements ab seinem Namen (DCC_ExeOutput, DCC_DcuOutput …);
/// '' bei jedem anderen Element.</summary>
function OutputFolderOf(const AElement: string): string;
var
  mName: string;
  mEnd: Integer;
begin
  Result := '';
  mEnd := AElement.IndexOfAny([' ', '>']);
  if mEnd < 0 then
  begin
    Exit;
  end;
  mName := AElement.Substring(0, mEnd);
  if StartsText('DCC_', mName) and EndsText('Output', mName) then
  begin
    Result := AElement.Substring(AElement.LastIndexOf('>') + 1).Trim;
  end;
end;

/// <summary>Sammelt in AFolders die festen Ausgabeordner aus AProjectFile außerhalb von ARoot (mit Trenner am Ende);
/// bei einer Gruppe die ihrer Projekte.</summary>
procedure CollectFixedOutputs(const AProjectFile, ARoot: string; var AFolders: TArray<string>);
var
  mElement, mFolder, mMember: string;
begin
  for mElement in TTextFiles.ReadQuietly(AProjectFile).Split(['<']) do
  begin
    mFolder := OutputFolderOf(mElement);
    if IsFixed(PlainPath(mFolder)) and not FailsInCopy(mFolder, ExtractFilePath(AProjectFile), ARoot) then
    begin
      TTextArrays.AddText(AFolders, mFolder);
    end;
  end;
  for mMember in MembersOf(AProjectFile, ARoot) do
  begin
    CollectFixedOutputs(mMember, ARoot, AFolders);
  end;
end;

/// <summary>Wurde die Kopie im Ordner ACopy (gemessen an ANowUtc) seit mehr als ADays Tagen nicht abgeglichen? False
/// ohne Merkdatei.</summary>
function IsOldCopy(const ACopy: string; const ANowUtc: TDateTime; ADays: Integer): Boolean;
var
  mUsed: TDateTime;
begin
  Result := TTextFiles.LastWriteUtc(TPath.Combine(ACopy, cManifest), mUsed) and (mUsed < IncDay(ANowUtc, -ADays));
end;

{ TAtlasTwinSnapshot }

class function TAtlasTwinSnapshot.TargetFolder(const ABase, ARoot: string): string;
var
  mRoot: string;
begin
  mRoot := ExcludeTrailingPathDelimiter(ARoot);
  Result := IncludeTrailingPathDelimiter(ABase) + Copy(ExtractFileName(mRoot), 1, cMaxNameLength) + '-' +
    THashFNV1a32.GetHashString(LowerCase(mRoot));
end;

class function TAtlasTwinSnapshot.IsWholeDrive(const AFolder: string): Boolean;
var
  mFolder: string;
begin
  mFolder := ExcludeTrailingPathDelimiter(AFolder);
  Result := (mFolder = '') or SameText(mFolder, ExtractFileDrive(AFolder));
end;

class function TAtlasTwinSnapshot.IsEndOfListing(ACode: Integer): Boolean;
begin
  // Unter Linux (FPC, Tests) nennt FindNext am Ende keinen Code des Systems, sondern -1.
  Result := (ACode = cNoMoreFiles) or (ACode < 0);
end;

class function TAtlasTwinSnapshot.Update(const AOrder: TAtlasTwinSnapshotOrder): TAtlasTwinSnapshotResult;
var
  mRun: TSnapshotRun;
begin
  if AOrder.Root = '' then
  begin
    // Mit Trenner stünde die leere Wurzel für das ganze Laufwerk.
    Result := Default(TAtlasTwinSnapshotResult);
    Result.Error := 'Root';
    Exit;
  end;
  mRun := TSnapshotRun.Create(AOrder);
  try
    Result := mRun.Run;
  finally
    mRun.Free;
  end;
end;

class function TAtlasTwinSnapshot.Moved(const AFileName, AFrom, ATo: string): string;
var
  mRelative: string;
begin
  Result := AFileName;
  mRelative := TTextNames.RelativeTo(AFrom, AFileName);
  if not TPathKeys.Same(mRelative, AFileName) then
  begin
    Result := IncludeTrailingPathDelimiter(ATo) + mRelative;
  end;
end;

class function TAtlasTwinSnapshot.OutsidePaths(const AProjectFile, ARoot: string): TArray<string>;
begin
  Result := nil;
  CollectOutside(AProjectFile, IncludeTrailingPathDelimiter(ARoot), Result);
end;

class function TAtlasTwinSnapshot.FixedOutputs(const AProjectFile, ARoot: string): TArray<string>;
begin
  Result := nil;
  CollectFixedOutputs(AProjectFile, IncludeTrailingPathDelimiter(ARoot), Result);
end;

class function TAtlasTwinSnapshot.DeleteOld(const ABase: string; const ANowUtc: TDateTime; ADays: Integer): Integer;
var
  mFolder, mError: string;
  mLock: IAtlasTwinCopyLock;
begin
  Result := 0;
  if not TDirectory.Exists(ABase) then
  begin
    Exit;
  end;
  for mFolder in TDirectory.GetDirectories(ABase) do
  begin
    if not IsOldCopy(mFolder, ANowUtc, ADays) or
      (TAtlasTwinCopyLocks.Take(mFolder, mLock, mError) <> TTextExclusiveOpen.Opened) then
    begin
      Continue;
    end;
    // Unter der Sperre noch einmal gefragt: Ein anderer Lauf kann die Kopie eben abgeglichen haben.
    if IsOldCopy(mFolder, ANowUtc, ADays) and TTextFiles.DeleteFolder(mFolder) then
    begin
      Inc(Result);
      TAtlasTwinCopyLocks.Discard(mFolder, mLock);
    end;
    mLock.Release;
  end;
end;

class function TAtlasTwinSnapshot.FormHasAncestor(const AText: string): Boolean;
const
  cInherited = 'inherited ';
  cInline = 'inline ';
var
  mLine, mStart: string;
begin
  Result := False;
  for mLine in AText.Split([#10]) do
  begin
    mStart := mLine.TrimLeft;
    Result := Result or StartsText(cInherited, mStart) or StartsText(cInline, mStart);
  end;
end;

end.
