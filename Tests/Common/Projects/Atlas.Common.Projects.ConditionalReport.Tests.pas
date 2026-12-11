unit Atlas.Common.Projects.ConditionalReport.Tests;

// Bericht „Bedingte Symbole“ (#572): Auswahl der Symbole, Markdown und JSON.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TConditionalReportTests = class
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure SelectsOnlyFindingsByDefault;
    [Test]
    procedure AllAndSymbolWidenTheSelection;
    [Test]
    procedure MarkdownNamesFindingsAndSources;
    [Test]
    procedure MarkdownLimitsRows;
    [Test]
    procedure MarkdownSaysWhenASymbolIsMissing;
    [Test]
    procedure MarkdownWarnsAboutUnreadableIncludes;
    [Test]
    procedure JsonHasPlacesFromOne;
    [Test]
    procedure JsonNamesStatusAndColumns;
    [Test]
    procedure StatusNamesAreStable;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  System.JSON,
  Atlas.Common.Projects.ConditionalOverview,
  Atlas.Common.Projects.ConditionalReport,
  Atlas.Common.Projects.ConditionalSymbols,
  Atlas.Tests.ConditionalProject;

function Overview(const AHidden: string = ''): TConditionalOverview;
begin
  Result := TConditionalCollector.Collect(cProjectFile, nil, TConditionalProject.Exists(AHidden),
    TConditionalProject.Reader(AHidden));
end;

function Options(const ASymbol: string = ''; AAll: Boolean = False; ALimit: Integer = 0): TConditionalReportOptions;
begin
  Result := Default(TConditionalReportOptions);
  Result.Symbol := ASymbol;
  Result.All := AAll;
  Result.Limit := ALimit;
end;

function NamesOf(const AEntries: TArray<TConditionalEntry>): string;
var
  mEntry: TConditionalEntry;
begin
  Result := '';
  for mEntry in AEntries do
  begin
    Result := Result + ' ' + mEntry.Name;
  end;
  Result := Result + ' ';
end;

function SymbolJson(const AJson: TJSONObject; const AName: string): TJSONObject;
var
  mSymbols: TJSONArray;
  mIndex: Integer;
begin
  mSymbols := AJson.GetValue<TJSONArray>('symbols');
  for mIndex := 0 to mSymbols.Count - 1 do
  begin
    if (mSymbols.Items[mIndex] as TJSONObject).GetValue<string>('name') = AName then
    begin
      Exit(mSymbols.Items[mIndex] as TJSONObject);
    end;
  end;
  Result := nil;
  Assert.Fail('Symbol fehlt im JSON: ' + AName);
end;

{ TConditionalReportTests }

procedure TConditionalReportTests.Setup;
begin
  TProjectConditionals.Forget;
end;

procedure TConditionalReportTests.TearDown;
begin
  TProjectConditionals.Forget;
end;

procedure TConditionalReportTests.SelectsOnlyFindingsByDefault;
var
  mOverview: TConditionalOverview;
begin
  mOverview := Overview;
  Assert.AreEqual(' APP DEBGU FLAG_B NIE_GEFRAGT ', NamesOf(TConditionalReports.Selected(mOverview, Options)));
  Assert.AreEqual(4, TConditionalReports.IssueCount(mOverview));
end;

procedure TConditionalReportTests.AllAndSymbolWidenTheSelection;
var
  mOverview: TConditionalOverview;
begin
  mOverview := Overview;
  Assert.IsTrue(Pos(' MSWINDOWS ', NamesOf(TConditionalReports.Selected(mOverview, Options('', True)))) > 0);
  Assert.AreEqual(' DEBUG ', NamesOf(TConditionalReports.Selected(mOverview, Options('debug'))),
    'ein genanntes Symbol auch ohne Befund');
  Assert.AreEqual(' ', NamesOf(TConditionalReports.Selected(mOverview, Options('GIBTS_NICHT', True))));
end;

procedure TConditionalReportTests.MarkdownNamesFindingsAndSources;
var
  mText: string;
begin
  mText := TConditionalReports.Markdown(Overview, Options);
  Assert.IsTrue(mText.StartsWith('# Bedingte Symbole: 4 Auffälligkeiten in 2 Dateien (App.dproj)'), mText);
  Assert.IsTrue(mText.Contains('| `DEBGU` | unbekannt | 1 | – |'), mText);
  Assert.IsTrue(mText.Contains('| `FLAG_B` | unbekannt | 1 | – |'), mText);
  Assert.IsTrue(mText.Contains('| `APP` | nie abgefragt | 0 | Projektoptionen: alle Konfigurationen |'), mText);
  Assert.IsTrue(mText.Contains('| `NIE_GEFRAGT` | nie abgefragt | 0 | {$DEFINE} in Main.pas:17 |'), mText);
  Assert.IsFalse(mText.Contains('`MSWINDOWS`'), 'Symbole ohne Befund nur mit all');
  mText := TConditionalReports.Markdown(Overview, Options('', True));
  Assert.IsTrue(mText.Contains('| `PRODUKTION` | in Ordnung | 1 | Projektoptionen: Release, Win32 |'), mText);
  Assert.IsTrue(mText.Contains('| `MSWINDOWS` | in Ordnung | 1 | Compiler |'), mText);
end;

procedure TConditionalReportTests.MarkdownLimitsRows;
var
  mText: string;
begin
  mText := TConditionalReports.Markdown(Overview, Options('', False, 2));
  Assert.IsTrue(mText.Contains('| `APP` |'), mText);
  Assert.IsTrue(mText.Contains('| `DEBGU` |'), mText);
  Assert.IsFalse(mText.Contains('| `FLAG_B` |'), mText);
  Assert.IsTrue(mText.Contains('… 2 weitere'), mText);
  Assert.IsTrue(TConditionalReports.Markdown(Overview, Options('', False, -1)).Contains('| `NIE_GEFRAGT` |'), 'alle');
end;

procedure TConditionalReportTests.MarkdownSaysWhenASymbolIsMissing;
var
  mText: string;
begin
  mText := TConditionalReports.Markdown(Overview, Options('gibts_nicht'));
  Assert.IsTrue(mText.Contains('Das Symbol GIBTS_NICHT kommt im Projekt nicht vor.'), mText);
  Assert.IsFalse(mText.Contains('| Symbol |'), 'keine Tabelle ohne Zeilen');
end;

procedure TConditionalReportTests.MarkdownWarnsAboutUnreadableIncludes;
begin
  Assert.IsTrue(TConditionalReports.Markdown(Overview('Flags.inc'), Options).Contains('Unsicher:'));
  Assert.IsFalse(TConditionalReports.Markdown(Overview, Options).Contains('Unsicher:'));
end;

procedure TConditionalReportTests.JsonHasPlacesFromOne;
var
  mJson, mSymbol, mPlace: TJSONObject;
begin
  mJson := TConditionalReports.JsonObject(Overview, Options('', True));
  try
    mSymbol := SymbolJson(mJson, 'DEBGU');
    Assert.AreEqual(1, mSymbol.GetValue<Integer>('queries'));
    Assert.AreEqual(1, mSymbol.GetValue<Integer>('unknownQueries'));
    mPlace := mSymbol.GetValue<TJSONArray>('queryPlaces').Items[0] as TJSONObject;
    Assert.AreEqual(9, mPlace.GetValue<Integer>('line'), 'ab 1 gezählt');
    Assert.AreEqual(9, mPlace.GetValue<Integer>('column'), 'hinter {$IFDEF ');
    Assert.IsTrue(mPlace.GetValue<string>('file').EndsWith('Main.pas'));
    mPlace := SymbolJson(mJson, 'NIE_GEFRAGT').GetValue<TJSONArray>('definitionPlaces').Items[0] as TJSONObject;
    Assert.AreEqual(17, mPlace.GetValue<Integer>('line'));
  finally
    mJson.Free;
  end;
end;

procedure TConditionalReportTests.JsonNamesStatusAndColumns;
var
  mJson: TJSONObject;
begin
  mJson := TConditionalReports.JsonObject(Overview, Options('', True));
  try
    Assert.AreEqual(1, mJson.GetValue<Integer>('format'));
    Assert.AreEqual(cProjectFile, mJson.GetValue<string>('project'));
    Assert.AreEqual(2, mJson.GetValue<Integer>('files'));
    Assert.AreEqual(4, mJson.GetValue<Integer>('issueCount'));
    Assert.IsFalse(mJson.GetValue<Boolean>('uncertain'));
    Assert.AreEqual(3, mJson.GetValue<TJSONArray>('columns').Count);
    Assert.AreEqual('unknown', SymbolJson(mJson, 'DEBGU').GetValue<string>('status'));
    Assert.AreEqual('unused', SymbolJson(mJson, 'APP').GetValue<string>('status'));
    Assert.AreEqual('ok', SymbolJson(mJson, 'DEBUG').GetValue<string>('status'));
    Assert.IsTrue(SymbolJson(mJson, 'MSWINDOWS').GetValue<Boolean>('compiler'));
    Assert.AreEqual('Release, Win32',
      SymbolJson(mJson, 'PRODUKTION').GetValue<TJSONArray>('projectColumns').Items[0].Value);
  finally
    mJson.Free;
  end;
  Assert.IsTrue(TConditionalReports.Json(Overview, Options).StartsWith('{"format":1,'));
end;

procedure TConditionalReportTests.StatusNamesAreStable;
begin
  Assert.AreEqual('ok', TConditionalReports.StatusName(TConditionalStatus.Ok));
  Assert.AreEqual('unknown', TConditionalReports.StatusName(TConditionalStatus.Unknown));
  Assert.AreEqual('unused', TConditionalReports.StatusName(TConditionalStatus.Unused));
  Assert.AreEqual('unbekannt', TConditionalReports.StatusText(TConditionalStatus.Unknown));
end;

end.
