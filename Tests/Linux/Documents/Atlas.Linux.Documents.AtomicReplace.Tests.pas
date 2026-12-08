unit Atlas.Linux.Documents.AtomicReplace.Tests;

// Tests für TLinuxAtomicReplace: Nach Install behält eine über TAtomicFile geschriebene Datei Modus und erweiterte
// Attribute, eine schreibgeschützte bleibt unverändert, und Hardlinks bleiben zusammen. Die Tests laufen im
// FPC-Lauf unter Linux (Tools/Linux/FpcTests.txt); unter Windows ist die Unit leer.

interface

{$IFDEF LINUX}
uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TLinuxAtomicReplaceTests = class
  private
    FFolder: string;
    function PathOf(const AName: string): string;
    /// <summary>Rechte der Datei (oktal 7777 als Zahl).</summary>
    function ModeOf(const AName: string): Integer;
    /// <summary>Zahl der Namen der Datei.</summary>
    function LinksOf(const AName: string): Integer;
    function FileCount: Integer;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Install setzt den Bewahrer, Uninstall nimmt ihn heraus.</summary>
    [Test]
    procedure InstallSetsKeeper;
    /// <summary>Die neue Fassung hat die Rechte der alten, nicht die nach umask.</summary>
    [Test]
    procedure KeepsMode;
    /// <summary>Auch über eine Verknüpfung: Rechte des Ziels bleiben, die Verknüpfung bleibt.</summary>
    [Test]
    procedure KeepsModeThroughSymlink;
    /// <summary>Datei ohne jedes Schreibrecht: Fehler, Inhalt unverändert, keine Nachbardatei (rename überginge
    /// den Schutz).</summary>
    [Test]
    procedure ReadOnlyFileStaysUnchanged;
    /// <summary>Zwei Namen derselben Datei zeigen nach dem Schreiben beide den neuen Inhalt.</summary>
    [Test]
    procedure HardLinksStayTogether;
    /// <summary>Erweiterte Attribute gehen mit, wo das Dateisystem sie kennt.</summary>
    [Test]
    procedure KeepsExtendedAttributes;
    /// <summary>Ohne vorhandenes Ziel ist nichts zu übertragen.</summary>
    [Test]
    procedure MissingTargetIsReplaceable;
  end;
{$ENDIF}

implementation

{$IFDEF LINUX}
uses
  BaseUnix,
  System.SysUtils,
  System.IOUtils,
  Atlas.Common.Documents.AtomicFile,
  Atlas.Linux.Documents.AtomicReplace;

const
  // Oktal 640, 444 und 7777.
  cOwnerWritesGroupReads = $1A0;
  cNobodyWrites = $124;
  cModeBits = $FFF;
  cAttribute = 'user.atlas-test';

function getxattr(APath, AName: PAnsiChar; AValue: Pointer; ASize: NativeUInt): NativeInt; cdecl;
  external 'c' name 'getxattr';
function setxattr(APath, AName: PAnsiChar; AValue: Pointer; ASize: NativeUInt; AFlags: Integer): Integer; cdecl;
  external 'c' name 'setxattr';

{ TLinuxAtomicReplaceTests }

procedure TLinuxAtomicReplaceTests.Setup;
begin
  FFolder := IncludeTrailingPathDelimiter(TPath.Combine(TPath.GetTempPath,
    'AtlasLinuxReplace' + IntToStr(Random(1000000))));
  ForceDirectories(FFolder);
  TAtomicFile.Replacer := nil;
  TLinuxAtomicReplace.Install;
end;

procedure TLinuxAtomicReplaceTests.TearDown;
begin
  TLinuxAtomicReplace.Uninstall;
  if DirectoryExists(FFolder) then
  begin
    TDirectory.Delete(FFolder, True);
  end;
  FFolder := '';
end;

function TLinuxAtomicReplaceTests.PathOf(const AName: string): string;
begin
  Result := FFolder + AName;
end;

function TLinuxAtomicReplaceTests.ModeOf(const AName: string): Integer;
var
  mInfo: Stat;
begin
  Result := -1;
  if fpStat(PAnsiChar(UTF8String(PathOf(AName))), mInfo) = 0 then
  begin
    Result := Integer(mInfo.st_mode and cModeBits);
  end;
end;

function TLinuxAtomicReplaceTests.LinksOf(const AName: string): Integer;
var
  mInfo: Stat;
begin
  Result := -1;
  if fpStat(PAnsiChar(UTF8String(PathOf(AName))), mInfo) = 0 then
  begin
    Result := Integer(mInfo.st_nlink);
  end;
end;

function TLinuxAtomicReplaceTests.FileCount: Integer;
begin
  Result := Length(TDirectory.GetFiles(FFolder));
end;

procedure TLinuxAtomicReplaceTests.InstallSetsKeeper;
begin
  Assert.IsTrue(Assigned(TAtomicFile.Keeper));
  TLinuxAtomicReplace.Uninstall;
  Assert.IsFalse(Assigned(TAtomicFile.Keeper));
end;

procedure TLinuxAtomicReplaceTests.KeepsMode;
begin
  TFile.WriteAllText(PathOf('a.pas'), 'alt', TEncoding.ASCII);
  Assert.AreEqual(0, Integer(fpChmod(PAnsiChar(UTF8String(PathOf('a.pas'))), cOwnerWritesGroupReads)));
  TAtomicFile.WriteBytes(PathOf('a.pas'), TEncoding.ASCII.GetBytes('neu'));
  Assert.AreEqual('neu', TFile.ReadAllText(PathOf('a.pas'), TEncoding.ASCII));
  Assert.AreEqual(cOwnerWritesGroupReads, ModeOf('a.pas'), 'Rechte der alten Datei');
  Assert.AreEqual(1, FileCount, 'keine Nachbardatei');
end;

procedure TLinuxAtomicReplaceTests.KeepsModeThroughSymlink;
var
  mTarget: string;
begin
  ForceDirectories(PathOf('echt'));
  TFile.WriteAllText(PathOf('echt/a.pas'), 'alt', TEncoding.ASCII);
  Assert.AreEqual(0, Integer(fpChmod(PAnsiChar(UTF8String(PathOf('echt/a.pas'))), cOwnerWritesGroupReads)));
  Assert.AreEqual(0, Integer(fpSymlink(PAnsiChar(UTF8String('echt/a.pas')),
    PAnsiChar(UTF8String(PathOf('a.pas'))))));
  TAtomicFile.WriteBytes(PathOf('a.pas'), TEncoding.ASCII.GetBytes('neu'));
  mTarget := '';
  Assert.IsTrue(FileGetSymLinkTarget(PathOf('a.pas'), mTarget), 'bleibt eine Verknüpfung');
  Assert.AreEqual('neu', TFile.ReadAllText(PathOf('echt/a.pas'), TEncoding.ASCII));
  Assert.AreEqual(cOwnerWritesGroupReads, ModeOf('echt/a.pas'), 'Rechte des Ziels');
  mTarget := '';
end;

procedure TLinuxAtomicReplaceTests.ReadOnlyFileStaysUnchanged;
var
  mError: string;
begin
  TFile.WriteAllText(PathOf('a.pas'), 'alt', TEncoding.ASCII);
  Assert.AreEqual(0, Integer(fpChmod(PAnsiChar(UTF8String(PathOf('a.pas'))), cNobodyWrites)));
  Assert.IsFalse(TAtomicFile.TryWriteBytes(PathOf('a.pas'), TEncoding.ASCII.GetBytes('neu'), mError));
  Assert.AreNotEqual('', mError);
  Assert.AreEqual('alt', TFile.ReadAllText(PathOf('a.pas'), TEncoding.ASCII), 'unverändert');
  Assert.AreEqual(cNobodyWrites, ModeOf('a.pas'));
  Assert.AreEqual(1, FileCount, 'keine Nachbardatei');
  mError := '';
end;

procedure TLinuxAtomicReplaceTests.HardLinksStayTogether;
begin
  TFile.WriteAllText(PathOf('a.pas'), 'ein langer alter Inhalt', TEncoding.ASCII);
  Assert.AreEqual(0, Integer(fpLink(PAnsiChar(UTF8String(PathOf('a.pas'))),
    PAnsiChar(UTF8String(PathOf('b.pas'))))));
  TAtomicFile.WriteBytes(PathOf('a.pas'), TEncoding.ASCII.GetBytes('neu'));
  Assert.AreEqual('neu', TFile.ReadAllText(PathOf('a.pas'), TEncoding.ASCII));
  Assert.AreEqual('neu', TFile.ReadAllText(PathOf('b.pas'), TEncoding.ASCII), 'der zweite Name sieht den neuen Inhalt');
  Assert.AreEqual(2, LinksOf('a.pas'), 'weiter zwei Namen');
  Assert.AreEqual(2, FileCount, 'keine Nachbardatei');
end;

procedure TLinuxAtomicReplaceTests.KeepsExtendedAttributes;
var
  mPath: UTF8String;
  mValue: array[0..15] of AnsiChar;
  mSize: NativeInt;
begin
  TFile.WriteAllText(PathOf('a.pas'), 'alt', TEncoding.ASCII);
  mPath := UTF8String(PathOf('a.pas'));
  if setxattr(PAnsiChar(mPath), cAttribute, PAnsiChar('wert'), 4, 0) <> 0 then
  begin
    // Das Dateisystem des Testordners kennt keine erweiterten Attribute: Schreiben geht trotzdem.
    TAtomicFile.WriteBytes(PathOf('a.pas'), TEncoding.ASCII.GetBytes('neu'));
    Assert.AreEqual('neu', TFile.ReadAllText(PathOf('a.pas'), TEncoding.ASCII));
    Exit;
  end;
  TAtomicFile.WriteBytes(PathOf('a.pas'), TEncoding.ASCII.GetBytes('neu'));
  mSize := getxattr(PAnsiChar(mPath), cAttribute, @mValue[0], SizeOf(mValue));
  Assert.AreEqual(4, Integer(mSize), 'Attribut ist noch da');
  Assert.AreEqual('wert', string(Copy(AnsiString(mValue), 1, 4)));
end;

procedure TLinuxAtomicReplaceTests.MissingTargetIsReplaceable;
begin
  Assert.IsTrue(TLinuxAtomicReplace.Keep(PathOf('neu.tmp'), PathOf('fehlt.pas')) = TAtomicTargetKind.Replaceable);
  TAtomicFile.WriteBytes(PathOf('neu.pas'), TEncoding.ASCII.GetBytes('x'));
  Assert.AreEqual('x', TFile.ReadAllText(PathOf('neu.pas'), TEncoding.ASCII));
end;

initialization
  TDUnitX.RegisterTestFixture(TLinuxAtomicReplaceTests);
{$ENDIF}

end.
