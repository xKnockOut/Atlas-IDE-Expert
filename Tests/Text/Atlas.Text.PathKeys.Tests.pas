unit Atlas.Text.PathKeys.Tests;

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TPathKeysTests = class
  public
    [Test]
    procedure SeparatorsAreEqual;
    [Test]
    procedure TrailingSeparatorsDoNotCount;
    [Test]
    procedure RootsKeepTheirSeparator;
    [Test]
    procedure NetworkPathKeepsItsStart;
    [Test]
    procedure CaseOfAsciiLettersDoesNotCount;
    [Test]
    procedure CaseOfUmlautsDoesNotCount;
    [Test]
    procedure PosixPathsCompareLikeOnWindows;
    [Test]
    procedure DifferentFilesStayDifferent;
    [Test]
    procedure EmptyOnlyEqualsEmpty;
    [Test]
    procedure KeyOfKeyIsKey;
    [Test]
    procedure LineKeyJoinsFileAndLine;
    [Test]
    procedure RelativePartsStay;
    /// <summary>ASCII-Pfade haben einen eigenen, schnellen Weg: Er rechnet wie der für Umlaute.</summary>
    [Test]
    procedure AsciiPathsFollowTheSameRules;
    [Test]
    procedure SpaceAroundPathDoesNotCount;
    [Test]
    procedure InsideMeansBelowTheFolder;
    [Test]
    procedure InsideDriveRoot;
    [Test]
    procedure NothingIsInsideEmptyFolder;
    /// <summary>Same darf abkürzen, aber nie anders entscheiden als der Schlüssel.</summary>
    [Test]
    procedure SameAgreesWithKeyOf;
  end;

implementation

uses
  Atlas.Text.PathKeys;

const
  /// <summary>Pfade mit Leerraum, Trennern, Laufwerken und Umlauten am Rand und in der Mitte.</summary>
  cPaths: array[0..27] of string = ('', ' ', '\', '/', 'a', 'A', ' a', #9' a', '  a', 'a ', 'a\', 'a/ ', 'a \',
    'a / /', 'ba', 'b a', 'C:',
    'C:\', 'c:/', 'C:\a', 'c:/A\', 'C:\ä', 'C:\Ä', 'C:\a.pas', 'C:/Ä.pas', 'c:\ä.PAS', '\a.pas', '{a}[');

{ TPathKeysTests }

procedure TPathKeysTests.SeparatorsAreEqual;
begin
  Assert.AreEqual(TPathKeys.KeyOf('C:\Projekte\Atlas\Main.pas'), TPathKeys.KeyOf('C:/Projekte\Atlas/Main.pas'));
  Assert.IsTrue(TPathKeys.Same('Src/Main.pas', 'Src\Main.pas'));
end;

procedure TPathKeysTests.TrailingSeparatorsDoNotCount;
begin
  Assert.IsTrue(TPathKeys.Same('C:\Projekte\', 'C:\Projekte'));
  Assert.IsTrue(TPathKeys.Same('C:\Projekte\/', 'C:\Projekte'));
end;

procedure TPathKeysTests.RootsKeepTheirSeparator;
begin
  Assert.AreEqual('C:\', TPathKeys.KeyOf('c:/'));
  Assert.AreEqual('\', TPathKeys.KeyOf('/'));
  // "C:" ist der aktuelle Ordner des Laufwerks, nicht seine Wurzel.
  Assert.IsFalse(TPathKeys.Same('C:', 'C:\'));
end;

procedure TPathKeysTests.NetworkPathKeepsItsStart;
begin
  Assert.IsTrue(TPathKeys.Same('//Server/Freigabe/A.pas', '\\SERVER\freigabe\a.PAS'));
  Assert.IsFalse(TPathKeys.Same('\\Server\Freigabe', '\Server\Freigabe'));
end;

procedure TPathKeysTests.CaseOfAsciiLettersDoesNotCount;
begin
  Assert.IsTrue(TPathKeys.Same('C:\Projekte\MAIN.pas', 'c:\projekte\Main.PAS'));
end;

procedure TPathKeysTests.CaseOfUmlautsDoesNotCount;
begin
  Assert.IsTrue(TPathKeys.Same('C:\Projekte\Übersicht\Main.pas', 'C:\Projekte\übersicht\Main.pas'));
  Assert.AreEqual(TPathKeys.KeyOf('ÄÖÜÉ'), TPathKeys.KeyOf('äöüé'));
end;

procedure TPathKeysTests.PosixPathsCompareLikeOnWindows;
begin
  // Delphi-Projekte entstehen unter Windows: .dpr und .dproj nennen dieselbe Unit oft verschieden geschrieben.
  Assert.IsTrue(TPathKeys.Same('/repo/Source/Main.pas', '/repo/source/main.pas'));
end;

procedure TPathKeysTests.DifferentFilesStayDifferent;
begin
  Assert.IsFalse(TPathKeys.Same('C:\Projekte\Main.pas', 'C:\Projekte\Main.dfm'));
  Assert.IsFalse(TPathKeys.Same('C:\Projekte\Main.pas', 'D:\Projekte\Main.pas'));
  Assert.IsFalse(TPathKeys.Same('C:\Projekte\Ubersicht', 'C:\Projekte\Übersicht'));
end;

procedure TPathKeysTests.EmptyOnlyEqualsEmpty;
begin
  Assert.AreEqual('', TPathKeys.KeyOf(''));
  Assert.IsTrue(TPathKeys.Same('', ''));
  Assert.IsFalse(TPathKeys.Same('', '\'));
end;

procedure TPathKeysTests.KeyOfKeyIsKey;
begin
  Assert.AreEqual(TPathKeys.KeyOf('C:\a'), TPathKeys.KeyOf('C:\a \'));
  Assert.AreEqual(TPathKeys.KeyOf('C:\a \'), TPathKeys.KeyOf(TPathKeys.KeyOf('C:\a \')));
  Assert.AreEqual(TPathKeys.KeyOf('C:/Größe/ß.pas'), TPathKeys.KeyOf(TPathKeys.KeyOf('C:/Größe/ß.pas')));
end;

procedure TPathKeysTests.AsciiPathsFollowTheSameRules;
var
  mPath: string;
begin
  for mPath in cPaths do
  begin
    Assert.AreEqual('Ä' + TPathKeys.KeyOf('x' + mPath), TPathKeys.KeyOf('äx' + mPath), '[' + mPath + ']');
  end;
end;

procedure TPathKeysTests.LineKeyJoinsFileAndLine;
begin
  Assert.AreEqual('C:\SRC\A.PAS|12', TPathKeys.LineKey('c:/src/a.pas', 12));
  Assert.AreEqual(TPathKeys.LineKey('C:\Src\A.pas', 3), TPathKeys.LineKey('c:\src\a.PAS', 3));
  Assert.AreNotEqual(TPathKeys.LineKey('C:\Src\A.pas', 3), TPathKeys.LineKey('C:\Src\A.pas', 4));
end;

procedure TPathKeysTests.RelativePartsStay;
begin
  // Auflösen ist Sache des Aufrufers (TTextUris.NormalizePath).
  Assert.IsFalse(TPathKeys.Same('C:\Projekte\..\Main.pas', 'C:\Main.pas'));
end;

procedure TPathKeysTests.SpaceAroundPathDoesNotCount;
begin
  // Eingaben und Einträge in Projektdateien; Windows lässt Leerraum am Ende selbst weg.
  Assert.IsTrue(TPathKeys.Same(' C:\Projekte\Main.pas ', 'C:\Projekte\Main.pas'));
  Assert.IsFalse(TPathKeys.Same('C:\Meine Projekte', 'C:\MeineProjekte'));
end;

procedure TPathKeysTests.InsideMeansBelowTheFolder;
begin
  Assert.IsTrue(TPathKeys.IsInside('c:/projekte/übersicht/Main.pas', 'C:\Projekte\Übersicht\'));
  Assert.IsFalse(TPathKeys.IsInside('C:\Projekte\Atlas2\Main.pas', 'C:\Projekte\Atlas'), 'nur ganze Ordner');
  Assert.IsFalse(TPathKeys.IsInside('C:\Projekte\Atlas\', 'C:\Projekte\Atlas'), 'der Ordner selbst');
end;

procedure TPathKeysTests.InsideDriveRoot;
begin
  Assert.IsTrue(TPathKeys.IsInside('C:\Main.pas', 'c:/'));
  Assert.IsTrue(TPathKeys.IsInside('/repo', '/'));
  Assert.IsFalse(TPathKeys.IsInside('C:\', 'C:\'));
end;

procedure TPathKeysTests.NothingIsInsideEmptyFolder;
begin
  Assert.IsFalse(TPathKeys.IsInside('C:\Main.pas', ''));
  Assert.IsFalse(TPathKeys.IsInside('\Main.pas', ' '));
  Assert.IsFalse(TPathKeys.IsInside('', 'C:\'));
end;

procedure TPathKeysTests.SameAgreesWithKeyOf;
var
  mLeft, mRight: string;
begin
  for mLeft in cPaths do
  begin
    for mRight in cPaths do
    begin
      Assert.AreEqual(TPathKeys.KeyOf(mLeft) = TPathKeys.KeyOf(mRight), TPathKeys.Same(mLeft, mRight),
        '[' + mLeft + '] und [' + mRight + ']');
    end;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TPathKeysTests);

end.
