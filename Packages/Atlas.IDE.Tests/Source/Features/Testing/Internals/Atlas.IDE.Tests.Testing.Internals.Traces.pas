/// <summary>Spuren der Tests außerhalb des Testordners ohne VCL: Orte, Stände, Vergleich und Entfernen.</summary>
/// <remarks>
/// Spuren der Tests außerhalb des Testordners (#2625, tests.traces.*), ohne VCL, Windows und Open Tools API, auch
/// unter FPC prüfbar:
/// - Orte: Überwacht werden Ordner (Vorgabe %APPDATA%, %LOCALAPPDATA%, Benutzerprofil, Projektordner) und
///   Registry-Pfade (Vorgabe HKCU\Software); tests.traces.folders und tests.traces.registry ersetzen die Vorgabe.
///   Erlaubt sind immer Temp, der Ordner der Vergleichsdateien (tests.approvalFolder), die Ausgabeordner des
///   Projekts (Win32, Win64, __history), die Ordner von Atlas und der IDE (der Lauf schreibt selbst dorthin);
///   tests.traces.allow ergänzt eigene Muster. Ein Muster mit * und ? gilt für den Ort und alles darunter.
///   Liegt eine Wurzel in einer anderen, entfällt sie. Erlaubte Orte werden gar nicht erst gelesen.
/// - Stand: TAtlasTraceMonitor.Take sammelt die Einträge aller Wurzeln über die Quellen (IAtlasTraceSource) mit einer
///   Obergrenze für Zahl und Zeit; Truncated sagt, dass sie erreicht wurde. Das Dateisystem ist hier
///   (TAtlasTraceFiles), die Registry in Atlas.IDE.Tests.Testing.Providers.TraceRegistry.
/// - Vergleich: Compare findet neue, geänderte und gelöschte Einträge zwischen zwei Ständen und ordnet sie einem
///   Schritt zu (je Fixture einer, -1 = der Lauf).
/// - Ergebnis: TAtlasTraceReports baut daraus die Sicht des Fensters und löscht auf Wunsch die neuen
/// Einträge.</remarks>
unit Atlas.IDE.Tests.Testing.Internals.Traces;

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Text.DUnitX,
  Atlas.IDE.Tests.Testing.Contract.Traces;

type
  /// <summary>Angaben aus der atlas.json (tests.traces.*); leere Listen heißen: nicht angegeben.</summary>
  TAtlasTraceConfig = record
    Folders: TArray<string>;
    Registry: TArray<string>;
    Allow: TArray<string>;
  end;

  /// <summary>Wohin gesucht wird: Vorgaben, Umgebungsvariablen und Muster.</summary>
  TAtlasTraceScopes = class
  public const
    /// <summary>Obergrenzen eines Standes.</summary>
    cMaxEntries = 200000;
    cMaxMs = 30000;
    /// <summary>Platzhalter für den Ordner des Testprojekts.</summary>
    cProjectToken = '{project}';
    cRegistryPrefix = 'HK';
  public
    /// <summary>Ordner der Vorgabe: %APPDATA%, %LOCALAPPDATA%, Benutzerprofil, Projektordner.</summary>
    class function DefaultFolders: TArray<string>; static;
    /// <summary>Registry-Pfade der Vorgabe: HKCU\Software.</summary>
    class function DefaultRegistry: TArray<string>; static;
    /// <summary>Immer erlaubte Orte (Muster), ohne den Ordner der Vergleichsdateien.</summary>
    class function BuiltInAllow: TArray<string>; static;
    /// <summary>tests.traces.* aus dem Text einer atlas.json; leer ohne Angabe oder bei ungültigem Text.</summary>
    class function ConfigOfSettings(const AJson: string): TAtlasTraceConfig; static;
    /// <summary>tests.traces.* der nächsten atlas.json von AFileName aufwärts.</summary>
    class function ConfigOfFile(const AFileName: string): TAtlasTraceConfig; static;
    /// <summary>%NAME% aus AEnv und {project} (AProjectFolder) in AText ersetzen; Unbekanntes bleibt stehen.
    /// </summary>
    class function Expand(const AText, AProjectFolder: string; const AEnv: TFunc<string, string>): string; static;
    /// <summary>Wurzeln und erlaubte Orte aus AConfig: Vorgabe, wo nichts angegeben ist, alles aufgelöst; nicht
    /// aufgelöste Wurzeln und Wurzeln in anderen fallen weg. AApprovalFolder ('' ohne) ist der Ordner der
    /// Vergleichsdateien.</summary>
    class function ScopeOf(const AConfig: TAtlasTraceConfig; const AProjectFolder, AApprovalFolder: string;
      const AEnv: TFunc<string, string>): TAtlasTraceScope; static;
    /// <summary>Ist ARoot ein Registry-Pfad (HKCU\…, HKLM\…)?</summary>
    class function IsRegistry(const ARoot: string): Boolean; static;
    /// <summary>Gilt APath nach einem der Muster als erlaubt (das Muster selbst oder ein Ort darunter, ohne
    /// Groß- und Kleinschreibung, \ und / gleich)?</summary>
    class function Matches(const APath: string; const APatterns: TArray<string>): Boolean; static;
  end;

  /// <summary>Nimmt die Einträge der Quellen an, mit Obergrenze für Zahl und Zeit.</summary>
  TAtlasTraceCollector = class(TInterfacedObject, IAtlasTraceCollector)
  private const
    /// <summary>Die Uhr wird nur bei jedem so vielen Aufruf gefragt.</summary>
    cClockEvery = 64;
  private
    FAllow: TArray<string>;
    FLimits: TAtlasTraceLimits;
    FClock: TFunc<Int64>;
    FStart: Int64;
    FCalls: Integer;
    FTruncated: Boolean;
    FEntries: TDictionary<string, TAtlasTraceEntry>;
    /// <summary>Ist die Zeit- oder Mengengrenze erreicht? Die Uhr wird nur bei jedem cClockEvery-ten Aufruf
    /// gefragt.</summary>
    function Expired: Boolean;
  public
    /// <summary>AClock liefert Millisekunden (nur Differenzen zählen).</summary>
    constructor Create(const AAllow: TArray<string>; const ALimits: TAtlasTraceLimits; const AClock: TFunc<Int64>);
    destructor Destroy; override;
    /// <inheritdoc/>
    function Add(const AEntry: TAtlasTraceEntry): Boolean;
    /// <inheritdoc/>
    function Allowed(const APath: string): Boolean;
    /// <summary>Gesammelter Stand, nach Pfad sortiert.</summary>
    function Snapshot: TAtlasTraceSnapshot;
  end;

  /// <summary>Quelle der Dateien: Name, Größe und Änderungszeit unter einem Ordner.</summary>
  TAtlasTraceFiles = class(TInterfacedObject, IAtlasTraceSource)
  public
    /// <inheritdoc/>
    function Handles(const ARoot: string): Boolean;
    /// <inheritdoc/>
    procedure Collect(const ARoot: string; const ACollector: IAtlasTraceCollector);
    /// <inheritdoc/>
    function Remove(const AEntry: TAtlasTraceEntry): Boolean;
  end;

  /// <summary>Prüfsumme für Stempel.</summary>
  TAtlasTraceStamp = class
  public
    /// <summary>FNV-1a über die Zeichen von AText als acht Hexziffern.</summary>
    class function Hash(const AText: string): string; static;
  end;

  /// <summary>Stand nehmen und Stände vergleichen.</summary>
  TAtlasTraceMonitor = class
  public
    /// <summary>Stand der Wurzeln von AScope über ASources (die erste, die eine Wurzel liest).</summary>
    class function Take(const AScope: TAtlasTraceScope; const ASources: TArray<IAtlasTraceSource>;
      const AClock: TFunc<Int64>): TAtlasTraceSnapshot; static;
    /// <summary>Neue, geänderte und gelöschte Einträge von AAfter gegenüber ABefore, alle mit Schritt AStep, nach
    /// Pfad sortiert.</summary>
    class function Compare(const ABefore, AAfter: TAtlasTraceSnapshot; AStep: Integer): TArray<TAtlasTraceChange>;
      static;
  end;

  /// <summary>Schritte einer Spurensuche: je Fixture einer.</summary>
  TAtlasTraceTargets = class
  public
    /// <summary>Fixture AFixtureIndex von AUnit (Datei AFileName; -1 = alle) als Schritt anhängen: Titel „Unit.Fixture“
    /// mit Sprungziel, dazu die Namen für --run in AGroups. Eine Fixture, die schon in ASteps steht, und eine ohne
    /// startbare Tests bleiben weg.</summary>
    class procedure Add(const AUnit: TDUnitXUnit; const AFileName: string; AFixtureIndex: Integer;
      var ASteps: TArray<TAtlasTraceStep>; var AGroups: TArray<TArray<string>>); static;
  end;

  /// <summary>Ergebnis von „Spuren entfernen“.</summary>
  TAtlasTraceRemoval = record
    Removed: TArray<TAtlasTraceEntry>;
    Failed: TArray<TAtlasTraceEntry>;
  end;

  /// <summary>Sicht für das Fenster und Entfernen der neuen Einträge.</summary>
  TAtlasTraceReports = class
  public
    /// <summary>Fertige Sicht: Zeilen nach Schritt, dann Pfad. ATruncated (ein Stand war abgeschnitten) fügt den
    /// Hinweis mit AEntries (Zahl der Einträge des Standes) hinzu. ASteps leer = ein Lauf.</summary>
    class function ViewOf(const AChanges: TArray<TAtlasTraceChange>; const ASteps: TArray<TAtlasTraceStep>;
      ATruncated: Boolean; AEntries: Integer; const ATexts: TAtlasTraceTexts): TAtlasTraceView; static;
    /// <summary>Neue Einträge unter AChanges (Added), tiefste Pfade zuerst, damit Unterschlüssel vor ihren
    /// Schlüsseln gelöscht werden.</summary>
    class function Removable(const AChanges: TArray<TAtlasTraceChange>): TArray<TAtlasTraceEntry>; static;
    /// <summary>Neue Einträge löschen; geänderte und gelöschte bleiben unberührt.</summary>
    class function Remove(const AChanges: TArray<TAtlasTraceChange>;
      const ASources: TArray<IAtlasTraceSource>): TAtlasTraceRemoval; static;
    /// <summary>AChanges ohne die Einträge in ARemoved (Added mit diesem Pfad).</summary>
    class function Without(const AChanges: TArray<TAtlasTraceChange>;
      const ARemoved: TArray<TAtlasTraceEntry>): TArray<TAtlasTraceChange>; static;
  end;

implementation

uses
  System.Classes,
  Atlas.Text.DUnitX.CommandLine,
  System.JSON,
  System.Generics.Defaults,
  Atlas.Text.Json,
  Atlas.IDE.Tests.Testing.Internals.SettingsFile,
  Atlas.IDE.Tests.Testing.Internals.Lists;

const
  /// <summary>FILE_ATTRIBUTE_REPARSE_POINT: Verknüpfung (Junction, Symlink) unter Windows.</summary>
  cReparsePoint = $400;
  cEnvOpen = '%';
  cTestsKey = 'tests';
  cTracesKey = 'traces';
  cFoldersKey = 'folders';
  cRegistryKey = 'registry';
  cAllowKey = 'allow';
  cStampSeparator = '|';
  cHashSeed = $811C9DC5;
  cHashPrime = $01000193;
  cHexDigits = 8;

{ TAtlasTraceScopes }

class function TAtlasTraceScopes.DefaultFolders: TArray<string>;
begin
  Result := TArray<string>.Create('%APPDATA%', '%LOCALAPPDATA%', '%USERPROFILE%', cProjectToken);
end;

class function TAtlasTraceScopes.DefaultRegistry: TArray<string>;
begin
  Result := TArray<string>.Create('HKCU\Software');
end;

class function TAtlasTraceScopes.BuiltInAllow: TArray<string>;
begin
  Result := TArray<string>.Create('%TEMP%', '%TMP%', '%APPDATA%\Atlas', '%LOCALAPPDATA%\Atlas',
    '%APPDATA%\Embarcadero', '%LOCALAPPDATA%\Embarcadero', '*\Win32', '*\Win64', '*\Win64x', '*\Linux64',
    '*\__history', '*\__recovery', 'HKCU\Software\Embarcadero');
end;

class function TAtlasTraceScopes.ConfigOfSettings(const AJson: string): TAtlasTraceConfig;
var
  mRoot, mTraces: TJSONObject;
begin
  Result := Default(TAtlasTraceConfig);
  mRoot := TJsonRead.ParseObject(AJson);
  if mRoot = nil then
  begin
    Exit;
  end;
  try
    mTraces := TJsonRead.Obj(TJsonRead.Obj(mRoot, cTestsKey), cTracesKey);
    Result.Folders := TJsonRead.TrimmedStrings(mTraces, cFoldersKey);
    Result.Registry := TJsonRead.TrimmedStrings(mTraces, cRegistryKey);
    Result.Allow := TJsonRead.TrimmedStrings(mTraces, cAllowKey);
  finally
    mRoot.Free;
  end;
end;

class function TAtlasTraceScopes.ConfigOfFile(const AFileName: string): TAtlasTraceConfig;
begin
  Result := ConfigOfSettings(TAtlasTestsSettingsFile.TextOf(AFileName));
end;

/// <summary>AText mit AValue statt der Zeichen von AFrom bis ATo (beide 1-basiert, eingeschlossen).</summary>
function Splice(const AText: string; AFrom, ATo: Integer; const AValue: string): string;
begin
  Result := Copy(AText, 1, AFrom - 1) + AValue + Copy(AText, ATo + 1, MaxInt);
end;

class function TAtlasTraceScopes.Expand(const AText, AProjectFolder: string;
  const AEnv: TFunc<string, string>): string;
var
  mFrom, mClose: Integer;
  mName, mValue: string;
begin
  Result := StringReplace(AText, cProjectToken, ExcludeTrailingPathDelimiter(AProjectFolder), [rfReplaceAll,
    rfIgnoreCase]);
  mFrom := 1;
  while mFrom <= Length(Result) do
  begin
    mFrom := Pos(cEnvOpen, Result, mFrom);
    if mFrom = 0 then
    begin
      Break;
    end;
    mClose := Pos(cEnvOpen, Result, mFrom + 1);
    if mClose = 0 then
    begin
      Break;
    end;
    mName := Copy(Result, mFrom + 1, mClose - mFrom - 1);
    mValue := '';
    if Assigned(AEnv) and (mName <> '') then
    begin
      mValue := AEnv(mName);
    end;
    if mValue = '' then
    begin
      mFrom := mClose;
    end
    else
    begin
      mValue := ExcludeTrailingPathDelimiter(mValue);
      Result := Splice(Result, mFrom, mClose, mValue);
      mFrom := mFrom + Length(mValue);
    end;
  end;
end;

class function TAtlasTraceScopes.IsRegistry(const ARoot: string): Boolean;
begin
  Result := SameText(Copy(ARoot, 1, Length(cRegistryPrefix)), cRegistryPrefix);
end;

/// <summary>Pfad für Vergleiche: klein, / statt \, ohne abschließenden Trenner.</summary>
function NormalizedPath(const APath: string): string;
begin
  Result := AnsiLowerCase(StringReplace(APath, '\', '/', [rfReplaceAll]));
  while (Result <> '') and (Result[Length(Result)] = '/') do
  begin
    Delete(Result, Length(Result), 1);
  end;
end;

class function TAtlasTraceScopes.Matches(const APath: string; const APatterns: TArray<string>): Boolean;
var
  mPath, mPattern: string;
begin
  Result := False;
  mPath := NormalizedPath(APath);
  for mPattern in APatterns do
  begin
    if mPattern = '' then
    begin
      Continue;
    end;
    if TAtlasTestListModel.PatternMatches(NormalizedPath(mPattern), mPath) or
      TAtlasTestListModel.PatternMatches(NormalizedPath(mPattern) + '/*', mPath) then
    begin
      Exit(True);
    end;
  end;
end;

/// <summary>Liegt ARoot in AOuter (oder ist gleich)?</summary>
function IsInside(const ARoot, AOuter: string): Boolean;
var
  mRoot, mOuter: string;
begin
  mRoot := NormalizedPath(ARoot);
  mOuter := NormalizedPath(AOuter);
  Result := (mRoot = mOuter) or (Copy(mRoot, 1, Length(mOuter) + 1) = mOuter + '/');
end;

/// <summary>Wurzeln ohne die, die in einer anderen liegen (bei gleichen die erste).</summary>
function ReducedRoots(const ARoots: TArray<string>): TArray<string>;
var
  mIndex, mOther: Integer;
  mInside: Boolean;
begin
  Result := nil;
  for mIndex := 0 to High(ARoots) do
  begin
    mInside := False;
    for mOther := 0 to High(ARoots) do
    begin
      if (mOther <> mIndex) and IsInside(ARoots[mIndex], ARoots[mOther]) and
        (not IsInside(ARoots[mOther], ARoots[mIndex]) or (mOther < mIndex)) then
      begin
        mInside := True;
        Break;
      end;
    end;
    if not mInside then
    begin
      Result := Result + [ARoots[mIndex]];
    end;
  end;
end;

class function TAtlasTraceScopes.ScopeOf(const AConfig: TAtlasTraceConfig; const AProjectFolder,
  AApprovalFolder: string; const AEnv: TFunc<string, string>): TAtlasTraceScope;
var
  mFolders, mRegistry, mAllow: TArray<string>;
  mText, mExpanded: string;
  mRoots: TArray<string>;
begin
  Result := Default(TAtlasTraceScope);
  mFolders := AConfig.Folders;
  if Length(mFolders) = 0 then
  begin
    mFolders := DefaultFolders;
  end;
  mRegistry := AConfig.Registry;
  if Length(mRegistry) = 0 then
  begin
    mRegistry := DefaultRegistry;
  end;
  mRoots := nil;
  for mText in mFolders + mRegistry do
  begin
    mExpanded := Expand(mText, AProjectFolder, AEnv);
    // Eine Wurzel mit offener Variable gibt es auf diesem Rechner nicht.
    if (mExpanded <> '') and (Pos(cEnvOpen, mExpanded) = 0) then
    begin
      mRoots := mRoots + [mExpanded];
    end;
  end;
  Result.Roots := ReducedRoots(mRoots);
  mAllow := BuiltInAllow + AConfig.Allow;
  if AApprovalFolder <> '' then
  begin
    mAllow := mAllow + [AApprovalFolder];
  end;
  for mText in mAllow do
  begin
    mExpanded := Expand(mText, AProjectFolder, AEnv);
    if Pos(cEnvOpen, mExpanded) = 0 then
    begin
      Result.Allow := Result.Allow + [mExpanded];
    end;
  end;
  Result.Limits.MaxEntries := cMaxEntries;
  Result.Limits.MaxMs := cMaxMs;
end;

{ TAtlasTraceCollector }

constructor TAtlasTraceCollector.Create(const AAllow: TArray<string>; const ALimits: TAtlasTraceLimits;
  const AClock: TFunc<Int64>);
begin
  inherited Create;
  FAllow := AAllow;
  FLimits := ALimits;
  FClock := AClock;
  if Assigned(FClock) then
  begin
    FStart := FClock();
  end;
  FEntries := TDictionary<string, TAtlasTraceEntry>.Create;
end;

destructor TAtlasTraceCollector.Destroy;
begin
  FEntries.Free;
  FAllow := nil;
  FClock := nil;
  inherited Destroy;
end;

function TAtlasTraceCollector.Expired: Boolean;
begin
  Inc(FCalls);
  if (FLimits.MaxMs > 0) and Assigned(FClock) and (FCalls mod cClockEvery = 0) and
    (FClock() - FStart >= FLimits.MaxMs) then
  begin
    FTruncated := True;
  end;
  Result := FTruncated;
end;

function TAtlasTraceCollector.Add(const AEntry: TAtlasTraceEntry): Boolean;
begin
  if (FLimits.MaxEntries > 0) and (FEntries.Count >= FLimits.MaxEntries) then
  begin
    FTruncated := True;
  end;
  Result := not Expired;
  if Result then
  begin
    FEntries.AddOrSetValue(AnsiLowerCase(AEntry.Path), AEntry);
  end;
end;

function TAtlasTraceCollector.Allowed(const APath: string): Boolean;
begin
  // Nach der Obergrenze ist jeder Ort „erlaubt“: Die Quelle läuft aus, ohne weiter zu lesen.
  Result := Expired or TAtlasTraceScopes.Matches(APath, FAllow);
end;

function TAtlasTraceCollector.Snapshot: TAtlasTraceSnapshot;
var
  mKeys: TArray<string>;
  mIndex: Integer;
begin
  Result := Default(TAtlasTraceSnapshot);
  Result.Truncated := FTruncated;
  mKeys := FEntries.Keys.ToArray;
  TArray.Sort<string>(mKeys, TComparer<string>.Construct(
    function(const ALeft, ARight: string): Integer
    begin
      Result := CompareStr(ALeft, ARight);
    end));
  SetLength(Result.Entries, Length(mKeys));
  for mIndex := 0 to High(mKeys) do
  begin
    Result.Entries[mIndex] := FEntries[mKeys[mIndex]];
  end;
end;

{ TAtlasTraceFiles }

function TAtlasTraceFiles.Handles(const ARoot: string): Boolean;
begin
  Result := not TAtlasTraceScopes.IsRegistry(ARoot);
end;

/// <summary>Einträge einer Datei in AFolder; False, wenn der Sammler voll ist.</summary>
function CollectFolder(const AFolder: string; const ACollector: IAtlasTraceCollector;
  APending: TStack<string>): Boolean;
var
  mRec: TSearchRec;
  mPath: string;
  mEntry: TAtlasTraceEntry;
begin
  Result := True;
  if FindFirst(IncludeTrailingPathDelimiter(AFolder) + '*', faAnyFile, mRec) <> 0 then
  begin
    Exit;
  end;
  try
    repeat
      if (mRec.Name = '.') or (mRec.Name = '..') then
      begin
        Continue;
      end;
      mPath := IncludeTrailingPathDelimiter(AFolder) + mRec.Name;
      if (mRec.Attr and faDirectory) <> 0 then
      begin
        // Verknüpfungen (Junctions im Benutzerprofil) führen im Kreis.
        if (mRec.Attr and cReparsePoint) = 0 then
        begin
          APending.Push(mPath);
        end;
      end
      else if not ACollector.Allowed(mPath) then
      begin
        mEntry.Kind := TAtlasTraceKind.Files;
        mEntry.Path := mPath;
        mEntry.Stamp := IntToStr(mRec.Size) + cStampSeparator + IntToStr(Round(mRec.TimeStamp * MSecsPerDay));
        Result := ACollector.Add(mEntry);
      end;
    until not Result or (FindNext(mRec) <> 0);
  finally
    FindClose(mRec);
  end;
end;

procedure TAtlasTraceFiles.Collect(const ARoot: string; const ACollector: IAtlasTraceCollector);
var
  mPending: TStack<string>;
  mFolder: string;
begin
  mPending := TStack<string>.Create;
  try
    mPending.Push(ExcludeTrailingPathDelimiter(ARoot));
    while mPending.Count > 0 do
    begin
      mFolder := mPending.Pop;
      if not ACollector.Allowed(mFolder) and not CollectFolder(mFolder, ACollector, mPending) then
      begin
        Break;
      end;
    end;
  finally
    mPending.Free;
  end;
end;

function TAtlasTraceFiles.Remove(const AEntry: TAtlasTraceEntry): Boolean;
begin
  Result := (AEntry.Kind = TAtlasTraceKind.Files) and DeleteFile(AEntry.Path);
end;

{ TAtlasTraceStamp }

class function TAtlasTraceStamp.Hash(const AText: string): string;
var
  mHash: UInt64;
  mChar: Char;
begin
  mHash := cHashSeed;
  for mChar in AText do
  begin
    mHash := ((mHash xor Ord(mChar)) * cHashPrime) and $FFFFFFFF;
  end;
  Result := IntToHex(mHash, cHexDigits);
end;

{ TAtlasTraceMonitor }

class function TAtlasTraceMonitor.Take(const AScope: TAtlasTraceScope; const ASources: TArray<IAtlasTraceSource>;
  const AClock: TFunc<Int64>): TAtlasTraceSnapshot;
var
  mCollector: TAtlasTraceCollector;
  mHold: IAtlasTraceCollector;
  mRoot: string;
  mSource: IAtlasTraceSource;
begin
  mCollector := TAtlasTraceCollector.Create(AScope.Allow, AScope.Limits, AClock);
  mHold := mCollector;
  for mRoot in AScope.Roots do
  begin
    for mSource in ASources do
    begin
      if mSource.Handles(mRoot) then
      begin
        mSource.Collect(mRoot, mHold);
        Break;
      end;
    end;
  end;
  Result := mCollector.Snapshot;
end;

class function TAtlasTraceMonitor.Compare(const ABefore, AAfter: TAtlasTraceSnapshot; AStep: Integer):
  TArray<TAtlasTraceChange>;
var
  mOld, mNew: Integer;
  mOrder: Integer;
  mChange: TAtlasTraceChange;
begin
  Result := nil;
  mOld := 0;
  mNew := 0;
  while (mOld < Length(ABefore.Entries)) or (mNew < Length(AAfter.Entries)) do
  begin
    mChange := Default(TAtlasTraceChange);
    mChange.Step := AStep;
    if mOld >= Length(ABefore.Entries) then
    begin
      mOrder := 1;
    end
    else if mNew >= Length(AAfter.Entries) then
    begin
      mOrder := -1;
    end
    else
    begin
      mOrder := CompareStr(AnsiLowerCase(ABefore.Entries[mOld].Path), AnsiLowerCase(AAfter.Entries[mNew].Path));
    end;
    if mOrder < 0 then
    begin
      mChange.Kind := TAtlasTraceChangeKind.Removed;
      mChange.Entry := ABefore.Entries[mOld];
      Result := Result + [mChange];
      Inc(mOld);
    end
    else if mOrder > 0 then
    begin
      mChange.Kind := TAtlasTraceChangeKind.Added;
      mChange.Entry := AAfter.Entries[mNew];
      Result := Result + [mChange];
      Inc(mNew);
    end
    else
    begin
      if ABefore.Entries[mOld].Stamp <> AAfter.Entries[mNew].Stamp then
      begin
        mChange.Kind := TAtlasTraceChangeKind.Changed;
        mChange.Entry := AAfter.Entries[mNew];
        Result := Result + [mChange];
      end;
      Inc(mOld);
      Inc(mNew);
    end;
  end;
end;

{ TAtlasTraceTargets }

class procedure TAtlasTraceTargets.Add(const AUnit: TDUnitXUnit; const AFileName: string; AFixtureIndex: Integer;
  var ASteps: TArray<TAtlasTraceStep>; var AGroups: TArray<TArray<string>>);
var
  mFixture: Integer;
  mStep: TAtlasTraceStep;
  mNames: TArray<string>;
  mKnown: TAtlasTraceStep;
begin
  if AFixtureIndex < 0 then
  begin
    for mFixture := 0 to High(AUnit.Fixtures) do
    begin
      Add(AUnit, AFileName, mFixture, ASteps, AGroups);
    end;
    Exit;
  end;
  if AFixtureIndex > High(AUnit.Fixtures) then
  begin
    Exit;
  end;
  mStep.Caption := AUnit.UnitName + '.' + AUnit.Fixtures[AFixtureIndex].Name;
  mStep.FileName := AFileName;
  mStep.Line := AUnit.Fixtures[AFixtureIndex].Line;
  mNames := TDUnitXCommandLine.RunNames(AUnit, AFixtureIndex, -1, -1);
  if Length(mNames) = 0 then
  begin
    Exit;
  end;
  for mKnown in ASteps do
  begin
    if SameText(mKnown.Caption, mStep.Caption) then
    begin
      Exit;
    end;
  end;
  ASteps := ASteps + [mStep];
  AGroups := AGroups + [mNames];
end;

{ TAtlasTraceReports }

/// <summary>Zeile für AChange: Text nach Art und Quelle des Eintrags.</summary>
function RowOf(const AChange: TAtlasTraceChange; const ATexts: TAtlasTraceTexts): string;
begin
  case AChange.Kind of
    TAtlasTraceChangeKind.Added:
      if AChange.Entry.Kind = TAtlasTraceKind.Registry then
      begin
        Result := Format(ATexts.AddedKey, [AChange.Entry.Path]);
      end
      else
      begin
        Result := Format(ATexts.AddedFile, [AChange.Entry.Path]);
      end;
    TAtlasTraceChangeKind.Changed:
      Result := Format(ATexts.Changed, [AChange.Entry.Path]);
  else
    Result := Format(ATexts.Removed, [AChange.Entry.Path]);
  end;
end;

class function TAtlasTraceReports.ViewOf(const AChanges: TArray<TAtlasTraceChange>;
  const ASteps: TArray<TAtlasTraceStep>; ATruncated: Boolean; AEntries: Integer;
  const ATexts: TAtlasTraceTexts): TAtlasTraceView;
var
  mOrdered: TArray<TAtlasTraceChange>;
  mChange: TAtlasTraceChange;
  mRow: TAtlasTraceRow;
begin
  Result := Default(TAtlasTraceView);
  if Length(ASteps) > 0 then
  begin
    Result.Title := Format(ATexts.TitleSteps, [Length(ASteps)]);
  end
  else
  begin
    Result.Title := ATexts.TitleRun;
  end;
  mOrdered := Copy(AChanges);
  TArray.Sort<TAtlasTraceChange>(mOrdered, TComparer<TAtlasTraceChange>.Construct(
    function(const ALeft, ARight: TAtlasTraceChange): Integer
    begin
      Result := ALeft.Step - ARight.Step;
      if Result = 0 then
      begin
        Result := CompareStr(AnsiLowerCase(ALeft.Entry.Path), AnsiLowerCase(ARight.Entry.Path));
      end;
    end));
  for mChange in mOrdered do
  begin
    mRow := Default(TAtlasTraceRow);
    mRow.Line := -1;
    mRow.Fixture := ATexts.Run;
    if (mChange.Step >= 0) and (mChange.Step < Length(ASteps)) then
    begin
      mRow.Fixture := ASteps[mChange.Step].Caption;
      mRow.FileName := ASteps[mChange.Step].FileName;
      mRow.Line := ASteps[mChange.Step].Line;
    end;
    mRow.Text := RowOf(mChange, ATexts);
    mRow.Removable := mChange.Kind = TAtlasTraceChangeKind.Added;
    Result.Rows := Result.Rows + [mRow];
  end;
  if Length(Result.Rows) = 0 then
  begin
    Result.Notes := Result.Notes + [ATexts.NoTraces];
  end;
  if ATruncated then
  begin
    Result.Notes := Result.Notes + [Format(ATexts.NoteTruncated, [AEntries])];
  end;
end;

class function TAtlasTraceReports.Removable(const AChanges: TArray<TAtlasTraceChange>): TArray<TAtlasTraceEntry>;
var
  mChange: TAtlasTraceChange;
begin
  Result := nil;
  for mChange in AChanges do
  begin
    if mChange.Kind = TAtlasTraceChangeKind.Added then
    begin
      Result := Result + [mChange.Entry];
    end;
  end;
  TArray.Sort<TAtlasTraceEntry>(Result, TComparer<TAtlasTraceEntry>.Construct(
    function(const ALeft, ARight: TAtlasTraceEntry): Integer
    begin
      Result := Length(ARight.Path) - Length(ALeft.Path);
      if Result = 0 then
      begin
        Result := CompareStr(AnsiLowerCase(ALeft.Path), AnsiLowerCase(ARight.Path));
      end;
    end));
end;

class function TAtlasTraceReports.Remove(const AChanges: TArray<TAtlasTraceChange>;
  const ASources: TArray<IAtlasTraceSource>): TAtlasTraceRemoval;
var
  mEntry: TAtlasTraceEntry;
  mSource: IAtlasTraceSource;
  mDone: Boolean;
begin
  Result := Default(TAtlasTraceRemoval);
  for mEntry in Removable(AChanges) do
  begin
    mDone := False;
    for mSource in ASources do
    begin
      if not mDone and mSource.Handles(mEntry.Path) then
      begin
        mDone := mSource.Remove(mEntry);
      end;
    end;
    if mDone then
    begin
      Result.Removed := Result.Removed + [mEntry];
    end
    else
    begin
      Result.Failed := Result.Failed + [mEntry];
    end;
  end;
end;

class function TAtlasTraceReports.Without(const AChanges: TArray<TAtlasTraceChange>;
  const ARemoved: TArray<TAtlasTraceEntry>): TArray<TAtlasTraceChange>;
var
  mChange: TAtlasTraceChange;
  mEntry: TAtlasTraceEntry;
  mGone: Boolean;
begin
  Result := nil;
  for mChange in AChanges do
  begin
    mGone := False;
    for mEntry in ARemoved do
    begin
      mGone := mGone or ((mChange.Kind = TAtlasTraceChangeKind.Added) and SameText(mEntry.Path, mChange.Entry.Path));
    end;
    if not mGone then
    begin
      Result := Result + [mChange];
    end;
  end;
end;

end.
