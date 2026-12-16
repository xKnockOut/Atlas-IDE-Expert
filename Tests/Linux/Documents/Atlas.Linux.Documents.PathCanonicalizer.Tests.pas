unit Atlas.Linux.Documents.PathCanonicalizer.Tests;

// Tests für TLinuxPathCanonicalizer (#3990): Verknüpfungen, "." und ".." lösen sich auf, Groß- und Kleinschreibung
// bleibt, und ein Pfad, den es nicht gibt, kommt unverändert zurück. Die Tests laufen im FPC-Lauf
// (Tools/Linux/FpcTests.txt); unter Windows ist die Unit leer.

interface

{$IFDEF LINUX}
uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TLinuxPathCanonicalizerTests = class
  private
    FFolder: string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure EmptyStaysEmpty;
    [Test]
    procedure MissingPathUnchanged;
    /// <summary>Eine Verknüpfung wird zum Pfad ihres Ziels.</summary>
    [Test]
    procedure ResolvesSymlink;
    /// <summary>"." und ".." fallen weg; die Schreibweise des Namens bleibt.</summary>
    [Test]
    procedure ResolvesDotsKeepsCase;
  end;
{$ENDIF}

implementation

{$IFDEF LINUX}
uses
  BaseUnix,
  System.SysUtils,
  System.IOUtils,
  Atlas.Linux.Documents.PathCanonicalizer;

{ TLinuxPathCanonicalizerTests }

procedure TLinuxPathCanonicalizerTests.Setup;
begin
  // Der Testordner selbst ohne Verknüpfungen: /tmp kann eine sein.
  FFolder := TLinuxPathCanonicalizer.Canonicalize(TPath.GetTempPath);
  FFolder := IncludeTrailingPathDelimiter(TPath.Combine(FFolder, 'AtlasLinuxCanon' + IntToStr(Random(1000000))));
  ForceDirectories(FFolder + 'Echt');
  TFile.WriteAllText(FFolder + 'Echt/Unit1.pas', 'unit Unit1;');
end;

procedure TLinuxPathCanonicalizerTests.TearDown;
begin
  if DirectoryExists(FFolder) then
  begin
    TDirectory.Delete(FFolder, True);
  end;
  FFolder := '';
end;

procedure TLinuxPathCanonicalizerTests.EmptyStaysEmpty;
begin
  Assert.AreEqual('', TLinuxPathCanonicalizer.Canonicalize(''));
end;

procedure TLinuxPathCanonicalizerTests.MissingPathUnchanged;
begin
  Assert.AreEqual(FFolder + 'fehlt/../Unit1.pas', TLinuxPathCanonicalizer.Canonicalize(FFolder + 'fehlt/../Unit1.pas'));
end;

procedure TLinuxPathCanonicalizerTests.ResolvesSymlink;
begin
  Assert.AreEqual(0, Integer(FpSymlink(PAnsiChar(UTF8String(FFolder + 'Echt')),
    PAnsiChar(UTF8String(FFolder + 'Link')))));
  Assert.AreEqual(FFolder + 'Echt/Unit1.pas', TLinuxPathCanonicalizer.Canonicalize(FFolder + 'Link/Unit1.pas'));
end;

procedure TLinuxPathCanonicalizerTests.ResolvesDotsKeepsCase;
begin
  Assert.AreEqual(FFolder + 'Echt/Unit1.pas',
    TLinuxPathCanonicalizer.Canonicalize(FFolder + 'Echt/./../Echt/Unit1.pas'));
  // Linux unterscheidet die Schreibweise: "echt" gibt es nicht, der Pfad bleibt, wie er ist.
  Assert.AreEqual(FFolder + 'echt/Unit1.pas', TLinuxPathCanonicalizer.Canonicalize(FFolder + 'echt/Unit1.pas'));
end;
{$ENDIF}

{$IFDEF LINUX}
initialization
  TDUnitX.RegisterTestFixture(TLinuxPathCanonicalizerTests);
{$ENDIF}

end.
