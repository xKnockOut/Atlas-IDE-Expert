/// <summary>Satz der XMLDoc in Zeilen: Umbruch, gekürzte Namen, Spalten und Abstände ohne den Aufbau der
/// Abschnitte.</summary>
/// <remarks>Was im Fenster steht, prüft Atlas.Plugin.Documentation.Tests über TAtlasDocTypeset; hier geht es um
/// TLayoutBuilder selbst, mit acht Pixeln je Zeichen.</remarks>
unit Atlas.Plugin.Documentation.Typeset.Layout.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Documentation.Layout,
  Atlas.Plugin.Documentation.Typeset.Layout;

type
  /// <summary>Ein TLayoutBuilder mit 80 Pixeln Breite, also zehn Zeichen je Zeile.</summary>
  [TestFixture]
  TLayoutBuilderTests = class
  private
    /// <summary>Geprüfter Satz.</summary>
    FBuilder: TLayoutBuilder;
    /// <summary>Texte der Stücke in Zeile AIndex, hintereinander.</summary>
    function LineText(AIndex: Integer): string;
    /// <summary>Setzt AText als Text in der UI-Schrift.</summary>
    procedure Add(const AText: string);
  public
    /// <summary>Satz anlegen.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Satz freigeben.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Umbruch an Wortgrenzen.</summary>
    [Test]
    procedure WrapsAtWords;
    /// <summary>Ein Wort, das breiter ist als die Zeile, bricht an Zeichen um.</summary>
    [Test]
    procedure SplitsTooWideWords;
    /// <summary>Vor der ersten Zeile steht kein Abstand, danach gilt der größte verlangte.</summary>
    [Test]
    procedure LargestGapWinsExceptBeforeTheFirstLine;
    /// <summary>Ein Name in einer Namensspalte wird gekürzt statt umbrochen, die letzte Spalte füllt den Rest.
    /// </summary>
    [Test]
    procedure ColumnsClipNamesAndFillTheRest;
    /// <summary>Ein Link in einer Spalte behält sein Ziel, auch wenn es vorher schon Links gab.</summary>
    [Test]
    procedure ColumnsKeepLinks;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Documentation.Contract;

const
  cCharWidth = 8;

function UiFace: TAtlasDocFace;
begin
  Result := TAtlasDocFace.Create(TAtlasDocFont.UI);
end;

{ TLayoutBuilderTests }

procedure TLayoutBuilderTests.Setup;
begin
  FBuilder := TLayoutBuilder.Create(10 * cCharWidth, TAtlasDocMetrics.Create(16, 17, 1),
    function(const AText: string; const AFace: TAtlasDocFace): Integer
    begin
      Result := cCharWidth * Length(AText);
    end);
end;

procedure TLayoutBuilderTests.TearDown;
begin
  FreeAndNil(FBuilder);
end;

function TLayoutBuilderTests.LineText(AIndex: Integer): string;
var
  mSpan: TAtlasDocSpan;
begin
  Result := '';
  for mSpan in FBuilder.Lines[AIndex].Spans do
  begin
    Result := Result + mSpan.Text;
  end;
end;

procedure TLayoutBuilderTests.Add(const AText: string);
begin
  FBuilder.AddWords(AText, UiFace, TAtlasDocColor.Text);
end;

procedure TLayoutBuilderTests.WrapsAtWords;
begin
  Add('eins zwei drei');
  Assert.AreEqual(2, FBuilder.LineCount);
  Assert.AreEqual('eins zwei ', LineText(0));
  Assert.AreEqual('drei', LineText(1));
  Assert.AreEqual(4 * cCharWidth, FBuilder.X);
end;

procedure TLayoutBuilderTests.SplitsTooWideWords;
begin
  Add('abcdefghijklm');
  Assert.AreEqual(2, FBuilder.LineCount);
  Assert.AreEqual('abcdefghij', LineText(0));
  Assert.AreEqual('klm', LineText(1));
end;

procedure TLayoutBuilderTests.LargestGapWinsExceptBeforeTheFirstLine;
begin
  FBuilder.Gap(9);
  Add('a');
  FBuilder.Gap(3);
  FBuilder.Gap(7);
  FBuilder.Gap(5);
  Add('b');
  Assert.AreEqual(0, FBuilder.Lines[0].GapBefore);
  Assert.AreEqual(7, FBuilder.Lines[1].GapBefore);
end;

procedure TLayoutBuilderTests.ColumnsClipNamesAndFillTheRest;
var
  mName, mText: TDocCell;
begin
  mName := TDocCell.OfName('Langer', UiFace, TAtlasDocColor.Accent);
  mText := TDocCell.OfText('abc de', UiFace, TAtlasDocColor.Text);
  FBuilder.Columns([mName, mText], [4 * cCharWidth]);
  Assert.AreEqual(2, FBuilder.LineCount, 'nur der Text bricht um');
  Assert.AreEqual('Lan…', FBuilder.Lines[0].Spans[0].Text);
  Assert.AreEqual(0, FBuilder.Lines[0].Spans[0].Left);
  Assert.IsTrue(FBuilder.Lines[0].Spans[1].Left > 4 * cCharWidth, 'Abstand zwischen den Spalten');
  Assert.AreEqual('de', LineText(1));
end;

procedure TLayoutBuilderTests.ColumnsKeepLinks;
var
  mLink: TAtlasDocLink;
  mCell: TDocCell;
begin
  mLink := Default(TAtlasDocLink);
  mLink.Kind := TAtlasDocLinkKind.Url;
  mLink.Url := 'https://example.invalid/vorher';
  FBuilder.AddLink(mLink);
  mCell := TDocCell.OfText('hier', UiFace, TAtlasDocColor.Accent);
  mLink.Url := 'https://example.invalid/spalte';
  mCell.HasLink := True;
  mCell.Link := mLink;
  FBuilder.Columns([mCell], nil);
  Assert.AreEqual('https://example.invalid/spalte', FBuilder.Links[FBuilder.Lines[0].Spans[0].Link].Url);
end;

initialization
  TDUnitX.RegisterTestFixture(TLayoutBuilderTests);

end.
