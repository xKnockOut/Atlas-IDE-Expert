/// <summary>Stand der Dateien für den Befund-Cache nach ihrem Inhalt statt nach dem Zeitstempel, mit einem Speicher auf
/// der Platte, damit ein Lauf nur geänderte Dateien liest.</summary>
/// <remarks>
/// Host-Rolle Core: Dateistände für den Befund-Cache (#3957). Git setzt beim Auschecken neue Zeitstempel; mit ihnen im
/// Schlüssel gäbe es nach jedem frischen Checkout (CI) und nach jedem Hin und Zurück zwischen zwei Branches keinen
/// Treffer. Der Stand ist deshalb der SHA-256 des Inhalts.
/// - Speicher „Datei, Größe, Zeit → Hash“ (stamps-&lt;Format&gt;.atlasidx neben dem Index-Cache, gemeinsam für --check,
///   Sprachserver und MCP-Modus): Sind Größe und Zeitstempel gleich, gilt der gemerkte Hash. Weicht eines ab, liest
///   StampOf die Datei. Weil die Endung die der Index-Caches ist, gelten Aufräumen und --clear-cache auch für ihn.
/// - Zeitstempel sind grob (FAT zwei Sekunden, FileAge unter Linux eine): Wer eine Datei gleich nach dem Lesen noch
///   einmal gleich lang schreibt, ließe sie unverändert aussehen. Gemerkt wird ein Hash deshalb erst, wenn die letzte
///   Änderung älter ist als cSettledSeconds; bis dahin liest jede Frage die Datei neu.
/// - Schreiben darf nur, wer die Sperre des Index-Caches hält; das entscheidet der Aufrufer von Save. Eine beschädigte
///   oder fremde Datei ergibt einen leeren Speicher, ohne Meldung.
/// </remarks>
unit Core.FindingsCache.Stamps;

interface

uses
  System.Generics.Collections,
  Core.Linter.FindingsKeys;

type
  /// <summary>Stand von Dateien nach ihrem Inhalt. Threadsicher.</summary>
  ICoreContentStamps = interface
    ['{3D9A5E17-C04B-4F62-8B71-6E2F90D4A8C3}']
    /// <summary>Stand der Datei AFileName: Hash ihres Inhalts; '' ohne Datei. Lässt sie sich nicht lesen, stehen Größe
    /// und Zeitstempel dafür.</summary>
    function StampOf(const AFileName: string): string;
    /// <summary>Schreibt gemerkte Hashes nach AFileName zurück, wenn neue dazukamen; ohne die gelöschter Dateien. False,
    /// wenn das Schreiben scheitert.</summary>
    function Save(const AFileName: string): Boolean;
  end;

  /// <summary>Dateistände mit Speicher auf der Platte.</summary>
  TCoreContentStamps = class(TInterfacedObject, ICoreContentStamps)
  public const
    cFormatVersion = 1;
    /// <summary>So lange muss die letzte Änderung einer Datei her sein, damit ihr Hash gemerkt wird.</summary>
    cSettledSeconds = 3;
  private type
    /// <summary>Gemerkter Hash mit der Größe und dem Zeitstempel, zu denen er gehört.</summary>
    TKnown = record
      DiskStamp: string;
      Hash: string;
    end;
  private
    /// <summary>Datei (Name wie gefragt) → gemerkter Hash; auch die Sperre für alle Felder.</summary>
    FKnown: TDictionary<string, TKnown>;
    /// <summary>Dateien, nach denen gefragt wurde: Nach ihnen fragt Save die Platte nicht noch einmal.</summary>
    FAsked: TDictionary<string, Boolean>;
    FChanged: Boolean;
    /// <summary>Übernimmt die Zeilen aus AText; eine unlesbare Zeile zählt nicht.</summary>
    procedure ReadLines(const AText: string);
    /// <summary>Entfernt die gemerkten Hashes gelöschter Dateien, nach denen niemand gefragt hat.</summary>
    procedure RemoveMissing;
    /// <summary>Alle gemerkten Hashes, wie ReadLines sie liest.</summary>
    function Text: string;
  public
    /// <summary>Speicher aus der Datei AFileName ('' oder ohne Datei: leer).</summary>
    constructor Create(const AFileName: string);
    destructor Destroy; override;
    /// <summary>Datei des Speichers im Ordner der Cache-Datei ACacheFile.</summary>
    class function FileBeside(const ACacheFile: string): string; static;
    /// <summary>AStamps als Dateistände für TLinterFindingsKeys.</summary>
    class function FilesOf(const AStamps: ICoreContentStamps): TLinterFileStates; static;
    /// <inheritdoc/>
    function StampOf(const AFileName: string): string;
    /// <inheritdoc/>
    function Save(const AFileName: string): Boolean;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.DateUtils,
  System.IOUtils,
  Atlas.Text.Files,
  Atlas.Common.Documents.AtomicFile,
  Atlas.Common.RuntimeFiles.Hashes;

const
  /// <summary>Name der Datei mit Formatversion (stamps-1.atlasidx).</summary>
  cFileName = 'stamps-%d.atlasidx';
  /// <summary>Erste Zeile der Datei; ohne sie gilt der Inhalt nicht.</summary>
  cHeader = 'atlas-stamps-%d';
  /// <summary>Trennt Hash, Größe mit Zeitstempel und Dateiname; in keinem davon möglich.</summary>
  cSeparator = #9;
  /// <summary>Länge eines SHA-256 in Hexziffern.</summary>
  cHashLength = 64;
  /// <summary>Kennzeichnet einen Stand aus Größe und Zeitstempel: Er gleicht nie einem Hash.</summary>
  cUnreadable = 'time:';

{ TCoreContentStamps }

constructor TCoreContentStamps.Create(const AFileName: string);
begin
  inherited Create;
  FKnown := TDictionary<string, TKnown>.Create;
  FAsked := TDictionary<string, Boolean>.Create;
  if AFileName <> '' then
  begin
    ReadLines(TTextFiles.ReadQuietly(AFileName));
  end;
end;

destructor TCoreContentStamps.Destroy;
begin
  FAsked.Free;
  FKnown.Free;
  inherited Destroy;
end;

class function TCoreContentStamps.FileBeside(const ACacheFile: string): string;
begin
  Result := TPath.Combine(ExtractFileDir(ACacheFile), Format(cFileName, [cFormatVersion]));
end;

class function TCoreContentStamps.FilesOf(const AStamps: ICoreContentStamps): TLinterFileStates;
var
  mStamps: ICoreContentStamps;
begin
  mStamps := AStamps;
  Result := TLinterFindingsKeys.DiskStates;
  Result.Stamp :=
    function(const AFileName: string): string
    begin
      Result := mStamps.StampOf(AFileName);
    end;
end;

procedure TCoreContentStamps.ReadLines(const AText: string);
var
  mLines: TStringList;
  mLine: string;
  mParts: TArray<string>;
  mKnown: TKnown;
  mIndex: Integer;
begin
  mLines := TStringList.Create;
  try
    mLines.Text := AText;
    if (mLines.Count = 0) or (mLines[0] <> Format(cHeader, [cFormatVersion])) then
    begin
      Exit;
    end;
    for mIndex := 1 to mLines.Count - 1 do
    begin
      mLine := mLines[mIndex];
      mParts := mLine.Split([cSeparator]);
      if (Length(mParts) = 3) and (Length(mParts[0]) = cHashLength) then
      begin
        mKnown.Hash := mParts[0];
        mKnown.DiskStamp := mParts[1];
        FKnown.AddOrSetValue(mParts[2], mKnown);
      end;
    end;
  finally
    mLines.Free;
  end;
end;

/// <summary>True, wenn die letzte Änderung von AFileName lange genug her ist, dass eine weitere an ihrem Zeitstempel zu
/// erkennen ist; auch eine in der Zukunft (Uhr eines anderen Rechners) zählt nicht.</summary>
function IsSettled(const AFileName: string): Boolean;
var
  mChanged: TDateTime;
begin
  Result := TTextFiles.LastWriteUtc(AFileName, mChanged) and
    (TTimeZone.Local.ToUniversalTime(Now) - mChanged > TCoreContentStamps.cSettledSeconds / SecsPerDay);
end;

/// <summary>Hash des Inhalts von AFileName; '' bei einer Datei, die sich nicht lesen lässt.</summary>
function ContentHash(const AFileName: string): string;
begin
  try
    Result := TRuntimeHashes.Sha256OfFile(AFileName);
  except
    // Öffnen ging, Lesen nicht (Bereich gesperrt, Netz weg).
    on EStreamError do
      Result := '';
  end;
end;

function TCoreContentStamps.StampOf(const AFileName: string): string;
var
  mKnown: TKnown;
  mDisk: string;
begin
  mDisk := TLinterFindingsKeys.DiskStamp(AFileName);
  if mDisk = '' then
  begin
    Exit('');
  end;
  TMonitor.Enter(FKnown);
  try
    FAsked.AddOrSetValue(AFileName, True);
    if FKnown.TryGetValue(AFileName, mKnown) and (mKnown.DiskStamp = mDisk) then
    begin
      Exit(mKnown.Hash);
    end;
  finally
    TMonitor.Exit(FKnown);
  end;
  Result := ContentHash(AFileName);
  if Result = '' then
  begin
    Exit(cUnreadable + mDisk);
  end;
  // Hat sie sich beim Lesen geändert, gehört der Hash zu keinem der beiden Stände.
  if not IsSettled(AFileName) or (TLinterFindingsKeys.DiskStamp(AFileName) <> mDisk) then
  begin
    Exit;
  end;
  mKnown.DiskStamp := mDisk;
  mKnown.Hash := Result;
  TMonitor.Enter(FKnown);
  try
    FKnown.AddOrSetValue(AFileName, mKnown);
    FChanged := True;
  finally
    TMonitor.Exit(FKnown);
  end;
end;

procedure TCoreContentStamps.RemoveMissing;
var
  mName: string;
begin
  for mName in FKnown.Keys.ToArray do
  begin
    if not FAsked.ContainsKey(mName) and not FileExists(mName) then
    begin
      FKnown.Remove(mName);
    end;
  end;
end;

function TCoreContentStamps.Text: string;
var
  mLines: TStringList;
  mPair: TPair<string, TKnown>;
begin
  mLines := TStringList.Create;
  try
    mLines.Capacity := FKnown.Count + 1;
    mLines.Add(Format(cHeader, [cFormatVersion]));
    for mPair in FKnown do
    begin
      mLines.Add(mPair.Value.Hash + cSeparator + mPair.Value.DiskStamp + cSeparator + mPair.Key);
    end;
    Result := mLines.Text;
  finally
    mLines.Free;
  end;
end;

function TCoreContentStamps.Save(const AFileName: string): Boolean;
var
  mError: string;
begin
  TMonitor.Enter(FKnown);
  try
    Result := True;
    if not FChanged then
    begin
      Exit;
    end;
    RemoveMissing;
    ForceDirectories(ExtractFileDir(AFileName));
    Result := TAtomicFile.TryWriteBytes(AFileName, TEncoding.UTF8.GetBytes(Text), mError);
    FChanged := not Result;
  finally
    TMonitor.Exit(FKnown);
  end;
end;

end.
