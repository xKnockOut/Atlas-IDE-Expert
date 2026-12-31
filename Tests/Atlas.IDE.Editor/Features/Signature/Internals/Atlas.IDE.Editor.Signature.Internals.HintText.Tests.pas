unit Atlas.IDE.Editor.Signature.Internals.HintText.Tests;

// Texte und Maße des Parameter-Hints ohne Fenster: Name und Beschreibung des Parameters, Pfadzeile, Umbruch, Lage und
// Sprachausgabe.

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Localization.Strings;

type
  [TestFixture]
  [Category('Atlas.IDE.Editor')]
  TAtlasSignatureHintTextTests = class
  private
    FSaved: TAtlasLanguage;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure ParameterDocNamesParameterAndDefault;
    [Test]
    procedure ParameterDocWithoutTextIsUndocumented;
    [Test]
    procedure ParameterDocJoinsLines;
    [Test]
    procedure NoParameterDocOutsideTheSignature;
    [Test]
    procedure SummaryIsTheFirstParagraphInOneLine;
    [Test]
    procedure CrumbShowsThreeLevels;
    [Test]
    procedure CrumbMarksUnknownNames;
    [Test]
    procedure BoundsBelowOrAboveTheLine;
    [Test]
    procedure BoundsChangeSideWithoutRoom;
    [Test]
    procedure BoundsStayInsideAtTheRight;
    [Test]
    procedure LabelBreaksBehindSemicolons;
    [Test]
    procedure FollowingLinesAreIndented;
    [Test]
    procedure LongParameterStaysInOneLine;
    [Test]
    procedure SpokenNamesSignatureAndParameter;
    [Test]
    procedure SpokenAddsPlaceholderAndValues;
  end;

implementation

uses
  System.SysUtils,
  System.Types,
  Atlas.IDE.Editor.Signature.Contract,
  Atlas.IDE.Editor.Signature.Internals.HintText;

const
  cLabel = 'procedure Add(const S: string = ''x''; Index: Integer)';

/// <summary>Eine Überladung cLabel mit zwei Parametern; ADocumentation gehört zum ersten.</summary>
function AddHelp(const ADocumentation: string): TAtlasSignatureHelp;
begin
  Result := Default(TAtlasSignatureHelp);
  SetLength(Result.Signatures, 1);
  Result.Signatures[0].Label_ := cLabel;
  SetLength(Result.Signatures[0].Parameters, 2);
  Result.Signatures[0].Parameters[0].Start := Pos('const', cLabel) - 1;
  Result.Signatures[0].Parameters[0].Stop := Pos(';', cLabel) - 1;
  Result.Signatures[0].Parameters[0].Documentation := ADocumentation;
  Result.Signatures[0].Parameters[1].Start := Pos('Index', cLabel) - 1;
  Result.Signatures[0].Parameters[1].Stop := Pos(')', cLabel) - 1;
end;

function SummaryOf(const ADocumentation: string): string;
var
  mHelp: TAtlasSignatureHelp;
begin
  mHelp := AddHelp('');
  mHelp.Signatures[0].Documentation := ADocumentation;
  Result := TAtlasSignatureHintText.Summary(mHelp, 0);
end;

/// <summary>Zeilen von ALabel bei 10 Bildpunkten je Zeichen, jede mit | am Ende.</summary>
function Lines(const ALabel: string; AAvailable, AIndent: Integer): string;
var
  mWidth: TAtlasSignatureSpanWidth;
  mLine: TPoint;
begin
  mWidth :=
    function(AStart, AStop: Integer): Integer
    begin
      Result := (AStop - AStart) * 10;
    end;
  Result := '';
  for mLine in TAtlasSignatureHintText.LabelLines(ALabel, AAvailable, AIndent, mWidth) do
  begin
    Result := Result + Copy(ALabel, mLine.X + 1, mLine.Y - mLine.X) + '|';
  end;
end;

function Crumbs(const AOuter, ACallName: string): string;
begin
  Result := string.Join(',', TAtlasSignatureHintText.CrumbParts(AOuter.Split([',']), ACallName));
end;

{ TAtlasSignatureHintTextTests }

procedure TAtlasSignatureHintTextTests.Setup;
begin
  FSaved := TAtlasStrings.Language;
  TAtlasStrings.Language := TAtlasLanguage.German;
end;

procedure TAtlasSignatureHintTextTests.TearDown;
begin
  TAtlasStrings.Language := FSaved;
end;

procedure TAtlasSignatureHintTextTests.ParameterDocNamesParameterAndDefault;
var
  mDoc: TAtlasSignatureParameterDoc;
begin
  mDoc := TAtlasSignatureHintText.ParameterDoc(AddHelp('Der Text'), 0, 0);
  Assert.IsTrue(mDoc.Found);
  Assert.IsTrue(mDoc.Documented);
  Assert.AreEqual('S', mDoc.Name, 'ohne const, Typ und Standardwert');
  Assert.AreEqual('Der Text · optional, Standard ''x''', mDoc.Text);
  mDoc := TAtlasSignatureHintText.ParameterDoc(AddHelp('Der Text'), 0, 1);
  Assert.AreEqual('Index', mDoc.Name);
end;

procedure TAtlasSignatureHintTextTests.ParameterDocWithoutTextIsUndocumented;
var
  mDoc: TAtlasSignatureParameterDoc;
begin
  mDoc := TAtlasSignatureHintText.ParameterDoc(AddHelp(''), 0, 1);
  Assert.IsTrue(mDoc.Found);
  Assert.IsFalse(mDoc.Documented);
  Assert.AreEqual(TAtlasStrings.Text(TAtlasTextId.DocUndocumented), mDoc.Text);
end;

procedure TAtlasSignatureHintTextTests.ParameterDocJoinsLines;
var
  mHelp: TAtlasSignatureHelp;
begin
  mHelp := AddHelp('');
  mHelp.Signatures[0].Parameters[1].Documentation := ' Eins'#13#10'zwei'#10;
  Assert.AreEqual('Eins zwei', TAtlasSignatureHintText.ParameterDoc(mHelp, 0, 1).Text);
end;

procedure TAtlasSignatureHintTextTests.NoParameterDocOutsideTheSignature;
begin
  Assert.IsFalse(TAtlasSignatureHintText.ParameterDoc(AddHelp(''), 0, 2).Found, 'zu viele Argumente');
  Assert.IsFalse(TAtlasSignatureHintText.ParameterDoc(AddHelp(''), 0, -1).Found, 'kein aktiver Parameter');
  Assert.IsFalse(TAtlasSignatureHintText.ParameterDoc(AddHelp(''), 1, 0).Found, 'keine solche Überladung');
  Assert.AreEqual('', TAtlasSignatureHintText.ParameterDoc(AddHelp(''), -1, 0).Text);
end;

procedure TAtlasSignatureHintTextTests.SummaryIsTheFirstParagraphInOneLine;
begin
  Assert.AreEqual('Fügt ein. Ganz hinten.', SummaryOf('Fügt ein.'#13#10'Ganz hinten.'#13#10#13#10'Mehr dazu.'));
  Assert.AreEqual('', SummaryOf(''));
  Assert.AreEqual('', TAtlasSignatureHintText.Summary(Default(TAtlasSignatureHelp), 0), 'ohne Überladung');
end;

procedure TAtlasSignatureHintTextTests.CrumbShowsThreeLevels;
begin
  Assert.AreEqual('A,B', Crumbs('A', 'B'));
  Assert.AreEqual('A,B,C', Crumbs('A,B', 'C'));
  Assert.AreEqual('…,B,C,D', Crumbs('A,B,C', 'D'), 'darüber nur …');
end;

procedure TAtlasSignatureHintTextTests.CrumbMarksUnknownNames;
begin
  Assert.AreEqual('…,B,…', Crumbs(',B', ''));
end;

procedure TAtlasSignatureHintTextTests.BoundsBelowOrAboveTheLine;
var
  mLine, mArea, mBounds: TRect;
begin
  mLine := TRect.Create(100, 200, 110, 216);
  mArea := TRect.Create(0, 0, 1000, 800);
  mBounds := TAtlasSignatureHintText.PopupBounds(mLine, mArea, False, 300, 50);
  Assert.IsTrue(mBounds = TRect.Create(100, 218, 400, 268), 'darunter');
  mBounds := TAtlasSignatureHintText.PopupBounds(mLine, mArea, True, 300, 50);
  Assert.IsTrue(mBounds = TRect.Create(100, 148, 400, 198), 'darüber');
end;

procedure TAtlasSignatureHintTextTests.BoundsChangeSideWithoutRoom;
var
  mArea: TRect;
begin
  mArea := TRect.Create(0, 0, 1000, 800);
  Assert.AreEqual(728, TAtlasSignatureHintText.PopupBounds(TRect.Create(100, 780, 110, 796), mArea, False, 300,
    50).Top, 'unten kein Platz');
  Assert.AreEqual(38, TAtlasSignatureHintText.PopupBounds(TRect.Create(100, 20, 110, 36), mArea, True, 300, 50).Top,
    'oben kein Platz');
end;

procedure TAtlasSignatureHintTextTests.BoundsStayInsideAtTheRight;
var
  mLine: TRect;
begin
  mLine := TRect.Create(900, 200, 910, 216);
  Assert.AreEqual(700, TAtlasSignatureHintText.PopupBounds(mLine, TRect.Create(0, 0, 1000, 800), False, 300, 50).Left);
  Assert.AreEqual(800, TAtlasSignatureHintText.PopupBounds(mLine, TRect.Create(800, 0, 1000, 800), False, 300,
    50).Left, 'breiter als die Fläche: links anlegen');
end;

procedure TAtlasSignatureHintTextTests.LabelBreaksBehindSemicolons;
begin
  Assert.AreEqual('P(A; B; C)|', Lines('P(A; B; C)', 100, 0));
  Assert.AreEqual('P(A; B; |C)|', Lines('P(A; B; C)', 90, 0));
  Assert.AreEqual('P(A; |B; |C)|', Lines('P(A; B; C)', 40, 0));
  Assert.AreEqual('|', Lines('', 40, 0), 'eine leere Zeile');
end;

procedure TAtlasSignatureHintTextTests.FollowingLinesAreIndented;
begin
  Assert.AreEqual('P(A; |B; C)|', Lines('P(A; B; C)', 60, 0));
  Assert.AreEqual('P(A; |B; |C)|', Lines('P(A; B; C)', 60, 20), 'Einzug fehlt den Folgezeilen');
end;

procedure TAtlasSignatureHintTextTests.LongParameterStaysInOneLine;
begin
  Assert.AreEqual('P(Lang)|', Lines('P(Lang)', 20, 0));
  Assert.AreEqual('P(Lang; |B)|', Lines('P(Lang; B)', 20, 0));
end;

procedure TAtlasSignatureHintTextTests.SpokenNamesSignatureAndParameter;
begin
  Assert.AreEqual(cLabel + '. ' + TAtlasStrings.Fmt(TAtlasTextId.AccessParameter, [2, 'Index: Integer']),
    TAtlasSignatureHintText.Spoken(AddHelp(''), 0, 1, '', ''));
  Assert.AreEqual(cLabel, TAtlasSignatureHintText.Spoken(AddHelp(''), 0, 2, '', ''), 'ohne aktiven Parameter');
end;

procedure TAtlasSignatureHintTextTests.SpokenAddsPlaceholderAndValues;
begin
  Assert.AreEqual(cLabel + '. Platzhalter. Werte',
    TAtlasSignatureHintText.Spoken(AddHelp(''), 0, 2, 'Platzhalter', 'Werte'));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasSignatureHintTextTests);

end.
