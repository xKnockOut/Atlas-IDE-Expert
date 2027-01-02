unit Atlas.Common.DocBrowser.Model.Tests;

// Tests des Doku-Modells (#2429): Baum mit Abdeckung, Seiten für Unit, Typ und Mitglied, Suche als JSON;
// Sichtbarkeit und Gerüst für „Doku anlegen“ (#2430).

interface

uses
  DUnitX.TestFramework,
  Atlas.Common.Index.Contract,
  Atlas.Common.DocBrowser.Model;

type
  [TestFixture]
  TDocBrowserModelTests = class
  private
    FIndex: ISymbolIndex;
    FBrowser: TDocBrowser;
    function Text(const AJson: TObject): string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Baum: Units mit Abdeckung, override zählt nicht.</summary>
    [Test]
    procedure TreeListsUnitsWithCoverage;
    /// <summary>Seite einer Unit: Doku der Unit (#4023), Typen und freie Routinen mit Kurzdoku.</summary>
    [Test]
    procedure UnitPageListsTypesAndRoutines;
    /// <summary>Seite eines Typs: Vorfahren, Nachfahren und Mitglieder.</summary>
    [Test]
    procedure TypePageShowsHierarchyAndMembers;
    /// <summary>Seite eines Mitglieds: inheritdoc aufgelöst samt Herkunft, Abschnitte als JSON.</summary>
    [Test]
    procedure MemberPageResolvesInheritDoc;
    /// <summary>Unbekannte Unit oder Symbol: nil.</summary>
    [Test]
    procedure UnknownGivesNil;
    /// <summary>Suche über Namen und Kurzdoku, höchstens ALimit Treffer.</summary>
    [Test]
    procedure SearchFindsNamesAndDocs;
    /// <summary>Listen und Seiten nennen die Sichtbarkeit.</summary>
    [Test]
    procedure ItemsCarryVisibility;
    /// <summary>Seite ohne eigene Doku: Gerüst nach "///" an der Deklaration; mit Doku keins.</summary>
    [Test]
    procedure UndocumentedPageHasSkeleton;
    /// <summary>Zeitmessung Baum über viele Units.</summary>
    [Test]
    [Category('Benchmark')]
    procedure TreeOfManyUnits;
    /// <summary>#4615: Fehlt noch eine Doku, zeigt der Anteil nicht 100.</summary>
    [Test]
    procedure PercentIsNotRoundedUpToComplete;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  System.Diagnostics,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Index.SymbolIndex,
  Atlas.Common.Index.Extractor;

const
  cBaseFile = 'C:\P\Basis.pas';
  cMainFile = 'C:\P\Kunden.pas';
  cBase = 'unit Basis;'#10'interface'#10'type'#10'  /// <summary>Basis aller Quellen.</summary>'#10 +
    '  TBasis = class'#10'  public'#10'    /// <summary>Lädt den Kunden ANummer.</summary>'#10 +
    '    /// <param name="ANummer">Kundennummer</param>'#10 +
    '    function Lade(ANummer: Integer): string; virtual;'#10'    procedure Leer;'#10'  end;'#10 +
    'implementation'#10'function TBasis.Lade(ANummer: Integer): string;'#10'begin'#10'  Result := '''';'#10 +
    'end;'#10'procedure TBasis.Leer;'#10'begin'#10'end;'#10'end.'#10;
  cMain = '/// <summary>Kundenverwaltung.</summary>'#10'unit Kunden;'#10'interface'#10'uses'#10'  Basis;'#10'type'#10'  TKunden = class(TBasis)'#10 +
    '  public'#10'    /// <inheritdoc/>'#10'    function Lade(ANummer: Integer): string; override;'#10'  end;'#10 +
    '/// <summary>Zählt die Kunden.</summary>'#10'function Zaehle: Integer;'#10'implementation'#10 +
    'function TKunden.Lade(ANummer: Integer): string;'#10'begin'#10'  Result := ''x'';'#10'end;'#10 +
    'function Zaehle: Integer;'#10'begin'#10'  Result := 0;'#10'end;'#10'end.'#10;

function ReadProbe(const AFileName: string; out AText: string): Boolean;
begin
  AText := '';
  if SameText(AFileName, cBaseFile) then
  begin
    AText := cBase;
  end
  else if SameText(AFileName, cMainFile) then
  begin
    AText := cMain;
  end;
  Result := AText <> '';
end;

function Input(const AIndex: ISymbolIndex): TDocBrowserInput;
begin
  Result := Default(TDocBrowserInput);
  Result.Index := AIndex;
  Result.Files := [cBaseFile, cMainFile];
  Result.Root := 'C:\P';
  Result.ReadText := ReadProbe;
  Result.BodyDocs := True;
end;

procedure TDocBrowserModelTests.Setup;
begin
  FIndex := TSymbolIndex.Create;
  FIndex.AddUnit(TIndexExtractor.ExtractText(cBase, cBaseFile, nil));
  FIndex.AddUnit(TIndexExtractor.ExtractText(cMain, cMainFile, nil));
  FBrowser := TDocBrowser.Create(Input(FIndex));
end;

procedure TDocBrowserModelTests.TearDown;
begin
  FreeAndNil(FBrowser);
  FIndex := nil;
end;

function TDocBrowserModelTests.Text(const AJson: TObject): string;
begin
  Result := '';
  if AJson <> nil then
  begin
    Result := (AJson as TJSONValue).ToJSON([]);
    AJson.Free;
  end;
end;

procedure TDocBrowserModelTests.TreeListsUnitsWithCoverage;
var
  mText: string;
begin
  mText := Text(FBrowser.Tree);
  // Je Unit zählt ihr Kopf mit (#4023): Basis ohne, Kunden mit ///-Block über unit.
  Assert.Contains(mText, '{"name":"Basis","file":"Basis.pas","total":3,"documented":1');
  Assert.Contains(mText, '{"name":"Kunden","file":"Kunden.pas","total":2,"documented":2');
  Assert.Contains(mText, '"total":5,"documented":3');
end;

procedure TDocBrowserModelTests.UnitPageListsTypesAndRoutines;
var
  mText: string;
begin
  mText := Text(FBrowser.UnitPage('kunden'));
  Assert.Contains(mText, '"kind":"unit","name":"Kunden"');
  Assert.Contains(mText, '"types":[{"name":"TKunden","kind":"class"');
  Assert.Contains(mText, '"routines":[{"name":"Zaehle","kind":"function"');
  Assert.Contains(mText, 'Zählt die Kunden.');
  // Doku der Unit aus dem ///-Block über unit (#4023); ohne Block keine.
  Assert.Contains(mText, 'Kundenverwaltung.');
  Assert.DoesNotContain(Text(FBrowser.UnitPage('basis')), '"doc"');
end;

procedure TDocBrowserModelTests.TypePageShowsHierarchyAndMembers;
var
  mText: string;
begin
  mText := Text(FBrowser.SymbolPage('Kunden', 'TKunden'));
  Assert.Contains(mText, '"kind":"class","name":"TKunden","unit":"Kunden"');
  Assert.Contains(mText, '"ancestors":[{"name":"TBasis","unit":"Basis"');
  Assert.Contains(mText, '"members":[{"name":"Lade","kind":"function"');
  mText := Text(FBrowser.SymbolPage('Basis', 'TBasis'));
  Assert.Contains(mText, '"descendants":[{"name":"TKunden","unit":"Kunden"');
  Assert.Contains(mText, 'Basis aller Quellen.');
end;

procedure TDocBrowserModelTests.MemberPageResolvesInheritDoc;
var
  mText: string;
begin
  mText := Text(FBrowser.SymbolPage('Kunden', 'TKunden.Lade'));
  Assert.Contains(mText, '"kind":"function","name":"Lade","container":"TKunden"');
  Assert.Contains(mText, 'Lädt den Kunden ANummer.');
  Assert.Contains(mText, '"kind":"param","name":"ANummer"');
  Assert.Contains(mText, '"inheritedFrom":"TBasis.Lade"');
  mText := Text(FBrowser.SymbolPage('Kunden', 'Zaehle'));
  Assert.Contains(mText, 'Zählt die Kunden.');
  Assert.IsFalse(Pos('inheritedFrom', mText) > 0, mText);
end;

procedure TDocBrowserModelTests.UnknownGivesNil;
begin
  Assert.IsNull(FBrowser.UnitPage('Gibtsnicht'));
  Assert.IsNull(FBrowser.SymbolPage('Kunden', 'TGibtsnicht'));
  Assert.IsNull(FBrowser.SymbolPage('Kunden', 'TKunden.Gibtsnicht'));
end;

procedure TDocBrowserModelTests.SearchFindsNamesAndDocs;
var
  mText: string;
begin
  mText := Text(FBrowser.Search('kunde', 10));
  Assert.Contains(mText, '{"name":"TKunden","container":"","unit":"Kunden","kind":"class","match":"name"');
  Assert.Contains(mText, '"name":"Zaehle","container":"","unit":"Kunden","kind":"function","match":"doc"');
  mText := Text(FBrowser.Search('kunde', 1));
  Assert.Contains(mText, '"more":true');
  Assert.AreEqual('{"results":[],"more":false}', Text(FBrowser.Search('  ', 10)));
end;

procedure TDocBrowserModelTests.ItemsCarryVisibility;
var
  mText: string;
begin
  mText := Text(FBrowser.SymbolPage('Basis', 'TBasis'));
  Assert.Contains(mText, '"name":"Leer","kind":"procedure","line":10,"signature":"procedure Leer"');
  Assert.Contains(mText, '"visibility":"public"');
end;

procedure TDocBrowserModelTests.UndocumentedPageHasSkeleton;
var
  mText: string;
begin
  mText := Text(FBrowser.SymbolPage('Basis', 'TBasis.Leer'));
  Assert.Contains(mText, '"skeleton":{"line":10,"lines":["    /// <summary></summary>"]}');
  mText := Text(FBrowser.SymbolPage('Basis', 'TBasis.Lade'));
  Assert.IsFalse(Pos('skeleton', mText) > 0, mText);
end;

procedure TDocBrowserModelTests.TreeOfManyUnits;
var
  mIndex: ISymbolIndex;
  mInput: TDocBrowserInput;
  mBrowser: TDocBrowser;
  mFiles: TArray<string>;
  mWatch: TStopwatch;
  mIndex2: Integer;
  mText: string;
begin
  mIndex := TSymbolIndex.Create;
  mFiles := nil;
  for mIndex2 := 1 to 300 do
  begin
    mIndex.AddUnit(TIndexExtractor.ExtractText(StringReplace(cBase, 'unit Basis;', Format('unit Basis%d;', [mIndex2]),
      []), Format('C:\P\Basis%d.pas', [mIndex2]), nil));
    mFiles := mFiles + [Format('C:\P\Basis%d.pas', [mIndex2])];
  end;
  mInput := Input(mIndex);
  mInput.Files := mFiles;
  mInput.ReadText :=
    function(const AFileName: string; out AText: string): Boolean
    begin
      AText := cBase;
      Result := True;
    end;
  mBrowser := TDocBrowser.Create(mInput);
  try
    mWatch := TStopwatch.StartNew;
    mText := Text(mBrowser.Tree);
    // Je Unit zwei Mitglieder und der Kopf ohne Doku (#4023).
    Assert.Contains(mText, '"total":900,"documented":300');
    Assert.IsTrue(mWatch.ElapsedMilliseconds < 5000, Format('%d ms', [mWatch.ElapsedMilliseconds]));
  finally
    mBrowser.Free;
  end;
  mFiles := nil;
end;

procedure TDocBrowserModelTests.PercentIsNotRoundedUpToComplete;
  procedure Expect(ADocumented, ATotal: Integer; AExpected: Double);
  var
    mPercent: TJSONNumber;
  begin
    mPercent := TDocBrowser.Percent(ADocumented, ATotal);
    try
      Assert.AreEqual(AExpected, mPercent.AsDouble, 0.0001);
    finally
      mPercent.Free;
    end;
  end;

begin
  Expect(2999, 3000, 99.9);
  Expect(3000, 3000, 100);
  Expect(1, 3, 33.3);
  Expect(0, 0, 100);
end;

initialization
  TDUnitX.RegisterTestFixture(TDocBrowserModelTests);

end.
