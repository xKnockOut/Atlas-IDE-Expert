unit Atlas.Common.Diagnostics.CrashAddress.Tests;

// Absturzadresse aus einer Delphi-Meldung zur Quelltextzeile (#3856): Meldung deutsch und englisch (Offset im Modul
// und absolute Adresse), reine Adresse und Modul+$Offset, Zuordnung mit Segment und Offset, Win64-Basis, Adresse
// außerhalb des Moduls, Art der Laufzeitprüfung (@BoundErr, @IntOver) und Map ohne Zeilennummern.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TCrashAddressTests = class
  public
    [Setup]
    procedure Setup;
    [Test]
    procedure ParsesGermanMessage;
    [Test]
    procedure ParsesAccessViolation;
    [Test]
    procedure ParsesPlainAddressAndOffset;
    /// <summary>„(offset …)“ ab Delphi 12 geht der absoluten Adresse vor: Windows kann das Modul verschieben.
    /// </summary>
    [Test]
    procedure MessageOffsetWinsOverAddress;
    /// <summary>Modulname mit Leerzeichen bleibt ganz, mit und ohne Anführungszeichen.</summary>
    [Test]
    procedure KeepsModuleNameWithSpaces;
    [Test]
    procedure RejectsOtherText;
    [Test]
    procedure DescribesRangeCheck;
    /// <summary>„Exception … in Modul X bei N“ nennt den Offset im Modul: Die Ladeadresse ändert nichts.</summary>
    [Test]
    procedure HeadOffsetIgnoresBase;
    /// <summary>Hinter dem Aufruf der Prüfung kann schon die nächste Zeile beginnen.</summary>
    [Test]
    procedure ReturnAddressBelongsToTheCall;
    [Test]
    procedure UsesGivenBaseForWin64;
    [Test]
    procedure ReportsAddressOutsideModule;
    [Test]
    procedure ReportsOffsetOutsideModule;
    [Test]
    procedure NamesOverflowCheck;
    [Test]
    procedure HintsAtDetailedMap;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Text.MapFile,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Diagnostics.CrashAddress;

const
  cNl = #13#10;

  cPublics =
    ' Start         Length     Name                   Class' + cNl +
    ' 0001:00401000 0000A000H .text                   CODE' + cNl + cNl +
    '  Address             Publics by Value' + cNl + cNl +
    ' 0001:00000000       System.TObject.Create' + cNl +
    ' 0001:00000050       System.@BoundErr' + cNl +
    ' 0001:00000100       Kunden.Liste.TKundenListe.Lade' + cNl +
    ' 0001:00000200       Main.TMainForm.FormCreate' + cNl + cNl;

  cLines =
    'Line numbers for Kunden.Liste(Kunden.Liste.pas) segment .text' + cNl + cNl +
    '    40 0001:00000100    42 0001:00000110    44 0001:00000130' + cNl + cNl;

function Describe(const AText: string; ABase: UInt64; const AMapText: string = cPublics + cLines): string;
var
  mMap: TMapFile;
  mQuery: TCrashAddressQuery;
begin
  Assert.IsTrue(TCrashAddresses.TryParse(AText, mQuery), AText);
  mMap := TMapFile.Create(AMapText);
  try
    Result := TCrashAddresses.Describe(mMap, mQuery, ABase);
  finally
    mMap.Free;
  end;
end;

{ TCrashAddressTests }

procedure TCrashAddressTests.Setup;
begin
  TAtlasLocale.Use(TTextLanguage.German);
end;

procedure TCrashAddressTests.ParsesGermanMessage;
var
  mQuery: TCrashAddressQuery;
begin
  Assert.IsTrue(TCrashAddresses.TryParse('Exception ERangeError in Modul Kunden.exe bei 00001115.' + cNl +
    'Fehler bei Bereichsprüfung.', mQuery));
  Assert.AreEqual<UInt64>($1115, mQuery.Address);
  Assert.IsTrue(mQuery.IsOffset);
  Assert.AreEqual('Kunden.exe', mQuery.Module);
  Assert.AreEqual('ERangeError', mQuery.ExceptionClass);
  Assert.IsTrue(mQuery.Check = TRuntimeCheck.Range);
end;

procedure TCrashAddressTests.ParsesAccessViolation;
var
  mQuery: TCrashAddressQuery;
begin
  Assert.IsTrue(TCrashAddresses.TryParse('Access violation at address 00401115 in module ''Kunden.exe''. ' +
    'Read of address 00000000.', mQuery));
  Assert.AreEqual<UInt64>($401115, mQuery.Address);
  Assert.IsFalse(mQuery.IsOffset);
  Assert.AreEqual('Kunden.exe', mQuery.Module);
  Assert.IsTrue(mQuery.Check = TRuntimeCheck.None);
end;

procedure TCrashAddressTests.ParsesPlainAddressAndOffset;
var
  mQuery: TCrashAddressQuery;
begin
  Assert.IsTrue(TCrashAddresses.TryParse(' $00401115 ', mQuery));
  Assert.AreEqual<UInt64>($401115, mQuery.Address);
  Assert.AreEqual('', mQuery.Module);
  Assert.IsTrue(TCrashAddresses.TryParse('Kunden.exe+$1115', mQuery));
  Assert.IsTrue(mQuery.IsOffset);
  Assert.AreEqual<UInt64>($1115, mQuery.Address);
  Assert.AreEqual('Kunden.exe', mQuery.Module);
end;

procedure TCrashAddressTests.MessageOffsetWinsOverAddress;
var
  mQuery: TCrashAddressQuery;
begin
  Assert.IsTrue(TCrashAddresses.TryParse('Access violation at address 00691115 in module ''Kunden.exe'' ' +
    '(offset 1115). Read of address 00000064', mQuery));
  Assert.IsTrue(mQuery.IsOffset);
  Assert.AreEqual<UInt64>($1115, mQuery.Address);
  Assert.AreEqual('Kunden.exe', mQuery.Module);
  Assert.IsTrue(TCrashAddresses.TryParse('Zugriffsverletzung bei Adresse 00691115 in Modul ''Kunden.exe'' ' +
    '(Offset 1115). Lesen von Adresse 00000064', mQuery));
  Assert.IsTrue(mQuery.IsOffset);
  Assert.AreEqual<UInt64>($1115, mQuery.Address);
  Assert.IsTrue(TCrashAddresses.TryParse('Access violation at address 00691115 in module ''Kunden.exe'' ' +
    '(offset 1115).' + cNl + 'Read of address 00000064', mQuery));
  Assert.IsTrue(mQuery.IsOffset, 'Zeilenumbruch hinter dem Offset');
end;

procedure TCrashAddressTests.KeepsModuleNameWithSpaces;
var
  mQuery: TCrashAddressQuery;
begin
  Assert.IsTrue(TCrashAddresses.TryParse('Zugriffsverletzung bei Adresse 00401115 in Modul ' +
    '''Mein Programm.exe''. Lesen von Adresse 00000000.', mQuery));
  Assert.AreEqual('Mein Programm.exe', mQuery.Module);
  Assert.AreEqual<UInt64>($401115, mQuery.Address);
  Assert.IsTrue(TCrashAddresses.TryParse('Exception ERangeError in Modul Mein Programm.exe bei 00001115.', mQuery));
  Assert.AreEqual('Mein Programm.exe', mQuery.Module);
  Assert.AreEqual<UInt64>($1115, mQuery.Address);
  Assert.IsTrue(mQuery.IsOffset);
  // Der Name endet mit dem Satz, auch wenn später noch „bei N“ folgt.
  Assert.IsTrue(TCrashAddresses.TryParse('Fehler bei Adresse 00401115 in Modul Kunden.exe. Gemeldet bei 0045B2B4.',
    mQuery));
  Assert.AreEqual('Kunden.exe', mQuery.Module);
  Assert.IsFalse(mQuery.IsOffset);
end;

procedure TCrashAddressTests.RejectsOtherText;
var
  mQuery: TCrashAddressQuery;
begin
  Assert.IsFalse(TCrashAddresses.TryParse('Hallo Welt', mQuery));
  Assert.IsFalse(TCrashAddresses.TryParse('', mQuery));
end;

procedure TCrashAddressTests.DescribesRangeCheck;
var
  mText: string;
begin
  mText := Describe('Exception ERangeError in Modul Kunden.exe bei 00001115.', 0);
  Assert.IsTrue(mText.Contains('Segment 0001, Offset 00000115'), mText);
  Assert.IsTrue(mText.Contains('Kunden.Liste.TKundenListe.Lade'), mText);
  Assert.IsTrue(mText.Contains('Kunden.Liste.pas:42'), mText);
  Assert.IsTrue(mText.Contains('System.@BoundErr: Bereichsprüfung (R+)'), mText);
end;

procedure TCrashAddressTests.HeadOffsetIgnoresBase;
const
  cText = 'Exception EAccessViolation in module Kunden.bpl at 00001115. Access violation at address 50061115 in ' +
    'module ''Kunden.bpl''. Read of address 0C69B4C8.';
var
  mText: string;
begin
  mText := Describe(cText, 0);
  Assert.IsTrue(mText.Contains('Kunden.Liste.pas:42'), mText);
  Assert.AreEqual(mText, Describe(cText, $50060000));
end;

procedure TCrashAddressTests.ReturnAddressBelongsToTheCall;
var
  mText: string;
begin
  mText := Describe('Exception EIntOverflow in Modul Kunden.exe bei 00001110.', 0);
  Assert.IsTrue(mText.Contains('Kunden.Liste.pas:40'), mText);
  Assert.IsTrue(mText.Contains('Segment 0001, Offset 00000110'), mText);
  // Eine Zugriffsverletzung nennt den Befehl selbst.
  mText := Describe('Exception EAccessViolation in Modul Kunden.exe bei 00001110.', 0);
  Assert.IsTrue(mText.Contains('Kunden.Liste.pas:42'), mText);
end;

procedure TCrashAddressTests.UsesGivenBaseForWin64;
var
  mText: string;
begin
  mText := Describe('0000000140001131', $140000000);
  Assert.IsTrue(mText.Contains('Kunden.Liste.pas:44'), mText);
  Assert.IsFalse(mText.Contains('@BoundErr'), mText);
end;

procedure TCrashAddressTests.ReportsAddressOutsideModule;
var
  mText: string;
begin
  mText := Describe('00123456', 0);
  Assert.IsTrue(mText.Contains('Adresse 00123456 liegt außerhalb des Moduls'), mText);
  Assert.IsTrue(mText.Contains('reicht bis 0040B000'), mText);
  Assert.IsTrue(mText.Contains('Ladeadresse'), mText);
  mText := Describe('0040C000', 0);
  Assert.IsTrue(mText.Contains('außerhalb'), mText);
end;

procedure TCrashAddressTests.ReportsOffsetOutsideModule;
var
  mText: string;
begin
  mText := Describe('Exception EAccessViolation in Modul Kunden.exe bei 0000C000.', 0);
  Assert.IsTrue(mText.Contains('Offset 0000C000 liegt außerhalb des Moduls Kunden.exe'), mText);
  Assert.IsTrue(mText.Contains('reicht bis 0000B000, beginnt bei 00001000'), mText);
  Assert.IsFalse(mText.Contains('Ladeadresse'), mText);
end;

procedure TCrashAddressTests.NamesOverflowCheck;
var
  mText: string;
begin
  mText := Describe('Exception EIntOverflow in module Kunden.exe at 00001115.', 0);
  Assert.IsTrue(mText.Contains('System.@IntOver: Überlaufprüfung (Q+)'), mText);
end;

procedure TCrashAddressTests.HintsAtDetailedMap;
var
  mText: string;
begin
  mText := Describe('00401115', 0, cPublics);
  Assert.IsTrue(mText.Contains('Kunden.Liste.TKundenListe.Lade'), mText);
  Assert.IsTrue(mText.Contains('DCC_MapFile=3'), mText);
end;

initialization
  TDUnitX.RegisterTestFixture(TCrashAddressTests);

end.
