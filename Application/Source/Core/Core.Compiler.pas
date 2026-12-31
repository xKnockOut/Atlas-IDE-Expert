/// <summary>Edition je Delphi-Installation erkennen und merken; Auftrag eines Compilerlaufs mit dcc.</summary>
/// <remarks>
/// Host-Rolle Core: Ist der Kommandozeilen-Compiler nutzbar (#261)?
/// - TCoreCompileJob beschreibt einen Compilerlauf mit dcc.
/// - TCoreCompilerEditions erkennt je BDS-Wurzel und Version vorher, ob
///   dcc32/dcc64 da und nutzbar ist (Probelauf ohne Argumente, Lizenztext der
///   Starter bzw. Community Edition), und merkt sich das in
///   %LOCALAPPDATA%\Atlas\compiler-editions.json (Atlas.Common.Compiler.Edition).
/// Ohne nutzbaren Kommandozeilen-Compiler baut eine laufende RAD Studio mit
/// Atlas (Werkzeug build_project), keine eigene Bau-IDE (#1904).
/// Der Prozess kommt von außen, damit die Tests ohne
/// Windows laufen.</remarks>
unit Core.Compiler;

interface

uses
  System.SysUtils,
  Atlas.Common.Logging.Contract,
  Atlas.Common.Compiler.Contract,
  Atlas.Common.Compiler.Edition,
  Atlas.Common.Compiler.Backend,
  Atlas.Common.Compiler.Settings;

type
  /// <summary>Ein Compilerlauf mit dcc und fertigem Aufruf.</summary>
  TCoreCompileJob = record
    Backend: TCompilerBackend;
    /// <summary>Über den Befehl „Projekt kompilieren“ statt nach dem Speichern.</summary>
    Manual: Boolean;
    /// <summary>Aufruf von dcc32/dcc64 (nur Backend Dcc).</summary>
    Request: TCompilerRequest;
    /// <summary>Eigener Ausgabeordner von dcc; entsteht erst vor dem Lauf.</summary>
    OutputDir: string;
    Project: string;
    Platform: string;
    BdsRoot: string;
    Version: string;
    Settings: TCompilerSettings;
  end;

  TCoreCompilerEditions = class
  private
    FProcess: ICompilerProcess;
    FLogger: ILogger;
    FFileName: string;
    FLock: TObject;
    FCache: TCompilerEditionCache;
    FLoaded: Boolean;
    /// <summary>Liest den Cache beim ersten Zugriff aus seiner Datei, wenn es sie gibt.</summary>
    procedure EnsureLoaded;
    /// <summary>Schreibt den Cache in seine Datei; ein Fehler beim Schreiben bleibt ohne Folgen.</summary>
    procedure Save;
    /// <summary>Merkt die Edition AEdition für die BDS-Wurzel ABdsRoot in Version AVersion mit dem Stand
    /// AStamp.</summary>
    procedure Store(const ABdsRoot, AVersion, AStamp: string; AEdition: TCompilerEdition);
  public
    /// <summary>AFileName: Ablage des Zwischenspeichers ('' = nur im Speicher).</summary>
    constructor Create(const AProcess: ICompilerProcess; const ALogger: ILogger; const AFileName: string);
    destructor Destroy; override;
    /// <summary>Ausgabe zu AExecutable (dcc32/dcc64 unter ABdsRoot): aus dem Zwischenspeicher oder per Probelauf.
    /// Threadsicher.</summary>
    function Resolve(const ABdsRoot, AVersion, AExecutable: string): TCompilerEdition;
    /// <summary>Ein echter Lauf hat den Lizenztext gezeigt (#261): merken. Threadsicher.</summary>
    procedure Remember(const ABdsRoot, AVersion, AExecutable: string; AEdition: TCompilerEdition);
    /// <summary>Fingerabdruck einer Datei aus Größe und Zeitstempel; '' ohne Datei.</summary>
    class function StampOf(const AFileName: string): string; static;
    /// <summary>%LOCALAPPDATA%\Atlas\compiler-editions.json.</summary>
    class function DefaultFile: string; static;
  end;

implementation

uses
  System.IOUtils,
  System.DateUtils,
  Atlas.Common.Documents.AtomicFile,
  Atlas.Text.Files,
  Atlas.Text.AppData;

{ TCoreCompilerEditions }

constructor TCoreCompilerEditions.Create(const AProcess: ICompilerProcess; const ALogger: ILogger;
  const AFileName: string);
begin
  inherited Create;
  FProcess := AProcess;
  FLogger := ALogger;
  FFileName := AFileName;
  FLock := TObject.Create;
  FCache := TCompilerEditionCache.Create;
end;

destructor TCoreCompilerEditions.Destroy;
begin
  FCache.Free;
  FLock.Free;
  inherited;
end;

procedure TCoreCompilerEditions.EnsureLoaded;
begin
  if FLoaded then
  begin
    Exit;
  end;
  FLoaded := True;
  if (FFileName = '') or not TFile.Exists(FFileName) then
  begin
    Exit;
  end;
  try
    FCache.Load(TFile.ReadAllText(FFileName, TEncoding.UTF8));
  except
    on E: Exception do
      FLogger.Warning('Erkannte Delphi-Ausgaben nicht lesbar: ' + E.ClassName);
  end;
end;

procedure TCoreCompilerEditions.Save;
begin
  if FFileName = '' then
  begin
    Exit;
  end;
  try
    ForceDirectories(ExtractFileDir(FFileName));
    TAtomicFile.WriteText(FFileName, FCache.ToJson, TEncoding.UTF8);
  except
    on E: Exception do
      FLogger.Warning('Erkannte Delphi-Ausgaben nicht gespeichert: ' + E.ClassName);
  end;
end;

procedure TCoreCompilerEditions.Store(const ABdsRoot, AVersion, AStamp: string; AEdition: TCompilerEdition);
var
  mEntry: TCompilerEditionEntry;
begin
  mEntry := Default(TCompilerEditionEntry);
  mEntry.Root := ABdsRoot;
  mEntry.Version := AVersion;
  mEntry.Edition := AEdition;
  mEntry.Stamp := AStamp;
  mEntry.Checked := DateToISO8601(Now, False);
  FCache.Store(mEntry);
  Save;
end;

function TCoreCompilerEditions.Resolve(const ABdsRoot, AVersion, AExecutable: string): TCompilerEdition;
var
  mStamp: string;
  mOutput: TArray<string>;
  mRequest: TCompilerRequest;
  mExists: Boolean;
begin
  mStamp := StampOf(AExecutable);
  TMonitor.Enter(FLock);
  try
    EnsureLoaded;
    Result := FCache.Find(ABdsRoot, AVersion, mStamp);
    if Result <> TCompilerEdition.Unknown then
    begin
      Exit;
    end;
    mExists := mStamp <> '';
    mOutput := nil;
    if mExists then
    begin
      // Ohne Argumente nennt sich dcc mit Kopfzeile und Aufrufhilfe; Starter und Community melden den Lizenztext.
      mRequest := Default(TCompilerRequest);
      mRequest.Executable := AExecutable;
      mRequest.WorkingDir := ExtractFileDir(AExecutable);
      try
        FProcess.Run(mRequest,
          procedure(const ALine: string)
          begin
            mOutput := mOutput + [ALine];
          end);
      except
        on E: ECompilerCancelled do
          raise;
        on E: Exception do
          FLogger.Warning('Probelauf des Compilers fehlgeschlagen: ' + E.ClassName);
      end;
    end;
    Result := TCompilerEditions.Detect(mExists, mOutput);
    FLogger.Info(Format('Delphi %s: %s', [AVersion, TCompilerEditions.Describe(Result)]));
    // Unklar (keine Ausgabe) wird nicht gemerkt; der nächste Lauf prüft erneut.
    if Result <> TCompilerEdition.Unknown then
    begin
      Store(ABdsRoot, AVersion, mStamp, Result);
    end;
  finally
    TMonitor.Exit(FLock);
  end;
end;

procedure TCoreCompilerEditions.Remember(const ABdsRoot, AVersion, AExecutable: string; AEdition: TCompilerEdition);
begin
  TMonitor.Enter(FLock);
  try
    EnsureLoaded;
    Store(ABdsRoot, AVersion, StampOf(AExecutable), AEdition);
  finally
    TMonitor.Exit(FLock);
  end;
end;

class function TCoreCompilerEditions.StampOf(const AFileName: string): string;
begin
  Result := '';
  try
    if TFile.Exists(AFileName) then
    begin
      Result := Format('%d-%s', [TFile.GetSize(AFileName),
        DateToISO8601(TFile.GetLastWriteTimeUtc(AFileName), True)]);
    end;
  except
    on E: Exception do
    begin
      if not TTextFiles.IsFileError(E) then
      begin
        raise;
      end;
      Result := '';
    end;
  end;
end;

class function TCoreCompilerEditions.DefaultFile: string;
begin
  Result := TPath.Combine(TPath.Combine(TAppData.Local, 'Atlas'),
    TCompilerEditionCache.cFileName);
end;

end.
