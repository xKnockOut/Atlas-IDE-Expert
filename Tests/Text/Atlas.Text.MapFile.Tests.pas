unit Atlas.Text.MapFile.Tests;

// Tests für das Lesen der Map-Datei und das Auflösen von Stacktraces (#282).

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TMapFileTests = class
  public
    [Test]
    procedure ReadsPublicsAndLines;
    [Test]
    procedure ResolvesOffsetToRoutineAndLine;
    [Test]
    procedure OffsetsOutsideCodeAreNotFound;
    [Test]
    procedure SymbolizesStackTrace;
    [Test]
    procedure OtherTextGivesEmptyMap;
    [Test]
    procedure ReadsHeaderAndEntryPoint;
    [Test]
    procedure ResolvesAbsoluteAddress;
    [Test]
    procedure ReadsPackageBase;
    [Test]
    procedure RoutineWithoutLinesHasNoLine;
    /// <summary>Ohne Zeilenangaben kommt der Name der Unit aus der Segmentliste, auch mit Punkten (#4578).</summary>
    [Test]
    procedure UnitWithoutLinesKeepsItsDots;
    [Test]
    procedure ReadsFileLineByLine;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  Atlas.Text.MapFile;

const
  // Ausschnitt einer detaillierten Map (DCC_MapFile=3) im Aufbau des Delphi-Linkers.
  cSampleMap =
    ''#13#10 +
    ' Start         Length     Name                   Class'#13#10 +
    ' 0001:00401000 0000A000H .text                   CODE'#13#10 +
    ' 0002:0040B000 00001000H .data                   DATA'#13#10 +
    ''#13#10 +
    ''#13#10 +
    'Detailed map of segments'#13#10 +
    ''#13#10 +
    ' 0001:00000000 00000100 C=CODE     S=.text    G=(none)   M=System   ACBP=A9'#13#10 +
    ' 0001:00000100 00000200 C=CODE     S=.text    G=(none)   M=Shell.Composition ACBP=A9'#13#10 +
    ''#13#10 +
    ''#13#10 +
    '  Address             Publics by Name'#13#10 +
    ''#13#10 +
    ' 0001:00000100       Shell.Composition.TComposition.Run'#13#10 +
    ''#13#10 +
    '  Address             Publics by Value'#13#10 +
    ''#13#10 +
    ' 0001:00000000       System.TObject.Create'#13#10 +
    ' 0001:00000040       System.TObject.Free'#13#10 +
    ' 0001:00000080       System.Generics.Collections.TListHelper.InternalGrow'#13#10 +
    ' 0001:00000100       Shell.Composition.TComposition.Run'#13#10 +
    ' 0001:00000180       Shell.Composition.TComposition.Stop'#13#10 +
    ' 0002:00000010       Shell.Composition.GlobaleVariable'#13#10 +
    ''#13#10 +
    ''#13#10 +
    'Line numbers for System(System.pas) segment .text'#13#10 +
    ''#13#10 +
    '   100 0001:00000000   101 0001:00000010   110 0001:00000040'#13#10 +
    ''#13#10 +
    'Line numbers for Shell.Composition(Shell.Composition.pas) segment .text'#13#10 +
    ''#13#10 +
    '   500 0001:00000100   501 0001:00000108   503 0001:00000120'#13#10 +
    '   520 0001:00000180'#13#10 +
    ''#13#10 +
    'Bound resource files'#13#10 +
    ''#13#10 +
    'Program entry point at 0001:00000180';

{ TMapFileTests }

procedure TMapFileTests.ReadsPublicsAndLines;
var
  mMap: TMapFile;
begin
  mMap := TMapFile.Create(cSampleMap);
  try
    // Publics by Name wird übergangen, Datensegment zählt nicht.
    Assert.AreEqual(5, mMap.SymbolCount);
  finally
    mMap.Free;
  end;
end;

procedure TMapFileTests.ResolvesOffsetToRoutineAndLine;
var
  mMap: TMapFile;
  mLocation: TMapLocation;
begin
  mMap := TMapFile.Create(cSampleMap);
  try
    // Codesegment ab Modulbasis + $1000: Offset $1124 ist Adresse $124 in TComposition.Run.
    mLocation := mMap.Resolve($1124);
    Assert.IsTrue(mLocation.Found);
    Assert.AreEqual('Shell.Composition.TComposition.Run', mLocation.Routine);
    Assert.AreEqual('Shell.Composition', mLocation.UnitName);
    Assert.AreEqual('Shell.Composition.pas', mLocation.FileName);
    Assert.AreEqual(503, mLocation.Line);
    Assert.AreEqual('Shell.Composition.TComposition.Run (Shell.Composition.pas:503)', mLocation.ToString);
    mLocation := mMap.Resolve($1044);
    Assert.AreEqual('System.TObject.Free', mLocation.Routine);
    Assert.AreEqual(110, mLocation.Line);
  finally
    mMap.Free;
  end;
end;

procedure TMapFileTests.OffsetsOutsideCodeAreNotFound;
var
  mMap: TMapFile;
begin
  mMap := TMapFile.Create(cSampleMap);
  try
    Assert.IsFalse(mMap.Resolve($200).Found);
    Assert.AreEqual('', mMap.Resolve($10).ToString);
  finally
    mMap.Free;
  end;
end;

procedure TMapFileTests.SymbolizesStackTrace;
var
  mMap: TMapFile;
  mTrace: string;
begin
  mMap := TMapFile.Create(cSampleMap);
  try
    mTrace := mMap.Symbolize('AtlasServer.exe+$1124'#13#10'kernel32.dll+$1A2B'#13#10'AtlasServer.exe+$1004'#13#10,
      'AtlasServer.exe');
    Assert.AreEqual(
      'AtlasServer.exe+$1124 Shell.Composition.TComposition.Run (Shell.Composition.pas:503)' + sLineBreak +
      'kernel32.dll+$1A2B' + sLineBreak +
      'AtlasServer.exe+$1004 System.TObject.Create (System.pas:100)' + sLineBreak, mTrace);
  finally
    mMap.Free;
  end;
end;

procedure TMapFileTests.OtherTextGivesEmptyMap;
var
  mMap: TMapFile;
begin
  mMap := TMapFile.Create('keine Map');
  try
    Assert.AreEqual(0, mMap.SymbolCount);
    Assert.IsFalse(mMap.Resolve($1000).Found);
    Assert.AreEqual('A+$1000' + sLineBreak, mMap.Symbolize('A+$1000', 'A'));
  finally
    mMap.Free;
  end;
end;

procedure TMapFileTests.ReadsHeaderAndEntryPoint;
var
  mMap: TMapFile;
begin
  mMap := TMapFile.Create(cSampleMap);
  try
    Assert.AreEqual<UInt64>($400000, mMap.ImageBase);
    Assert.AreEqual<UInt64>($1000, mMap.CodeStart);
    Assert.AreEqual<UInt64>($A000, mMap.CodeSize);
    // Program entry point at 0001:00000180 liegt relativ zur Modulbasis bei $1180.
    Assert.AreEqual<UInt64>($1180, mMap.EntryPoint);
  finally
    mMap.Free;
  end;
end;

procedure TMapFileTests.ResolvesAbsoluteAddress;
var
  mMap: TMapFile;
begin
  mMap := TMapFile.Create(cSampleMap);
  try
    Assert.AreEqual(503, mMap.ResolveAddress($401124, $400000).Line);
    // Andere Basis (Modul verschoben geladen).
    Assert.AreEqual(503, mMap.ResolveAddress($7FF61124, $7FF60000).Line);
    Assert.IsFalse(mMap.ResolveAddress($1124, $400000).Found);
    // Hinter dem Codesegment ($A000 ab $1000): Adresse eines anderen Moduls.
    Assert.IsFalse(mMap.ResolveAddress($40B000, $400000).Found);
    Assert.IsFalse(mMap.ResolveAddress($76B0F989, $400000).Found);
  finally
    mMap.Free;
  end;
end;

procedure TMapFileTests.ReadsPackageBase;
var
  mMap: TMapFile;
begin
  mMap := TMapFile.Create(StringReplace(StringReplace(cSampleMap, '0001:00401000', '0001:50001000', []),
    'Program entry point at 0001:00000180', '', []));
  try
    Assert.AreEqual<UInt64>($50000000, mMap.ImageBase);
    Assert.AreEqual<UInt64>($1000, mMap.CodeStart);
    Assert.AreEqual<UInt64>(0, mMap.EntryPoint);
    Assert.AreEqual(503, mMap.ResolveAddress($50001124, mMap.ImageBase).Line);
  finally
    mMap.Free;
  end;
end;

procedure TMapFileTests.UnitWithoutLinesKeepsItsDots;
const
  cSegment = ' 0001:%s 00000040 C=CODE     S=.text    G=(none)   M=%s ACBP=A9'#13#10;
  cPublic = ' 0001:%s       %s'#13#10;
  cSegments = 'Detailed map of segments'#13#10#13#10;
  cPublics = 'Publics by Value'#13#10#13#10;
var
  mMap: TMapFile;
begin
  mMap := TMapFile.Create(cSampleMap.Replace(cSegments, cSegments + Format(cSegment, ['00000200', 'Vcl.Forms']) +
    Format(cSegment, ['00000240', 'Vcl'])).Replace(cPublics, cPublics +
    Format(cPublic, ['00000200', 'Vcl.Forms.TApplication.Run']) +
    Format(cPublic, ['00000240', 'Vcl.Forms.TList<System.Classes.TComponent>.Add']) +
    Format(cPublic, ['00000280', 'Unbekannt.TKlasse.Lauf'])));
  try
    Assert.AreEqual('Vcl.Forms.TApplication.Run', mMap.Resolve($1204).Routine);
    Assert.AreEqual('Vcl.Forms', mMap.Resolve($1204).UnitName, 'längster passender Name');
    Assert.AreEqual('Vcl.Forms', mMap.Resolve($1244).UnitName, 'Typargumente zählen nicht');
    Assert.AreEqual('Unbekannt', mMap.Resolve($1284).UnitName, 'nicht in der Segmentliste');
  finally
    mMap.Free;
  end;
end;

procedure TMapFileTests.RoutineWithoutLinesHasNoLine;
var
  mMap: TMapFile;
  mLocation: TMapLocation;
begin
  mMap := TMapFile.Create(cSampleMap);
  try
    // InternalGrow hat keine Zeilenangaben; die letzte davor gehört zu TObject.Free.
    mLocation := mMap.Resolve($1090);
    Assert.AreEqual('System.Generics.Collections.TListHelper.InternalGrow', mLocation.Routine);
    Assert.AreEqual(0, mLocation.Line);
    Assert.AreEqual('System.Generics.Collections.TListHelper.InternalGrow', mLocation.ToString);
  finally
    mMap.Free;
  end;
end;

procedure TMapFileTests.ReadsFileLineByLine;
var
  mName: string;
  mBytes: TBytes;
  mMap: TMapFile;
  mLocation: TMapLocation;
begin
  // Datei mit LF statt CRLF und einem Pfad mit Umlaut in der ANSI-Codepage, wie ihn der Linker schreibt.
  mName := TPath.Combine(TPath.GetTempPath, 'atlas-mapfile-' + IntToStr(Random(MaxInt)) + '.map');
  mBytes := TEncoding.ANSI.GetBytes(StringReplace(StringReplace(cSampleMap, 'Shell.Composition(Shell.Composition.pas)',
    'Shell.Composition(Shell.Composition' + Char($E4) + '.pas)', []), #13#10, #10, [rfReplaceAll]));
  TFile.WriteAllBytes(mName, mBytes);
  try
    mMap := TMapFile.CreateFromFile(mName);
    try
      Assert.AreEqual(5, mMap.SymbolCount);
      Assert.AreEqual<UInt64>($1180, mMap.EntryPoint);
      mLocation := mMap.Resolve($1124);
      Assert.AreEqual('Shell.Composition.TComposition.Run', mLocation.Routine);
      Assert.AreEqual('Shell.Composition' + Char($E4) + '.pas', mLocation.FileName);
      Assert.AreEqual(503, mLocation.Line);
    finally
      mMap.Free;
    end;
  finally
    TFile.Delete(mName);
  end;
  mBytes := nil;
end;

initialization
  TDUnitX.RegisterTestFixture(TMapFileTests);

end.
