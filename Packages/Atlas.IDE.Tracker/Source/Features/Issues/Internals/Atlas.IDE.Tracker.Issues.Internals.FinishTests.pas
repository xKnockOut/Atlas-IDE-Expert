/// <summary>Betroffene Tests der Prüfung beim Beenden: letzte Ergebnisse zählen und die Tests ausführen.</summary>
/// <remarks>
/// Prüfung beim Beenden eines Issues (#2053), ohne VCL und Open Tools API. Welche Tests betroffen sind, sagt der
/// Server (atlas/affectedTests), ihre letzten Ergebnisse die Testliste (IAtlasTestCatalog):
/// - Ein bestandener Test zählt nur als grün, wenn sein Testprogramm die letzte Änderung der betroffenen Dateien
///   enthält (auch Formulare und Projektdateien).
/// - Sind alle Tests nötig, zählen alle Tests der offenen Testprojekte. Ihre Units liest die Testliste im Hintergrund;
///   bis dahin läuft das Zählen noch.
/// - Ausgeführt werden genau die gezählten Tests, nicht die eines anderen Vergleichs.
/// Hauptthread.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.FinishTests;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Lsp.Contract,
  Atlas.IDE.Base.Foundation.Tests,
  Atlas.IDE.Tracker.Issues.Internals.FinishCheck;

type
  /// <summary>Quellen der betroffenen Tests.</summary>
  TAtlasFinishTestsHooks = record
    /// <summary>Testliste des Moduls Tests; liefert nil ohne das Modul, darf fehlen.</summary>
    Catalog: TFunc<IAtlasTestCatalog>;
    /// <summary>Letzte Änderung einer Datei auf der Platte (UTC); 0, wenn es sie nicht gibt. Darf fehlen.</summary>
    SavedUtc: TFunc<string, TDateTime>;
    /// <summary>Testliste; nil ohne.</summary>
    function Tests: IAtlasTestCatalog;
    /// <summary>Jüngste Änderung der Dateien AFiles (UTC); 0 ohne.</summary>
    function NewestUtc(const AFiles: TArray<string>): TDateTime;
  end;

  /// <summary>Betroffene Tests eines Vergleichs.</summary>
  TAtlasFinishAffected = class
  public const
    /// <summary>Millisekunden zwischen zwei Fragen an die Testliste, die noch im Hintergrund liest.</summary>
    cReadMs = 100;
  private
    FHooks: TAtlasFinishTestsHooks;
    /// <summary>Antwort des Servers, gültig mit FKnown.</summary>
    FTests: TAtlasAffectedTests;
    FKnown: Boolean;
    FReading: Boolean;
    /// <summary>Letzte Ergebnisse der Methoden AMethods aus ACatalog gezählt, AUnits sind ihre Testunits.</summary>
    function CountOf(const ACatalog: IAtlasTestCatalog; const AMethods, AUnits: TArray<string>): TAtlasFinishTests;
    /// <summary>Testunit der betroffenen Methode AMethod; '' ohne.</summary>
    function UnitFileOf(const AMethod: string): string;
    /// <summary>Testunit, deren Testprojekt als nächstes laufen soll: die des ersten Tests ohne Ergebnis vom
    /// aktuellen Code, sonst des ersten roten, sonst des ersten. Nur mit betroffenen Tests.</summary>
    function NextFile(const ACatalog: IAtlasTestCatalog): string;
  public
    /// <summary>Betroffene Tests mit den Quellen AHooks; was betroffen ist, sagt Take.</summary>
    constructor Create(const AHooks: TAtlasFinishTestsHooks);
    /// <summary>Betroffene Tests aus der Antwort AJson übernehmen.</summary>
    procedure Take(const AJson: string);
    /// <summary>Letzte Ergebnisse von jetzt; „nicht geprüft“ ohne Antwort oder Testliste. Running, solange die
    /// Testliste noch liest (Reading): nach cReadMs wieder fragen.</summary>
    function Count: TAtlasFinishTests;
    /// <summary>Die gezählten Tests ausführen, bei mehreren Testprojekten die des ersten, in dem etwas fehlt. False
    /// mit Grund; ohne Testliste oder betroffene Tests ist er leer.</summary>
    function Run(out AReason: string): Boolean;
    /// <summary>Hat der Server geantwortet?</summary>
    property Known: Boolean read FKnown;
    /// <summary>Las die Testliste beim letzten Count noch?</summary>
    property Reading: Boolean read FReading;
  end;

implementation

uses
  Atlas.IDE.Tracker.Issues.Internals.FinishRequests;

{ TAtlasFinishTestsHooks }

function TAtlasFinishTestsHooks.Tests: IAtlasTestCatalog;
begin
  Result := nil;
  if Assigned(Catalog) then
  begin
    Result := Catalog();
  end;
end;

function TAtlasFinishTestsHooks.NewestUtc(const AFiles: TArray<string>): TDateTime;
var
  mFileName: string;
  mSaved: TDateTime;
begin
  Result := 0;
  if not Assigned(SavedUtc) then
  begin
    Exit;
  end;
  for mFileName in AFiles do
  begin
    mSaved := SavedUtc(mFileName);
    if mSaved > Result then
    begin
      Result := mSaved;
    end;
  end;
end;

{ TAtlasFinishAffected }

constructor TAtlasFinishAffected.Create(const AHooks: TAtlasFinishTestsHooks);
begin
  inherited Create;
  FHooks := AHooks;
end;

procedure TAtlasFinishAffected.Take(const AJson: string);
begin
  FKnown := TAtlasFinishRequests.ReadAffected(AJson, FTests);
end;

function TAtlasFinishAffected.CountOf(const ACatalog: IAtlasTestCatalog;
  const AMethods, AUnits: TArray<string>): TAtlasFinishTests;
begin
  Result := TAtlasFinishRequests.Count(ACatalog.StatesOf(AMethods), ACatalog.BuiltSince(AMethods,
    FHooks.NewestUtc(FTests.Files)), AUnits);
end;

function TAtlasFinishAffected.UnitFileOf(const AMethod: string): string;
var
  mTest: TAtlasAffectedTest;
begin
  Result := '';
  for mTest in FTests.Tests do
  begin
    // Der Name kann für die ganze Fixture stehen.
    if (Result = '') and (AMethod + '.').StartsWith(mTest.Name + '.', True) then
    begin
      Result := mTest.FileName;
    end;
  end;
end;

function TAtlasFinishAffected.NextFile(const ACatalog: IAtlasTestCatalog): string;
var
  mMethods: TArray<string>;
  mStates: TArray<TAtlasNamedTestState>;
  mCurrent: TArray<Boolean>;
  mIndex, mNext, mFailed: Integer;
begin
  mMethods := ACatalog.MethodsOf(TAtlasFinishRequests.NamesOf(FTests));
  mStates := ACatalog.StatesOf(mMethods);
  mCurrent := ACatalog.BuiltSince(mMethods, FHooks.NewestUtc(FTests.Files));
  mNext := -1;
  mFailed := -1;
  for mIndex := High(mMethods) downto 0 do
  begin
    if not mCurrent[mIndex] then
    begin
      mNext := mIndex;
    end;
    if mStates[mIndex] = TAtlasNamedTestState.Failed then
    begin
      mFailed := mIndex;
    end;
  end;
  if mNext < 0 then
  begin
    mNext := mFailed;
  end;
  Result := FTests.Tests[0].FileName;
  if mNext >= 0 then
  begin
    Result := UnitFileOf(mMethods[mNext]);
  end;
end;

function TAtlasFinishAffected.Count: TAtlasFinishTests;
var
  mCatalog: IAtlasTestCatalog;
  mAll: TArray<string>;
  mNone: Boolean;
begin
  // Scheitert das Zählen, fragt niemand endlos weiter.
  FReading := False;
  mCatalog := FHooks.Tests;
  mNone := FKnown and not FTests.All and (FTests.Tests = nil);
  Result := TAtlasFinishTests.Unchecked;
  if mNone then
  begin
    Result := TAtlasFinishTests.Create(0, 0, 0, nil);
  end
  else if not FKnown or (mCatalog = nil) then
  begin
    Exit;
  end
  else if FTests.All then
  begin
    FReading := not mCatalog.TryAllMethods(mAll);
    if FReading then
    begin
      Exit(TAtlasFinishTests.Pending(TAtlasFinishProgress.Running));
    end;
    Result := CountOf(mCatalog, mAll, nil);
    Result.All := True;
    // Mehr als alle Tests gibt es nicht, auch für Quellen außerhalb der Projekte.
    Exit;
  end
  else
  begin
    // Der Server fasst eine fast ganz betroffene Fixture zu ihrem Namen zusammen; gezählt werden ihre Methoden.
    Result := CountOf(mCatalog, mCatalog.MethodsOf(TAtlasFinishRequests.NamesOf(FTests)),
      TAtlasFinishRequests.UnitsOf(FTests));
  end;
  Result.Outside := FTests.Outside;
end;

function TAtlasFinishAffected.Run(out AReason: string): Boolean;
var
  mCatalog: IAtlasTestCatalog;
begin
  AReason := '';
  mCatalog := FHooks.Tests;
  Result := FKnown and (FTests.All or (FTests.Tests <> nil)) and (mCatalog <> nil);
  if not Result then
  begin
    Exit;
  end;
  if FTests.All then
  begin
    Result := mCatalog.RunTests('', nil, AReason);
  end
  else
  begin
    // Ein Lauf gilt einem Testprojekt; die Datei sagt, welchem. Namen anderer Testprojekte übergeht das Testprogramm.
    Result := mCatalog.RunTests(NextFile(mCatalog), FTests.Run, AReason);
  end;
end;

end.
