unit Core.Linter.ResolveAddress.Tests;

// Tests von --resolve-address (#3856): Meldung über eine Map-Datei zur Zeile, Basis aus --base, Exit-Codes bei
// fehlender Map, ungültiger Basis und Text ohne Adresse, Befehl auf der Befehlszeile.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TLinterResolveAddressTests = class
  private
    FFolder: string;
    FMap: string;
    FOutput: string;
    function Run(const AArgs: TArray<string>): Integer;
    function OutputText: string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Meldung mit ERangeError: Zeile und Bereichsprüfung in der Ausgabe.</summary>
    [Test]
    procedure ResolvesMessageToLine;
    /// <summary>--base für Win64 bzw. BPLs mit anderer Ladeadresse.</summary>
    [Test]
    procedure UsesGivenBase;
    /// <summary>Ohne Map, mit fehlender Map, ungültiger Basis, ohne Adresse: Exit-Code 3.</summary>
    [Test]
    procedure BadInputGivesFailure;
    /// <summary>Befehl resolve-address mit --map und --base ohne Warnung.</summary>
    [Test]
    procedure CommandLineKnowsResolveAddress;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Atlas.Common.Findings.Output,
  Atlas.Common.Localization.Texts,
  Core.CommandLine,
  Core.Linter.ResolveAddress;

const
  cNl = #13#10;
  cMap =
    ' Start         Length     Name                   Class' + cNl +
    ' 0001:00401000 0000A000H .text                   CODE' + cNl + cNl +
    '  Address             Publics by Value' + cNl + cNl +
    ' 0001:00000100       Kunden.Liste.TKundenListe.Lade' + cNl + cNl +
    'Line numbers for Kunden.Liste(Kunden.Liste.pas) segment .text' + cNl + cNl +
    '    40 0001:00000100    42 0001:00000110    44 0001:00000130' + cNl + cNl;

procedure TLinterResolveAddressTests.Setup;
begin
  TAtlasLocale.Use(TTextLanguage.German);
  FFolder := TPath.Combine(TPath.GetTempPath, 'AtlasResolveAddress' + IntToStr(Random(1000000)));
  TDirectory.CreateDirectory(FFolder);
  FMap := TPath.Combine(FFolder, 'Kunden.map');
  FOutput := TPath.Combine(FFolder, 'antwort.txt');
  TFile.WriteAllText(FMap, cMap);
end;

procedure TLinterResolveAddressTests.TearDown;
begin
  if TDirectory.Exists(FFolder) then
  begin
    TDirectory.Delete(FFolder, True);
  end;
  FFolder := '';
  FMap := '';
  FOutput := '';
end;

function TLinterResolveAddressTests.Run(const AArgs: TArray<string>): Integer;
begin
  if TFile.Exists(FOutput) then
  begin
    TFile.Delete(FOutput);
  end;
  Result := TLinterResolveAddress.Run(TCommandLineOptions.Parse(AArgs + ['--output', FOutput]));
end;

function TLinterResolveAddressTests.OutputText: string;
begin
  Result := '';
  if TFile.Exists(FOutput) then
  begin
    Result := TFile.ReadAllText(FOutput, TEncoding.UTF8);
  end;
end;

procedure TLinterResolveAddressTests.ResolvesMessageToLine;
var
  mText: string;
begin
  Assert.AreEqual(Integer(TFindingsOutput.cExitClean), Run(['--resolve-address',
    'Exception ERangeError in Modul Kunden.exe bei 00401115.', '--map', FMap]));
  mText := OutputText;
  Assert.IsTrue(mText.Contains('Segment 0001, Offset 00000115'), mText);
  Assert.IsTrue(mText.Contains('Kunden.Liste.pas:42'), mText);
  Assert.IsTrue(mText.Contains('Bereichsprüfung (R+)'), mText);
end;

procedure TLinterResolveAddressTests.UsesGivenBase;
var
  mText: string;
begin
  Assert.AreEqual(Integer(TFindingsOutput.cExitClean), Run(['--resolve-address', '$50001131', '--map', FMap,
    '--base', '$50000000']));
  mText := OutputText;
  Assert.IsTrue(mText.Contains('Kunden.Liste.pas:44'), mText);
end;

procedure TLinterResolveAddressTests.BadInputGivesFailure;
begin
  Assert.AreEqual(Integer(TFindingsOutput.cExitFailure), Run(['--resolve-address', '00401115']));
  Assert.AreEqual(Integer(TFindingsOutput.cExitFailure), Run(['--resolve-address', '00401115', '--map',
    TPath.Combine(FFolder, 'fehlt.map')]));
  Assert.AreEqual(Integer(TFindingsOutput.cExitFailure), Run(['--resolve-address', '00401115', '--map', FMap,
    '--base', 'xyz']));
  Assert.AreEqual(Integer(TFindingsOutput.cExitFailure), Run(['--resolve-address', 'kein Text', '--map', FMap]));
end;

procedure TLinterResolveAddressTests.CommandLineKnowsResolveAddress;
var
  mOptions: TCommandLineOptions;
begin
  mOptions := TCommandLineOptions.Parse(['--resolve-address', '0089CDC2', '--map', 'Atlas.map', '--base',
    '$50000000']);
  Assert.AreEqual('0089CDC2', mOptions.ResolveAddress);
  Assert.AreEqual('$50000000', mOptions.ResolveBase);
  Assert.AreEqual('resolve-address', mOptions.RunCommand);
  Assert.AreEqual(0, Integer(Length(mOptions.Warnings)));
end;

initialization
  TDUnitX.RegisterTestFixture(TLinterResolveAddressTests);

end.
