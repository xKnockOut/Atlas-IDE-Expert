/// <summary>Austausch des Formularvergleichs mit dem Server (#2583): Argumente, Antwort, Pfad im Designer und Fassungen
/// als Text.</summary>
unit Atlas.IDE.VersionControl.FormCompare.Providers.Comparison.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.VersionControl.FormCompare.Contract;

const
  /// <summary>Beispielantwort des Servers, auch für die Tests der Darstellung.</summary>
  cFormComparisonAnswer = '{"changes":[' +
    '{"kind":"added","component":"btnErneut","type":"TButton","object":"object","parent":"KundenFrame"},' +
    '{"kind":"propertyChanged","component":"lvKunden","type":"TListView","object":"object","parent":"KundenFrame",' +
    '"property":"OnSelectItem","old":"lvKundenClick","new":"lvKundenSelectItem","event":true},' +
    '{"kind":"propertyChanged","component":"pnlOben","type":"TPanel","object":"inherited","parent":"KundenFrame",' +
    '"property":"Left","old":"8","new":"16","position":true},' +
    '{"kind":"propertyChanged","component":"pnlOben","type":"TPanel","object":"inherited","parent":"KundenFrame",' +
    '"property":"Caption","old":"''Oben''","new":"''Kopf''"},' +
    '{"kind":"propertyAdded","component":"pnlOben","type":"TPanel","object":"inherited","parent":"KundenFrame",' +
    '"property":"Width","new":"200","position":true},' +
    '{"kind":"propertyChanged","component":"edtName","type":"TEdit","object":"object","parent":"pnlOben",' +
    '"property":"Top","old":"3","new":"5","position":true},' +
    '{"kind":"propertyChanged","component":"imgLogo","type":"TImage","object":"object","parent":"pnlOben",' +
    '"property":"Picture.Data","data":true,"oldSize":12288,"newSize":9216},' +
    '{"kind":"removed","component":"lblAlt","type":"TLabel","object":"object","parent":"KundenFrame"}]}';

type
  /// <summary>TAtlasFormComparison über IAtlasFormComparison.</summary>
  [TestFixture]
  [Category('Atlas.IDE.VersionControl')]
  TAtlasFormComparisonTests = class
  private
    FComparison: IAtlasFormComparison;
  public
    /// <summary>Neuer Austausch je Test.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Gibt ihn frei.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Der Befehl, den der Server kennt.</summary>
    [Test]
    procedure NamesTheCommand;
    /// <summary>Beide Fassungen gehen als Base64 ohne Umbruch an den Server.</summary>
    [Test]
    procedure ArgumentsCarryBothVersionsAsBase64;
    /// <summary>Art, Eltern, Merkmale und Größen kommen aus der Antwort.</summary>
    [Test]
    procedure ReadsChangesOfTheServer;
    /// <summary>Leere und fehlerhafte Antworten sind kein Ergebnis; „unreadable“ meldet nur der Server.</summary>
    [Test]
    procedure BrokenAnswerIsNoResult;
    /// <summary>Eine entfernte Komponente hat keinen Pfad im Designer, das Formular einen leeren.</summary>
    [Test]
    procedure RemovedComponentsAreNotInTheDesigner;
    /// <summary>Text und binäres Formular als Text; ein abgeschnittenes nennt den Grund statt eines Texts.</summary>
    [Test]
    procedure TextOfBinaryAndBrokenForms;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.VersionControl.FormCompare.Providers.Comparison;

{ TAtlasFormComparisonTests }

procedure TAtlasFormComparisonTests.Setup;
begin
  FComparison := TAtlasFormComparison.Create;
end;

procedure TAtlasFormComparisonTests.TearDown;
begin
  FComparison := nil;
end;

procedure TAtlasFormComparisonTests.NamesTheCommand;
begin
  Assert.AreEqual('atlas.server.compareForms', FComparison.Command);
end;

procedure TAtlasFormComparisonTests.ArgumentsCarryBothVersionsAsBase64;
begin
  Assert.AreEqual('[{"old":"QWx0","new":""}]', FComparison.Arguments(TBytes.Create($41, $6C, $74), nil));
  // Länger als eine Zeile von MIME: trotzdem ohne Umbruch.
  Assert.IsFalse(FComparison.Arguments(TEncoding.ASCII.GetBytes(StringOfChar(Char('a'), 200)), nil).Contains(
    '\n'));
end;

procedure TAtlasFormComparisonTests.ReadsChangesOfTheServer;
var
  mChanges: TAtlasFormChanges;
begin
  Assert.IsTrue(FComparison.Parse(cFormComparisonAnswer, mChanges));
  Assert.AreEqual(8, Integer(Length(mChanges)));
  Assert.IsTrue(mChanges[0].Kind = TAtlasFormChangeKind.Added);
  Assert.AreEqual('KundenFrame', mChanges[0].Parent);
  Assert.AreEqual('OnSelectItem', mChanges[1].PropertyName);
  Assert.IsTrue(mChanges[2].IsPosition and mChanges[2].IsInherited);
  Assert.IsTrue(mChanges[4].Kind = TAtlasFormChangeKind.PropertyAdded);
  Assert.AreEqual(Int64(12288), mChanges[6].OldSize);
  Assert.IsTrue(mChanges[7].Kind = TAtlasFormChangeKind.Removed);
end;

procedure TAtlasFormComparisonTests.BrokenAnswerIsNoResult;
var
  mChanges: TAtlasFormChanges;
begin
  Assert.IsFalse(FComparison.Parse('', mChanges));
  Assert.IsFalse(FComparison.Parse('{"error":"x"}', mChanges));
  Assert.IsTrue(FComparison.Parse('{"changes":[]}', mChanges));
  Assert.IsFalse(FComparison.IsUnreadable('{"changes":[]}'));
  Assert.IsFalse(FComparison.IsUnreadable(''));
  Assert.IsTrue(FComparison.IsUnreadable('{"changes":[],"unreadable":true}'));
  Assert.AreEqual(0, Integer(Length(mChanges)));
end;

procedure TAtlasFormComparisonTests.RemovedComponentsAreNotInTheDesigner;
var
  mChanges: TAtlasFormChanges;
  mChange: TAtlasFormChange;
  mPath: string;
begin
  Assert.IsTrue(FComparison.Parse(cFormComparisonAnswer, mChanges));
  Assert.IsFalse(FComparison.DesignerPath(mChanges[7], mPath), 'lblAlt ist entfernt');
  Assert.IsTrue(FComparison.DesignerPath(mChanges[0], mPath));
  Assert.AreEqual('btnErneut', mPath);
  mChange := Default(TAtlasFormChange);
  mChange.Kind := TAtlasFormChangeKind.PropertyChanged;
  mChange.Component := 'Memo1';
  Assert.IsTrue(FComparison.DesignerPath(mChange, mPath), 'Formular ohne Eltern');
  Assert.AreEqual('', mPath);
end;

procedure TAtlasFormComparisonTests.TextOfBinaryAndBrokenForms;
const
  cBinary = 'TPF0'#6'TForm1'#5'Form1'#7'Caption'#6#3'Alt'#0#0;
var
  mBytes: TBytes;
  mText, mReason: string;
begin
  Assert.IsTrue(FComparison.TryText(TEncoding.UTF8.GetBytes('object Form1'), mText, mReason));
  Assert.AreEqual('object Form1', mText);
  Assert.AreEqual('', mReason);
  // BOM, dahinter ANSI: „Ä“ allein ist kein UTF-8.
  mBytes := TEncoding.UTF8.GetPreamble + TBytes.Create(Ord('o'), $C4, Ord('b'));
  Assert.IsTrue(FComparison.TryText(mBytes, mText, mReason), 'BOM und ANSI');
  // Welches Zeichen daraus wird, hängt an der Codepage des Rechners.
  Assert.AreEqual(3, Integer(Length(mText)));
  Assert.IsTrue(mText.StartsWith('o') and mText.EndsWith('b'), mText);
  Assert.IsTrue(FComparison.TryText(TEncoding.UTF8.GetPreamble + TEncoding.UTF8.GetBytes('Ä'), mText, mReason));
  Assert.AreEqual('Ä', mText);
  mBytes := TEncoding.ASCII.GetBytes(cBinary);
  Assert.IsTrue(FComparison.TryText(mBytes, mText, mReason));
  Assert.IsTrue(mText.Contains('Caption = ''Alt'''), mText);
  Assert.IsFalse(FComparison.TryText(Copy(mBytes, 0, 20), mText, mReason));
  Assert.AreEqual('', mText);
  Assert.AreNotEqual('', mReason);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasFormComparisonTests);

end.
