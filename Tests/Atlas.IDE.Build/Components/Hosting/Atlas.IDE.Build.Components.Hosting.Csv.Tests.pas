unit Atlas.IDE.Build.Components.Hosting.Csv.Tests;

// CSV-Export des Fensters „Atlas Components“ (#3886, Atlas.IDE.Build.Components.Hosting.Csv): Kopfzeile und Spalten,
// Spalten nur bei vorhandenen Angaben, Maskierung, Trennzeichen, leere Felder, Umlaute, CRLF, BOM und Dateiname.

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Localization.Strings;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasComponentsCsvTests = class
  private
    FSavedLanguage: TAtlasLanguage;
  public
    [Setup]
    procedure SetUp;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure HeaderAndRowsWithBaseColumns;
    [Test]
    procedure OptionalColumnsOnlyWhenPresent;
    [Test]
    procedure KeepsOrderOfGivenRows;
    [Test]
    procedure QuotesSeparatorQuoteAndBreak;
    [Test]
    procedure UsesGivenSeparator;
    [Test]
    procedure KeepsUmlauts;
    [Test]
    procedure HeaderInGerman;
    [Test]
    procedure EmptyListHasHeaderOnly;
    [Test]
    procedure BytesAreUtf8WithBom;
    [Test]
    procedure FileNameFollowsProject;
    [Test]
    procedure SeparatorFromSettingOrSystem;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Text.Csv,
  Atlas.IDE.Build.Components.Contract,
  Atlas.IDE.Build.Components.Hosting.Csv;

const
  cBaseHeader = 'Origin;Name;Version;License;Supplier;Used by';

function Row(AOrigin: TAtlasComponentOrigin; const AName, AVersion, ALicense, ASupplier: string;
  AUsedBy: Integer): TAtlasComponentRow;
begin
  Result := Default(TAtlasComponentRow);
  Result.Origin := AOrigin;
  Result.Name := AName;
  Result.Version := AVersion;
  Result.License := ALicense;
  Result.Supplier := ASupplier;
  Result.UsedBy := AUsedBy;
end;

{ TAtlasComponentsCsvTests }

procedure TAtlasComponentsCsvTests.SetUp;
begin
  FSavedLanguage := TAtlasStrings.Language;
  TAtlasStrings.Language := TAtlasLanguage.English;
end;

procedure TAtlasComponentsCsvTests.TearDown;
begin
  TAtlasStrings.Language := FSavedLanguage;
end;

procedure TAtlasComponentsCsvTests.HeaderAndRowsWithBaseColumns;
var
  mRows: TAtlasComponentRows;
begin
  mRows := [Row(TAtlasComponentOrigin.Installation, 'Vcl', '13.0', 'Embarcadero', 'Embarcadero', 12),
    Row(TAtlasComponentOrigin.ThirdParty, 'Spring4D', '2.0', 'Apache-2.0', '', 0)];
  Assert.AreEqual(cBaseHeader + #13#10 +
    'Embarcadero;Vcl;13.0;Embarcadero;Embarcadero;12' + #13#10 +
    'Libraries;Spring4D;2.0;Apache-2.0;;' + #13#10, TAtlasComponentsCsv.Text(mRows, ';'));
end;

procedure TAtlasComponentsCsvTests.OptionalColumnsOnlyWhenPresent;
var
  mRows: TAtlasComponentRows;
begin
  mRows := [Row(TAtlasComponentOrigin.ThirdParty, 'Zeos', '', '', '', 3),
    Row(TAtlasComponentOrigin.RuntimeFile, 'midas.dll', '', '', '', 0)];
  mRows[0].Folder := 'C:\Lib\Zeos';
  mRows[0].MissingVersion := True;
  mRows[0].MissingLicense := True;
  mRows[1].FileName := 'C:\Windows\midas.dll';
  mRows[1].Purl := 'pkg:generic/midas';
  mRows[1].MissingLicense := True;
  Assert.AreEqual(cBaseHeader + ';Folder or file;Package URL;Missing details' + #13#10 +
    'Libraries;Zeos;;;;3;C:\Lib\Zeos;;Version, License' + #13#10 +
    'Runtime files;midas.dll;;;;;C:\Windows\midas.dll;pkg:generic/midas;License' + #13#10,
    TAtlasComponentsCsv.Text(mRows, ';'));
  // Ohne Angaben fallen die Spalten weg; ein Komma im Feld zwingt bei Komma als Trenner Anführungszeichen.
  mRows := [Row(TAtlasComponentOrigin.ThirdParty, 'Zeos', '8.0', 'LGPL-2.1', '', 0)];
  Assert.AreEqual('Origin,Name,Version,License,Supplier,Used by' + #13#10 + 'Libraries,Zeos,8.0,LGPL-2.1,,' +
    #13#10, TAtlasComponentsCsv.Text(mRows, ','));
end;

procedure TAtlasComponentsCsvTests.KeepsOrderOfGivenRows;
var
  mRows: TAtlasComponentRows;
begin
  mRows := [Row(TAtlasComponentOrigin.ThirdParty, 'Zeos', '8.0', 'LGPL-2.1', '', 0),
    Row(TAtlasComponentOrigin.Installation, 'Vcl', '13.0', 'Embarcadero', '', 0)];
  Assert.AreEqual(cBaseHeader + #13#10 + 'Libraries;Zeos;8.0;LGPL-2.1;;' + #13#10 +
    'Embarcadero;Vcl;13.0;Embarcadero;;' + #13#10, TAtlasComponentsCsv.Text(mRows, ';'),
    'die Reihenfolge der Liste, nicht neu sortiert');
end;

procedure TAtlasComponentsCsvTests.QuotesSeparatorQuoteAndBreak;
var
  mRows: TAtlasComponentRows;
begin
  mRows := [Row(TAtlasComponentOrigin.ThirdParty, 'Teil;Eins', '1.0', 'MIT', 'Firma "Groß" GmbH', 0),
    Row(TAtlasComponentOrigin.ThirdParty, 'Zwei', '2.0', 'MIT', 'Zeile1' + #13#10 + 'Zeile2', 0)];
  Assert.AreEqual(cBaseHeader + #13#10 +
    'Libraries;"Teil;Eins";1.0;MIT;"Firma ""Groß"" GmbH";' + #13#10 +
    'Libraries;Zwei;2.0;MIT;"Zeile1' + #13#10 + 'Zeile2";' + #13#10, TAtlasComponentsCsv.Text(mRows, ';'));
end;

procedure TAtlasComponentsCsvTests.UsesGivenSeparator;
var
  mRows: TAtlasComponentRows;
begin
  mRows := [Row(TAtlasComponentOrigin.ThirdParty, 'Teil;Eins', '1,5', 'MIT', '', 2)];
  Assert.AreEqual('Origin,Name,Version,License,Supplier,Used by' + #13#10 + 'Libraries,Teil;Eins,"1,5",MIT,,2' +
    #13#10, TAtlasComponentsCsv.Text(mRows, ','));
  Assert.AreEqual('Origin'#9'Name'#9'Version'#9'License'#9'Supplier'#9'Used by' + #13#10 +
    'Libraries'#9'Teil;Eins'#9'1,5'#9'MIT'#9#9'2' + #13#10, TAtlasComponentsCsv.Text(mRows, #9));
end;

procedure TAtlasComponentsCsvTests.KeepsUmlauts;
var
  mRows: TAtlasComponentRows;
begin
  mRows := [Row(TAtlasComponentOrigin.ProjectGroup, 'Größenprüfung', '1.0', 'Proprietär', 'Müller & Söhne', 1)];
  Assert.AreEqual(cBaseHeader + #13#10 + 'Project group;Größenprüfung;1.0;Proprietär;Müller & Söhne;1' + #13#10,
    TAtlasComponentsCsv.Text(mRows, ';'));
end;

procedure TAtlasComponentsCsvTests.HeaderInGerman;
var
  mRows: TAtlasComponentRows;
begin
  TAtlasStrings.Language := TAtlasLanguage.German;
  mRows := [Row(TAtlasComponentOrigin.ThirdParty, 'Zeos', '', '', '', 0)];
  mRows[0].Folder := 'C:\Lib\Zeos';
  mRows[0].MissingVersion := True;
  Assert.AreEqual('Herkunft;Name;Version;Lizenz;Lieferant;Genutzt von;Ordner bzw. Datei;Fehlende Angaben' +
    #13#10 + 'Bibliotheken;Zeos;;;;;C:\Lib\Zeos;Version' + #13#10, TAtlasComponentsCsv.Text(mRows, ';'));
end;

procedure TAtlasComponentsCsvTests.EmptyListHasHeaderOnly;
begin
  Assert.AreEqual(cBaseHeader + #13#10, TAtlasComponentsCsv.Text(nil, ';'));
end;

procedure TAtlasComponentsCsvTests.BytesAreUtf8WithBom;
var
  mBytes: TBytes;
begin
  mBytes := TAtlasComponentsCsv.Bytes('ä;b' + #13#10);
  // BOM, „ä“ in zwei Bytes, „;“, „b“, CR, LF.
  Assert.AreEqual(9, Integer(Length(mBytes)));
  Assert.AreEqual($EF, Integer(mBytes[0]));
  Assert.AreEqual($BB, Integer(mBytes[1]));
  Assert.AreEqual($BF, Integer(mBytes[2]));
  Assert.AreEqual($C3, Integer(mBytes[3]));
  Assert.AreEqual($A4, Integer(mBytes[4]));
  Assert.AreEqual(Ord(';'), Integer(mBytes[5]));
  Assert.AreEqual(Ord('b'), Integer(mBytes[6]));
  Assert.AreEqual(13, Integer(mBytes[7]));
  Assert.AreEqual(10, Integer(mBytes[8]));
end;

procedure TAtlasComponentsCsvTests.FileNameFollowsProject;
begin
  Assert.AreEqual('Kasse-komponenten.csv', TAtlasComponentsCsv.FileName('C:\Work\Kasse\Kasse.dproj'));
  Assert.AreEqual('Kasse-komponenten.csv', TAtlasComponentsCsv.FileName('C:/Work/Kasse/Kasse.dproj'));
  Assert.AreEqual('komponenten.csv', TAtlasComponentsCsv.FileName(''));
end;

procedure TAtlasComponentsCsvTests.SeparatorFromSettingOrSystem;
begin
  Assert.AreEqual(',', string(TAtlasComponentsCsv.Separator(',')));
  Assert.AreEqual(#9, string(TAtlasComponentsCsv.Separator('\t')));
  Assert.AreEqual(string(TTextCsv.Separator('', FormatSettings.ListSeparator)),
    string(TAtlasComponentsCsv.Separator('')), 'leer = Listentrennzeichen des Systems');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasComponentsCsvTests);

end.
