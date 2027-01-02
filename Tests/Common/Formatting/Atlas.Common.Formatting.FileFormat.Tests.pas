unit Atlas.Common.Formatting.FileFormat.Tests;

// Tests der Dateiformat-Prüfung (#4055): UTF-8-BOM, Zeilenenden und gültiges UTF-8 für Delphi-Dateien, Vorgaben
// nach Endung und .editorconfig, Korrektur Byte für Byte (nur BOM und Zeilenenden) und der Lauf über einen Ordner
// mit Ausschlüssen, Text- und JSON-Ausgabe.

interface

uses
  System.SysUtils,
  DUnitX.TestFramework;

type
  [TestFixture]
  TFileFormatCheckTests = class
  private
    FFolder: string;
    /// <summary>Legt AName im Testordner mit ABytes an; Unterordner entstehen mit.</summary>
    procedure Put(const AName: string; const ABytes: TBytes);
    function PathOf(const AName: string): string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>.pas ohne BOM, sonst richtig: nur MissingBom.</summary>
    [Test]
    procedure MissingBomIsReported;
    /// <summary>Nur LF statt CRLF: LineBreaks, nicht gemischt.</summary>
    [Test]
    procedure LfInsteadOfCrlfIsReported;
    /// <summary>CRLF, LF und CR in einer Datei: MixedLineBreaks mit den Zahlen je Art.</summary>
    [Test]
    procedure MixedLineBreaksAreCounted;
    /// <summary>Leere Datei und Datei nur mit BOM: kein Befund, keine Korrektur.</summary>
    [Test]
    procedure EmptyAndBomOnlyAreClean;
    /// <summary>Ungültiges UTF-8: Befund mit Zeile; Korrektur setzt CRLF, ergänzt aber keinen BOM (die Datei wäre
    /// sonst anders gelesen).</summary>
    [Test]
    procedure InvalidUtf8IsOnlyReported;
    /// <summary>UTF-16 bleibt unberührt und wird als NotUtf8 gemeldet.</summary>
    [Test]
    procedure Utf16IsNotUtf8;
    /// <summary>Binäres Formular (TPF0, mit und ohne Ressourcen-Kopf) und UTF-16 ohne BOM: ein eigener Befund, den
    /// Fix nicht anfasst, auch wenn 0A und 0D darin stehen.</summary>
    [Test]
    procedure BinaryFilesAreOnlyReported;
    /// <summary>Verlangt .editorconfig kein UTF-8, ist UTF-16 ohne BOM kein Befund; geschrieben wird trotzdem nichts.
    /// Ein binäres Formular bleibt ein Befund.</summary>
    [Test]
    procedure OtherCharsetAllowsUtf16WithoutBom;
    /// <summary>Korrektur ergänzt den BOM und setzt jeden Umbruch auf CRLF; alle übrigen Bytes bleiben.</summary>
    [Test]
    procedure FixAddsBomAndCrlfOnly;
    /// <summary>Eine richtige Datei ändert Fix nicht.</summary>
    [Test]
    procedure FixLeavesCorrectFile;
    /// <summary>Vorgaben nach Endung: .pas/.dpr/.dpk/.dproj mit BOM, .inc/.dfm ohne, andere (.json) gar nicht.
    /// </summary>
    [Test]
    procedure ExpectationFollowsExtension;
    /// <summary>.editorconfig: charset = utf-8 verlangt keinen BOM, end_of_line = lf verlangt LF; Fix setzt LF.
    /// </summary>
    [Test]
    procedure EditorConfigOverridesDefaults;
    /// <summary>Lauf über einen Ordner: nur Delphi-Dateien, versteckte Ordner und Ausschlüsse fehlen; ohne Fix
    /// bleibt alles, mit Fix sind die korrigierbaren Befunde weg.</summary>
    [Test]
    procedure ScanReportsAndFixesFolder;
    /// <summary>Eine einzeln genannte Datei anderer Art (Skript, Bild) wird genannt, aber weder geprüft noch
    /// geändert, wie unter einem Ordner.</summary>
    [Test]
    procedure SingleFileOfOtherTypeStaysUntouched;
    /// <summary>Ein Abschnitt mit Pfad gilt nur für die Dateien darunter, nicht für alle mit dieser Endung.</summary>
    [Test]
    procedure EditorConfigSectionsFollowFolder;
    /// <summary>charset = unset nimmt den Wert einer allgemeineren Angabe zurück: wieder UTF-8 mit BOM.</summary>
    [Test]
    procedure UnsetCharsetRestoresDefault;
    /// <summary>Text und JSON des Laufs nennen Pfad, Befund und Korrektur.</summary>
    [Test]
    procedure ScanOutputNamesFindings;
    [Test]
    procedure FileNamedTwiceIsCheckedOnce;
  end;

implementation

uses
  System.IOUtils,
  System.JSON,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Documents.FileEncoding,
  Atlas.Common.Formatting.FileFormat,
  Atlas.Common.Formatting.EditorConfig,
  Atlas.Text.Json;

const
  cBom: array[0..2] of Byte = ($EF, $BB, $BF);

function Bytes(const AText: string): TBytes;
begin
  Result := TEncoding.UTF8.GetBytes(AText);
end;

function WithBom(const AText: string): TBytes;
begin
  Result := TBytes.Create(cBom[0], cBom[1], cBom[2]) + Bytes(AText);
end;

/// <summary>Bytes als Hex-Folge, damit Vergleiche nicht von einer Codepage abhängen.</summary>
function Hex(const ABytes: TBytes): string;
var
  mByte: Byte;
begin
  Result := '';
  for mByte in ABytes do
  begin
    Result := Result + IntToHex(mByte, 2) + ' ';
  end;
end;

/// <summary>Befunde als Komma-Liste der JSON-Namen, damit Vergleiche beide Werte nennen.</summary>
function Keys(AIssues: TFileFormatIssues): string;
var
  mIssue: TFileFormatIssue;
  mKeys: TArray<string>;
begin
  mKeys := nil;
  for mIssue in AIssues do
  begin
    mKeys := mKeys + [TFileFormatCheck.Key(mIssue)];
  end;
  Result := string.Join(',', mKeys);
end;

function PasRule: TFileFormatExpectation;
begin
  Result := TFileFormatExpectation.ForFile('Unit1.pas');
end;

{ TFileFormatCheckTests }

procedure TFileFormatCheckTests.Setup;
begin
  FFolder := TPath.Combine(TPath.GetTempPath, 'atlas-fileformat-' + TGUID.NewGuid.ToString);
  TDirectory.CreateDirectory(FFolder);
end;

procedure TFileFormatCheckTests.TearDown;
begin
  TDirectory.Delete(FFolder, True);
  FFolder := '';
end;

function TFileFormatCheckTests.PathOf(const AName: string): string;
begin
  Result := TPath.Combine(FFolder, AName);
end;

procedure TFileFormatCheckTests.Put(const AName: string; const ABytes: TBytes);
begin
  TDirectory.CreateDirectory(ExtractFileDir(PathOf(AName)));
  TFile.WriteAllBytes(PathOf(AName), ABytes);
end;

procedure TFileFormatCheckTests.MissingBomIsReported;
var
  mResult: TFileFormatResult;
begin
  mResult := TFileFormatCheck.Check(Bytes('unit A;'#13#10'end.'#13#10), PasRule);
  Assert.AreEqual('missingBom', Keys(mResult.Issues));
  Assert.AreEqual('missingBom', Keys(mResult.Fixable));
end;

procedure TFileFormatCheckTests.LfInsteadOfCrlfIsReported;
var
  mResult: TFileFormatResult;
begin
  mResult := TFileFormatCheck.Check(WithBom('unit A;'#10'end.'#10), PasRule);
  Assert.AreEqual('lineBreaks', Keys(mResult.Issues));
  Assert.AreEqual(2, mResult.Lf);
  Assert.AreEqual(0, mResult.Crlf);
end;

procedure TFileFormatCheckTests.MixedLineBreaksAreCounted;
var
  mResult: TFileFormatResult;
begin
  mResult := TFileFormatCheck.Check(WithBom('a'#13#10'b'#10'c'#13'd'#13#10), PasRule);
  Assert.AreEqual('mixedLineBreaks', Keys(mResult.Issues));
  Assert.AreEqual(2, mResult.Crlf);
  Assert.AreEqual(1, mResult.Lf);
  Assert.AreEqual(1, mResult.Cr);
end;

procedure TFileFormatCheckTests.EmptyAndBomOnlyAreClean;
var
  mFixed: TBytes;
begin
  Assert.AreEqual('', Keys(TFileFormatCheck.Check(nil, PasRule).Issues));
  Assert.AreEqual('', Keys(TFileFormatCheck.Check(WithBom(''), PasRule).Issues));
  Assert.IsFalse(TFileFormatCheck.Fix(nil, PasRule, mFixed));
  Assert.IsFalse(TFileFormatCheck.Fix(WithBom(''), PasRule, mFixed));
end;

procedure TFileFormatCheckTests.InvalidUtf8IsOnlyReported;
var
  mInput, mFixed: TBytes;
  mResult: TFileFormatResult;
begin
  // Zeile 2 enthält ANSI-ü ($FC).
  mInput := Bytes('unit A;'#10'// ') + TBytes.Create($FC) + Bytes(#10'end.'#10);
  mResult := TFileFormatCheck.Check(mInput, PasRule);
  Assert.AreEqual('missingBom,lineBreaks,invalidUtf8', Keys(mResult.Issues));
  Assert.AreEqual(2, mResult.InvalidLine);
  Assert.AreEqual(11, mResult.InvalidOffset);
  Assert.AreEqual('lineBreaks', Keys(mResult.Fixable));
  Assert.IsTrue(TFileFormatCheck.Fix(mInput, PasRule, mFixed));
  Assert.AreEqual(Hex(Bytes('unit A;'#13#10'// ') + TBytes.Create($FC) +
    Bytes(#13#10'end.'#13#10)), Hex(mFixed));
end;

procedure TFileFormatCheckTests.Utf16IsNotUtf8;
var
  mInput, mFixed: TBytes;
begin
  mInput := TBytes.Create($FF, $FE, Ord('a'), 0, 10, 0);
  Assert.AreEqual('notUtf8', Keys(TFileFormatCheck.Check(mInput, PasRule).Issues));
  Assert.AreEqual('', Keys(TFileFormatCheck.Check(mInput, PasRule).Fixable));
  Assert.IsFalse(TFileFormatCheck.Fix(mInput, PasRule, mFixed));
end;

procedure TFileFormatCheckTests.BinaryFilesAreOnlyReported;
var
  mForm, mInput, mFixed: TBytes;
  mRule: TFileFormatExpectation;
begin
  mRule := TFileFormatExpectation.ForFile('F.dfm');
  // Ein Wert 0A und die Länge 0D stehen in binären Formularen oft.
  mForm := Bytes('TPF0') + TBytes.Create(5) + Bytes('TForm') + TBytes.Create(2, 10, 13, 0, 0);
  for mInput in TArray<TBytes>.Create(mForm,
    TBytes.Create($FF, 10, 0) + Bytes('TFORM') + TBytes.Create(0, 48, 16) + mForm) do
  begin
    Assert.AreEqual('binary', Keys(TFileFormatCheck.Check(mInput, mRule).Issues));
    Assert.IsFalse(TFileFormatCheck.Fix(mInput, mRule, mFixed));
    Assert.AreEqual(Hex(mInput), Hex(mFixed));
  end;
  // UTF-16 ohne BOM, LE und BE.
  for mInput in TArray<TBytes>.Create(TBytes.Create(Ord('a'), 0, 13, 0, 10, 0),
    TBytes.Create(0, Ord('a'), 0, 10)) do
  begin
    Assert.AreEqual('binary', Keys(TFileFormatCheck.Check(mInput, PasRule).Issues));
    Assert.AreEqual('', Keys(TFileFormatCheck.Check(mInput, PasRule).Fixable));
    Assert.IsFalse(TFileFormatCheck.Fix(mInput, PasRule, mFixed));
  end;
end;

procedure TFileFormatCheckTests.OtherCharsetAllowsUtf16WithoutBom;
var
  mStyle: TFormatStyle;
  mRule: TFileFormatExpectation;
  mInput, mFixed: TBytes;
begin
  mStyle := TFormatStyle.Default;
  mStyle.Charset := 'utf-16le';
  mRule := TFileFormatExpectation.ForFile('Unit1.pas').WithStyle(mStyle);
  mInput := TBytes.Create(Ord('a'), 0, 10, 0);
  Assert.AreEqual('', Keys(TFileFormatCheck.Check(mInput, mRule).Issues));
  Assert.IsFalse(TFileFormatCheck.Fix(mInput, mRule, mFixed));
  Assert.AreEqual('binary', Keys(TFileFormatCheck.Check(Bytes('TPF0'#10), mRule).Issues));
end;

procedure TFileFormatCheckTests.FixAddsBomAndCrlfOnly;
var
  mFixed: TBytes;
begin
  Assert.IsTrue(TFileFormatCheck.Fix(Bytes('unit Ä;'#10'x'#13'y'#13#10'z'), PasRule, mFixed));
  Assert.AreEqual(Hex(WithBom('unit Ä;'#13#10'x'#13#10'y'#13#10'z')),
    Hex(mFixed));
  Assert.AreEqual('', Keys(TFileFormatCheck.Check(mFixed, PasRule).Issues));
end;

procedure TFileFormatCheckTests.FixLeavesCorrectFile;
var
  mFixed: TBytes;
begin
  Assert.IsFalse(TFileFormatCheck.Fix(WithBom('unit A;'#13#10'end.'#13#10), PasRule, mFixed));
  Assert.IsFalse(TFileFormatCheck.Fix(Bytes('object F: TF'#13#10'end'#13#10),
    TFileFormatExpectation.ForFile('F.dfm'), mFixed));
end;

procedure TFileFormatCheckTests.ExpectationFollowsExtension;
var
  mName: string;
begin
  for mName in ['a.pas', 'b.DPR', 'c.dpk', 'd.dproj'] do
  begin
    Assert.IsTrue(TFileFormatExpectation.ForFile(mName).Checked, mName);
    Assert.IsTrue(TFileFormatExpectation.ForFile(mName).Bom, mName);
    Assert.AreEqual(Ord(TLineBreakStyle.CRLF), Ord(TFileFormatExpectation.ForFile(mName).LineBreak), mName);
  end;
  for mName in ['e.inc', 'f.dfm'] do
  begin
    Assert.IsTrue(TFileFormatExpectation.ForFile(mName).Checked, mName);
    Assert.IsFalse(TFileFormatExpectation.ForFile(mName).Bom, mName);
  end;
  for mName in ['atlas-baseline.json', 'g.txt', 'h.sh'] do
  begin
    Assert.IsFalse(TFileFormatExpectation.ForFile(mName).Checked, mName);
  end;
end;

procedure TFileFormatCheckTests.EditorConfigOverridesDefaults;
var
  mStyle: TFormatStyle;
  mRoot: Boolean;
  mRule: TFileFormatExpectation;
  mFixed: TBytes;
begin
  mStyle := TFormatStyle.Default;
  TEditorConfig.Apply('[*.pas]'#10'charset = utf-8'#10'end_of_line = lf'#10, 'Unit1.pas', mStyle, mRoot);
  Assert.AreEqual('utf-8', mStyle.Charset);
  mRule := TFileFormatExpectation.ForFile('Unit1.pas').WithStyle(mStyle);
  Assert.IsFalse(mRule.Bom);
  Assert.AreEqual(Ord(TLineBreakStyle.LF), Ord(mRule.LineBreak));
  Assert.AreEqual('', Keys(TFileFormatCheck.Check(Bytes('a'#10'b'#10), mRule).Issues));
  Assert.IsTrue(TFileFormatCheck.Fix(Bytes('a'#13#10'b'#10), mRule, mFixed));
  Assert.AreEqual('a'#10'b'#10, TEncoding.UTF8.GetString(mFixed));
  // charset = latin1: keine Prüfung der Kodierung, nur der Zeilenenden.
  mStyle := TFormatStyle.Default;
  TEditorConfig.Apply('[*]'#10'charset = latin1'#10, 'Unit1.pas', mStyle, mRoot);
  mRule := TFileFormatExpectation.ForFile('Unit1.pas').WithStyle(mStyle);
  Assert.AreEqual('', Keys(TFileFormatCheck.Check(TBytes.Create($FC, 13, 10), mRule).Issues));
end;

procedure TFileFormatCheckTests.ScanReportsAndFixesFolder;
var
  mOptions: TFileFormatScanOptions;
  mReport: TFileFormatReport;
begin
  Put('A.pas', Bytes('unit A;'#10'end.'#10));
  Put('Sub' + PathDelim + 'B.dfm', Bytes('object B'#13#10'end'#13#10));
  Put('Sub' + PathDelim + 'C.inc', Bytes('x'#10));
  Put('atlas-baseline.json', Bytes('{}'#10));
  Put('.git' + PathDelim + 'D.pas', Bytes('x'#10));
  Put('__history' + PathDelim + 'E.pas', Bytes('x'#10));
  Put('Faelle' + PathDelim + 'F.pas', Bytes('x'#10));
  mOptions := Default(TFileFormatScanOptions);
  mOptions.Root := FFolder;
  mOptions.Excluded :=
    function(const ARelativePath: string): Boolean
    begin
      Result := ARelativePath.StartsWith('Faelle');
    end;
  mReport := TFileFormatScan.Run([FFolder], mOptions);
  Assert.AreEqual(3, mReport.Files);
  Assert.AreEqual(2, Integer(Length(mReport.Entries)));
  Assert.AreEqual('A.pas', mReport.Entries[0].Path);
  Assert.AreEqual('Sub/C.inc', mReport.Entries[1].Path);
  Assert.AreEqual(2, mReport.Remaining);
  Assert.AreEqual(Hex(Bytes('unit A;'#10'end.'#10)),
    Hex(TFile.ReadAllBytes(PathOf('A.pas'))), 'ohne Fix unverändert');
  mOptions.Fix := True;
  mReport := TFileFormatScan.Run([FFolder], mOptions);
  Assert.AreEqual(0, mReport.Remaining);
  Assert.AreEqual('missingBom,lineBreaks', Keys(mReport.Entries[0].Fixed));
  Assert.AreEqual(Hex(WithBom('unit A;'#13#10'end.'#13#10)),
    Hex(TFile.ReadAllBytes(PathOf('A.pas'))));
  Assert.AreEqual(Hex(Bytes('x'#10)),
    Hex(TFile.ReadAllBytes(PathOf('Faelle' + PathDelim + 'F.pas'))), 'ausgeschlossen');
  mReport := TFileFormatScan.Run([PathOf('A.pas')], mOptions);
  Assert.AreEqual(1, mReport.Files);
  Assert.AreEqual(0, Integer(Length(mReport.Entries)), 'einzelne Datei, jetzt richtig');
end;

procedure TFileFormatCheckTests.SingleFileOfOtherTypeStaysUntouched;
var
  mOptions: TFileFormatScanOptions;
  mReport: TFileFormatReport;
  mName: string;
  mContent: TBytes;
  mJson: TJSONObject;
begin
  mOptions := Default(TFileFormatScanOptions);
  mOptions.Root := FFolder;
  mOptions.Fix := True;
  mContent := TBytes.Create($89) + Bytes('PNG'#13#10) + TBytes.Create(26, 10, 0, 13);
  for mName in ['s.sh', 'b.png'] do
  begin
    Put(mName, mContent);
    mReport := TFileFormatScan.Run([PathOf(mName)], mOptions);
    Assert.AreEqual(0, mReport.Files, mName);
    Assert.AreEqual(0, mReport.Remaining, mName);
    Assert.AreEqual(Hex(mContent), Hex(TFile.ReadAllBytes(PathOf(mName))), mName);
    Assert.Contains(TFileFormatScan.Text(mReport), mName + ': ');
    mJson := TJsonRead.ParseObject(TFileFormatScan.Json(mReport));
    try
      Assert.AreEqual(mName, string.Join(',', TJsonRead.Strings(mJson, 'unchecked')));
    finally
      mJson.Free;
    end;
  end;
end;

procedure TFileFormatCheckTests.EditorConfigSectionsFollowFolder;
var
  mOptions: TFileFormatScanOptions;
  mReport: TFileFormatReport;
begin
  Put('.editorconfig', Bytes('root = true'#10'[vendor/**.pas]'#10'end_of_line = lf'#10'charset = utf-8'#10));
  Put('src' + PathDelim + 'A.pas', WithBom('unit A;'#13#10'end.'#13#10));
  Put('vendor' + PathDelim + 'x' + PathDelim + 'B.pas', Bytes('unit B;'#10'end.'#10));
  mOptions := Default(TFileFormatScanOptions);
  mOptions.Root := FFolder;
  mReport := TFileFormatScan.Run([FFolder], mOptions);
  Assert.AreEqual(2, mReport.Files);
  Assert.AreEqual(0, mReport.Remaining, TFileFormatScan.Text(mReport));
end;

procedure TFileFormatCheckTests.UnsetCharsetRestoresDefault;
var
  mStyle: TFormatStyle;
  mRoot: Boolean;
  mRule: TFileFormatExpectation;
begin
  mStyle := TFormatStyle.Default;
  TEditorConfig.Apply('[*]'#10'charset = latin1'#10'[*.pas]'#10'charset = unset'#10, 'Unit1.pas', mStyle, mRoot);
  mRule := TFileFormatExpectation.ForFile('Unit1.pas').WithStyle(mStyle);
  Assert.IsTrue(mRule.Bom);
  Assert.IsTrue(mRule.Utf8);
end;

procedure TFileFormatCheckTests.ScanOutputNamesFindings;
var
  mOptions: TFileFormatScanOptions;
  mReport: TFileFormatReport;
  mText: string;
  mJson: TJSONObject;
  mEntry: TJSONObject;
begin
  Put('A.pas', Bytes('unit A;'#10'// ') + TBytes.Create($FC) + Bytes(#10));
  mOptions := Default(TFileFormatScanOptions);
  mOptions.Root := FFolder;
  mOptions.Fix := True;
  mReport := TFileFormatScan.Run([FFolder], mOptions);
  mText := TFileFormatScan.Text(mReport);
  Assert.Contains(mText, 'A.pas:2:');
  Assert.Contains(mText, 'UTF-8');
  Assert.Contains(mText, 'CRLF');
  mJson := TJsonRead.ParseObject(TFileFormatScan.Json(mReport));
  try
    Assert.AreEqual(1, TJsonRead.Int(mJson, 'files'));
    Assert.AreEqual(1, TJsonRead.Int(mJson, 'remaining'));
    mEntry := TJsonRead.Objects(mJson, 'findings')[0];
    Assert.AreEqual('A.pas', TJsonRead.Text(mEntry, 'path'));
    Assert.AreEqual(2, TJsonRead.Int(mEntry, 'line'));
    Assert.AreEqual('lineBreaks', string.Join(',', TJsonRead.Strings(mEntry, 'fixed')));
    // Einer Datei mit ungültigem UTF-8 wird kein BOM ergänzt.
    Assert.AreEqual('missingBom,invalidUtf8', string.Join(',', TJsonRead.Strings(mEntry, 'remaining')));
  finally
    mJson.Free;
  end;
end;

procedure TFileFormatCheckTests.FileNamedTwiceIsCheckedOnce;
var
  mOptions: TFileFormatScanOptions;
  mReport: TFileFormatReport;
begin
  Put('A.pas', Bytes('unit A;'#10'end.'#10));
  mOptions := Default(TFileFormatScanOptions);
  mOptions.Root := FFolder;
  mReport := TFileFormatScan.Run([FFolder, PathOf('A.pas'), PathOf('A.pas')], mOptions);
  Assert.AreEqual(1, mReport.Files);
  Assert.AreEqual(1, mReport.Remaining);
end;

initialization
  TDUnitX.RegisterTestFixture(TFileFormatCheckTests);

end.
