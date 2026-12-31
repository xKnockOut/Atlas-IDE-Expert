/// <summary>Ziel des Diagnoselogs (#647): Tagesdateien je Prozess in einem Ordner mit Aufbewahrungsfrist.</summary>
/// <remarks>
/// Ziel des Diagnoselogs (#647): Tagesdateien in einem Ordner, je Prozess eine
/// eigene ("diag-JJJJMMTT-&lt;Kennung&gt;.log"), damit mehrere Server (jede IDE
/// startet einen) sich nicht in die Quere kommen.
/// - Aufbewahrung: Dateien, die älter sind als die Aufbewahrungsfrist (ADays), werden gelöscht.
/// - Laufmarke "run-&lt;Kennung&gt;.open": beim Start angelegt und offen gehalten,
///   beim sauberen Ende gelöscht. Findet ein neuer Lauf eine Marke, die kein
///   Prozess offen hält, endete ein früherer Lauf ohne Endzeile (Prozess beendet
///   oder abgestürzt).
/// - Die Zuordnung Kurz-ID → Name ("diag-map-…txt") schreibt nur WriteMap; der
///   Export lässt sie aus.</remarks>
unit Atlas.Common.Diagnostics.Providers.LogFolder;

interface

uses
  System.SysUtils,
  System.Classes,
  Atlas.Common.Diagnostics.Contract;

type
  TDiagnosticLogFolder = class(TInterfacedObject, IDiagnosticWriter)
  public const
    cFilePattern = 'diag-*.log';
    cMapPattern = 'diag-map-*.txt';
    cMarkerPattern = 'run-*.open';
  private
    FFolder: string;
    FTag: string;
    FDay: string;
    FStream: TStream;
    FMarker: TStream;
    FRetentionDays: Integer;
    FLock: TObject;
    /// <summary>Öffnet die Tagesdatei diag-&amp;lt;Tag&amp;gt;-&amp;lt;Kennung&amp;gt;.log im Ordner (angelegt, falls
    /// nötig) zum Anhängen.</summary>
    procedure OpenFor(const ADay: string);
  public
    /// <summary>ATag unterscheidet die Prozesse, z. B. die Prozessnummer.</summary>
    constructor Create(const AFolder, ATag: string);
    destructor Destroy; override;
    /// <summary>Hängt ALine an die Datei des aktuellen Tags (wechselt um Mitternacht); Schreibfehler werden
    /// übergangen.</summary>
    procedure WriteLine(const ALine: string);
    /// <summary>Legt die eigene Laufmarke an; liefert die Zahl früherer Läufe ohne Ende.</summary>
    function BeginRun: Integer;
    /// <summary>Löscht die eigene Laufmarke (sauberes Ende).</summary>
    procedure EndRun;
    /// <summary>Löscht Diagnoselogs und Map-Dateien, die älter als ADays Tage sind.</summary>
    procedure Cleanup(ADays: Integer);
    /// <summary>Schreibt die Zuordnung Kurz-ID → Name (nur für die eigene Analyse).</summary>
    procedure WriteMap(const ALines: TArray<string>);
    /// <summary>Ordner der Diagnoselogs.</summary>
    property Folder: string read FFolder;
    /// <summary>So viele Tage bleiben Diagnoselogs liegen (Vorgabe 7).</summary>
    property RetentionDays: Integer read FRetentionDays write FRetentionDays;
  end;

implementation

uses
  System.IOUtils,
  System.DateUtils,
  Atlas.Text.PathKeys;

{ TDiagnosticLogFolder }

constructor TDiagnosticLogFolder.Create(const AFolder, ATag: string);
begin
  inherited Create;
  FFolder := AFolder;
  FTag := ATag;
  FRetentionDays := 7;
  FLock := TObject.Create;
end;

destructor TDiagnosticLogFolder.Destroy;
begin
  FStream.Free;
  FMarker.Free;
  FLock.Free;
  inherited;
end;

procedure TDiagnosticLogFolder.OpenFor(const ADay: string);
var
  mFileName: string;
begin
  FreeAndNil(FStream);
  FDay := ADay;
  ForceDirectories(FFolder);
  mFileName := TPath.Combine(FFolder, Format('diag-%s-%s.log', [ADay, FTag]));
  if FileExists(mFileName) then
  begin
    FStream := TFileStream.Create(mFileName, fmOpenWrite or fmShareDenyWrite);
    FStream.Seek(0, soEnd);
  end
  else
  begin
    FStream := TFileStream.Create(mFileName, fmCreate or fmShareDenyWrite);
  end;
end;

procedure TDiagnosticLogFolder.WriteLine(const ALine: string);
var
  mDay: string;
  mBytes: TBytes;
begin
  mBytes := TEncoding.UTF8.GetBytes(ALine + #13#10);
  TMonitor.Enter(FLock);
  try
    try
      mDay := FormatDateTime('yyyymmdd', Now);
      if (FStream = nil) or (mDay <> FDay) then
      begin
        OpenFor(mDay);
      end;
      FStream.WriteBuffer(mBytes, Length(mBytes));
    except
      // Das Diagnoselog darf den Server nie stören (Platte voll, Ordner gesperrt).
      on EStreamError do
        FreeAndNil(FStream);
      on EInOutError do
        FreeAndNil(FStream);
    end;
  finally
    TMonitor.Exit(FLock);
  end;
end;

/// <summary>Marke eines noch laufenden Servers: Er hält sie exklusiv offen. Unter Windows sperrt das die Datei;
/// unter Linux ist es nur eine Sperre (flock), die das Löschen nicht verhindert, ein zweites exklusives Öffnen aber
/// scheitern lässt.</summary>
function MarkerInUse(const AFileName: string): Boolean;
begin
  try
    TFileStream.Create(AFileName, fmOpenReadWrite or fmShareExclusive).Free;
    Result := False;
  except
    on EStreamError do
      Result := True;
  end;
end;

function TDiagnosticLogFolder.BeginRun: Integer;
var
  mFileName, mOwn: string;
begin
  Result := 0;
  try
    ForceDirectories(FFolder);
    mOwn := TPath.Combine(FFolder, Format('run-%s.open', [FTag]));
    // Marken anderer, noch laufender Server sind offen und bleiben liegen.
    for mFileName in TDirectory.GetFiles(FFolder, cMarkerPattern) do
    begin
      if not TPathKeys.Same(mFileName, mOwn) and not MarkerInUse(mFileName) and
        System.SysUtils.DeleteFile(mFileName) then
      begin
        Inc(Result);
      end;
    end;
    if FMarker = nil then
    begin
      FMarker := TFileStream.Create(mOwn, fmCreate or fmShareExclusive);
    end;
  except
    on EStreamError do
      Result := 0;
    on EInOutError do
      Result := 0;
  end;
end;

procedure TDiagnosticLogFolder.EndRun;
var
  mFileName: string;
begin
  if FMarker = nil then
  begin
    Exit;
  end;
  mFileName := TFileStream(FMarker).FileName;
  FreeAndNil(FMarker);
  System.SysUtils.DeleteFile(mFileName);
end;

procedure TDiagnosticLogFolder.Cleanup(ADays: Integer);
var
  mFileName: string;
  mLimit: TDateTime;
begin
  if (ADays <= 0) or not TDirectory.Exists(FFolder) then
  begin
    Exit;
  end;
  mLimit := IncDay(Now, -ADays);
  try
    for mFileName in TDirectory.GetFiles(FFolder, cFilePattern) + TDirectory.GetFiles(FFolder, cMapPattern) do
    begin
      if TFile.GetLastWriteTime(mFileName) < mLimit then
      begin
        System.SysUtils.DeleteFile(mFileName);
      end;
    end;
  except
    on EInOutError do
      ;
  end;
end;

procedure TDiagnosticLogFolder.WriteMap(const ALines: TArray<string>);
begin
  if Length(ALines) = 0 then
  begin
    Exit;
  end;
  try
    ForceDirectories(FFolder);
    TFile.WriteAllLines(TPath.Combine(FFolder, Format('diag-map-%s-%s.txt', [FormatDateTime('yyyymmdd', Now),
      FTag])), ALines, TEncoding.UTF8);
  except
    on EInOutError do
      ;
    on EStreamError do
      ;
  end;
end;

end.
