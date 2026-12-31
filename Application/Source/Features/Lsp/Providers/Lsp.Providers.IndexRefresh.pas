/// <summary>Index der aktiven Unit nach der Tipp-Pause (#492): didChange plant das Neueinlesen des ungespeicherten
/// Texts, erst nach der Verzögerung ohne weitere Änderung läuft es.</summary>
/// <remarks>
/// Index der aktiven Unit nach der Tipp-Pause (#492): didChange plant das
/// Neueinlesen des ungespeicherten Texts; erst nach ADelayMs ohne weitere
/// Änderung läuft AApply (im Hintergrund-Thread des Debouncers). So steht eine
/// neue Deklaration ohne Speichern in Vervollständigung und Hover bereit.
/// Beim Schließen verwirft Closed eine geplante Aktion; der Aufrufer liest die
/// Datei dann wieder von der Platte ein.
/// TLspUsesChanges (#896) merkt je Datei die uses-Listen des zuletzt
/// übernommenen Texts: Ändern sie sich, prüft der Aufrufer die übrigen offenen
/// Units neu, denn ihr Unit-Zyklus (uses-cycle) kann über die geänderte Unit
/// laufen. Änderungen außerhalb der uses lösen das nicht aus.</remarks>
unit Lsp.Providers.IndexRefresh;

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  Lsp.Internals.Debouncer,
  Lsp.Contract.Editor;

type
  /// <summary>Ungespeicherten Text von AFileName in den Index übernehmen.</summary>
  TIndexTextApply = reference to procedure(const AFileName, AText: string);

  TLspIndexRefresh = class(TInterfacedObject, ILspIndexRefresh)
  public const
    cDefaultDelayMs = 500;
  private
    FDebouncer: TDebouncer;
    FApply: TIndexTextApply;
    /// <summary>Fehlerbehandlung des zugrunde liegenden Debouncers.</summary>
    function GetOnError: TProc<Exception>;
    /// <summary>Setzt die Fehlerbehandlung des zugrunde liegenden Debouncers.</summary>
    procedure SetOnError(const AValue: TProc<Exception>);
  public
    /// <summary>Bei ADelayMs = 0 läuft AApply sofort im aufrufenden Thread (in Tests).</summary>
    constructor Create(ADelayMs: Cardinal; const AApply: TIndexTextApply);
    /// <summary>Verwirft Geplantes und wartet auf eine laufende Übernahme.</summary>
    destructor Destroy; override;
    /// <summary>Text einer Pascal-Quelle hat sich geändert; andere Dateien werden ignoriert.</summary>
    procedure Changed(const AFileName, AText: string);
    /// <summary>Verwirft ein geplantes Neueinlesen für die geschlossene Datei AFileName.</summary>
    procedure Closed(const AFileName: string);
    /// <summary>Gehört AFileName zu den Units, die beim Tippen neu eingelesen werden?</summary>
    class function Applies(const AFileName: string): Boolean; static;
    /// <summary>Wird bei Ausnahmen des Neueinlesens im Hintergrund aufgerufen; ohne Zuweisung werden sie
    /// verschluckt.</summary>
    property OnError: TProc<Exception> read GetOnError write SetOnError;
  end;

  /// <summary>uses-Listen je Datei seit der letzten Übernahme (#896). Threadsicher.</summary>
  TLspUsesChanges = class(TInterfacedObject, ILspUsesChanges)
  private
    FLock: TObject;
    /// <summary>Datei (groß) -> Signatur der uses-Listen.</summary>
    FSignatures: TDictionary<string, string>;
  public
    /// <summary>Leere Tabelle der uses-Signaturen mit eigener Sperre.</summary>
    constructor Create;
    destructor Destroy; override;
    /// <summary>Haben sich die uses-Listen von AFileName gegenüber dem letzten Aufruf geändert? Beim ersten
    /// Aufruf je Datei True (der Stand davor ist unbekannt).</summary>
    function Changed(const AFileName, AText: string): Boolean;
    /// <summary>Datei geschlossen: Der nächste Changed gilt wieder als erster.</summary>
    procedure Forget(const AFileName: string);
    /// <summary>Abschnitt und Name jedes uses-Eintrags in Reihenfolge, z. B. "I:SYSUTILS|M:UKUNDE".</summary>
    class function Signature(const AText: string): string; static;
  end;

implementation

uses
  Atlas.Text.PathKeys,
  Atlas.Common.Pascal.Lexer,
  Atlas.Common.Pascal.UsesClauses;

{ TLspIndexRefresh }

constructor TLspIndexRefresh.Create(ADelayMs: Cardinal; const AApply: TIndexTextApply);
begin
  inherited Create;
  FApply := AApply;
  FDebouncer := TDebouncer.Create(ADelayMs);
end;

destructor TLspIndexRefresh.Destroy;
begin
  FDebouncer.Free;
  inherited;
end;

function TLspIndexRefresh.GetOnError: TProc<Exception>;
begin
  Result := FDebouncer.OnError;
end;

procedure TLspIndexRefresh.SetOnError(const AValue: TProc<Exception>);
begin
  FDebouncer.OnError := AValue;
end;

procedure TLspIndexRefresh.Changed(const AFileName, AText: string);
var
  mApply: TIndexTextApply;
begin
  if not Applies(AFileName) or not Assigned(FApply) then
  begin
    Exit;
  end;
  mApply := FApply;
  FDebouncer.Schedule(TPathKeys.KeyOf(AFileName),
    procedure
    begin
      mApply(AFileName, AText);
    end);
end;

procedure TLspIndexRefresh.Closed(const AFileName: string);
begin
  FDebouncer.Cancel(TPathKeys.KeyOf(AFileName));
end;

class function TLspIndexRefresh.Applies(const AFileName: string): Boolean;
var
  mExtension: string;
begin
  mExtension := LowerCase(ExtractFileExt(AFileName));
  Result := (mExtension = '.pas') or (mExtension = '.dpr');
end;

{ TLspUsesChanges }

constructor TLspUsesChanges.Create;
begin
  inherited Create;
  FLock := TObject.Create;
  FSignatures := TDictionary<string, string>.Create;
end;

destructor TLspUsesChanges.Destroy;
begin
  FSignatures.Free;
  FLock.Free;
  inherited;
end;

function TLspUsesChanges.Changed(const AFileName, AText: string): Boolean;
var
  mCurrent, mPrevious: string;
begin
  mCurrent := Signature(AText);
  System.TMonitor.Enter(FLock);
  try
    Result := not FSignatures.TryGetValue(TPathKeys.KeyOf(AFileName), mPrevious) or (mPrevious <> mCurrent);
    FSignatures.AddOrSetValue(TPathKeys.KeyOf(AFileName), mCurrent);
  finally
    System.TMonitor.Exit(FLock);
  end;
end;

procedure TLspUsesChanges.Forget(const AFileName: string);
begin
  System.TMonitor.Enter(FLock);
  try
    FSignatures.Remove(TPathKeys.KeyOf(AFileName));
  finally
    System.TMonitor.Exit(FLock);
  end;
end;

class function TLspUsesChanges.Signature(const AText: string): string;
var
  mReference: TUsesReference;
begin
  Result := '';
  for mReference in TPascalUses.References(TPascalLexer.Tokenize(AText)) do
  begin
    if Result <> '' then
    begin
      Result := Result + '|';
    end;
    if mReference.InInterface then
    begin
      Result := Result + 'I:';
    end
    else
    begin
      Result := Result + 'M:';
    end;
    Result := Result + UpperCase(mReference.Name);
  end;
end;

end.
