/// <summary>Entlädt das Package eines Moduls in der laufenden IDE wirklich und lädt es wieder.</summary>
/// <remarks>
/// Zweite Stufe von „Entladen“ (#3926): Beim Ab- und Anmelden über Base bleibt der Code des Moduls im Speicher; erst
/// hier verschwindet er. Hält jemand noch einen Verweis darauf, stürzt die IDE ab, und genau das soll ein eigener Satz
/// zeigen, nie der normale Lauf. Der Weg geht nicht über die Package-Dienste der IDE, denn die tragen das Package in
/// der Liste der bekannten Packages aus: Danach fehlte es nach dem nächsten Start. Nach so einem Lauf gehört die IDE
/// neu gestartet; sie kennt das Package noch unter seinem alten Platz im Speicher. Nur im Hauptthread.</remarks>
unit Atlas.IDE.SelfTest.Core.PackageSwitch;

interface

uses
  System.SysUtils,
  System.Generics.Collections;

type
  /// <summary>Zugriff auf die Packages dieses Prozesses; setzt die Shell (Atlas.IDE.SelfTest.Shell.Disruption).
  /// </summary>
  TAtlasPackageSystem = record
    /// <summary>HMODULE des Packages, aus dem ein Modul stammt; 0, wenn es nicht angemeldet ist.</summary>
    HandleOf: TFunc<string, NativeUInt>;
    /// <summary>Voller Dateiname zu einem HMODULE.</summary>
    FileOf: TFunc<NativeUInt, string>;
    /// <summary>Ist diese Datei im Prozess geladen?</summary>
    IsLoaded: TFunc<string, Boolean>;
    /// <summary>Finalisiert ein Package und gibt es frei.</summary>
    Unload: TProc<NativeUInt>;
    /// <summary>Lädt und initialisiert ein Package; eine Ausnahme nennt, warum es nicht geht.</summary>
    Load: TProc<string>;
  end;

  /// <summary>Entladen und Laden des Packages eines Moduls.</summary>
  IAtlasPackageSwitch = interface
    ['{FBF75738-2921-4205-AD05-9C1142C08287}']
    /// <summary>Entlädt das Package von AModuleId. Hält etwas anderes es im Speicher, lädt die Methode es wieder und
    /// gibt False mit dem Grund zurück.</summary>
    function Unload(const AModuleId: string; out AError: string): Boolean;
    /// <summary>Lädt das Package, das Unload für AModuleId entladen hat; gelungen, wenn sich das Modul danach wieder
    /// angemeldet hat.</summary>
    function Load(const AModuleId: string; out AError: string): Boolean;
  end;

  /// <summary>Entlädt über TAtlasPackageSystem und merkt sich die Dateien.</summary>
  TAtlasPackageSwitch = class(TInterfacedObject, IAtlasPackageSwitch)
  private type
    /// <summary>Entladenes Package, dessen Modul noch nicht wieder angemeldet ist.</summary>
    TEntry = record
      FileName: string;
      /// <summary>Seit dem Entladen schon wieder geladen; es fehlt nur die Anmeldung.</summary>
      Loaded: Boolean;
    end;
  private
    FSystem: TAtlasPackageSystem;
    FEntries: TDictionary<string, TEntry>;
    /// <summary>Lädt das Package AEntry von AModuleId, wenn es nicht schon geladen ist; False mit dem Grund.</summary>
    function TryLoadFile(const AModuleId: string; const AEntry: TEntry; out AError: string): Boolean;
  public
    /// <summary>ASystem: Zugriff auf die Packages.</summary>
    constructor Create(const ASystem: TAtlasPackageSystem);
    destructor Destroy; override;
    /// <inheritdoc/>
    function Unload(const AModuleId: string; out AError: string): Boolean;
    /// <inheritdoc/>
    function Load(const AModuleId: string; out AError: string): Boolean;
  end;

implementation

uses
  Atlas.IDE.SelfTest.Core.Texts;

type
  TId = TAtlasSelfTestCoreTextId;

/// <summary>Schlüssel für AModuleId ohne Unterschied zwischen Groß- und Kleinschreibung.</summary>
function KeyOf(const AModuleId: string): string;
begin
  Result := AModuleId.ToLowerInvariant;
end;

{ TAtlasPackageSwitch }

constructor TAtlasPackageSwitch.Create(const ASystem: TAtlasPackageSystem);
begin
  inherited Create;
  FSystem := ASystem;
  FEntries := TDictionary<string, TEntry>.Create;
end;

destructor TAtlasPackageSwitch.Destroy;
begin
  FreeAndNil(FEntries);
  inherited Destroy;
end;

function TAtlasPackageSwitch.Unload(const AModuleId: string; out AError: string): Boolean;
var
  mHandle: NativeUInt;
  mEntry: TEntry;
begin
  AError := '';
  mHandle := FSystem.HandleOf(AModuleId);
  if mHandle = 0 then
  begin
    AError := TAtlasSelfTestCoreTexts.Fmt(TId.PackageNotFound, [AModuleId]);
    Exit(False);
  end;
  mEntry.FileName := FSystem.FileOf(mHandle);
  mEntry.Loaded := False;
  // Vorher merken: Wirft das Entladen, ist das Package vielleicht trotzdem weg und muss sich laden lassen.
  FEntries.AddOrSetValue(KeyOf(AModuleId), mEntry);
  FSystem.Unload(mHandle);
  Result := not FSystem.IsLoaded(mEntry.FileName);
  if not Result then
  begin
    // Der Code liegt noch im Speicher, ist aber schon finalisiert: gleich wieder anlaufen lassen.
    if Load(AModuleId, AError) then
    begin
      AError := TAtlasSelfTestCoreTexts.Fmt(TId.PackageStillLoaded, [AModuleId]);
    end;
  end;
end;

function TAtlasPackageSwitch.TryLoadFile(const AModuleId: string; const AEntry: TEntry; out AError: string): Boolean;
begin
  AError := '';
  // Ein zweites Laden zählte nur das Handle hoch und riefe kein Register mehr auf.
  if AEntry.Loaded and FSystem.IsLoaded(AEntry.FileName) then
  begin
    Exit(True);
  end;
  try
    FSystem.Load(AEntry.FileName);
    Result := True;
  except
    on E: Exception do
    begin
      AError := TAtlasSelfTestCoreTexts.Fmt(TId.PackageNotLoaded, [AModuleId, E.Message]);
      Exit(False);
    end;
  end;
end;

function TAtlasPackageSwitch.Load(const AModuleId: string; out AError: string): Boolean;
var
  mEntry: TEntry;
begin
  if not FEntries.TryGetValue(KeyOf(AModuleId), mEntry) then
  begin
    AError := TAtlasSelfTestCoreTexts.Fmt(TId.PackageNotFound, [AModuleId]);
    Exit(False);
  end;
  if not TryLoadFile(AModuleId, mEntry, AError) then
  begin
    Exit(False);
  end;
  Result := FSystem.HandleOf(AModuleId) <> 0;
  if Result then
  begin
    FEntries.Remove(KeyOf(AModuleId));
  end
  else
  begin
    // Der Eintrag bleibt: Der nächste Versuch prüft nur noch die Anmeldung und nennt denselben Grund.
    mEntry.Loaded := True;
    FEntries.AddOrSetValue(KeyOf(AModuleId), mEntry);
    AError := TAtlasSelfTestCoreTexts.Fmt(TId.ModuleNotRegistered, [AModuleId]);
  end;
end;

end.
