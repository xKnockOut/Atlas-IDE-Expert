unit Atlas.Common.Dfm.Tests;

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TDfmTests = class
  public
    [Test]
    procedure ParsesObjectTree;
    [Test]
    procedure ParsesValuesOfAllKinds;
    /// <summary>#1235: Langen String schreibt Delphi ab der Zeile nach "=" ('Bla'#123 + …); kein Fehler.</summary>
    [Test]
    procedure ReadsValueOnNextLine;
    /// <summary>Unicode-Bezeichner als Komponenten-, Klassen- und Eigenschaftsname; ein Zeichencode endet vor dem
    /// Umlaut.</summary>
    [Test]
    procedure ReadsUnicodeNames;
    [Test]
    procedure MarksEvents;
    [Test]
    procedure ReportsErrorsAndContinues;
    [Test]
    procedure RecognizesFormFiles;
    [Test]
    procedure BuildsSymbolsAndFolding;
    /// <summary>Einträge einer Kollektion sind namenlos; die Suche findet die Komponente Item (#4605).</summary>
    [Test]
    procedure FindsComponentNamedItem;
    /// <summary>Zehntausende geöffnete Klammern oder Kollektionen melden einen Fehler statt den Stapel
    /// zu sprengen (#4605).</summary>
    [Test]
    procedure StopsAtExtremeNesting;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  System.JSON,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Dfm.Contract,
  Atlas.Common.Dfm.Parser,
  Lsp.Internals.FormFiles;

const
  cForm =
    'object Form1: TForm1'#10 +                     // 0
    '  Left = 0'#10 +                               // 1
    '  Caption = ''Hallo'''#10 +                    // 2
    '  Font.Name = ''Segoe'' + #39'' UI'''#10 +       // 3
    '  Anchors = [akLeft, akTop]'#10 +              // 4
    '  OnCreate = FormCreate'#10 +                  // 5
    '  object Button1: TButton'#10 +                // 6
    '    Caption = ''OK'''#10 +                     // 7
    '    OnClick = Button1Click'#10 +               // 8
    '  end'#10 +                                    // 9
    '  object Grid: TStringGrid'#10 +               // 10
    '    Columns = <'#10 +                          // 11
    '      item'#10 +                               // 12
    '        Width = 20'#10 +                       // 13
    '      end>'#10 +                               // 14
    '    Data = {'#10 +                             // 15
    '      0102}'#10 +                              // 16
    '  end'#10 +                                    // 17
    'end';                                          // 18

{ TDfmTests }

procedure TDfmTests.ParsesObjectTree;
var
  mDocument: TDfmDocument;
begin
  mDocument := TDfmParser.Parse(cForm);
  try
    Assert.IsNotNull(mDocument.Root);
    Assert.AreEqual('Form1', mDocument.Root.Name);
    Assert.AreEqual('TForm1', mDocument.Root.TypeName);
    Assert.AreEqual(2, Integer(mDocument.Root.Children.Count));
    Assert.AreEqual('Button1', mDocument.Root.Children[0].Name);
    Assert.AreEqual('TStringGrid', mDocument.Root.Children[1].TypeName);
    Assert.AreEqual(6, mDocument.Root.Children[0].Range.StartPos.Line);
    Assert.AreEqual(9, mDocument.Root.Children[0].Range.EndPos.Line);
    Assert.AreEqual(0, Integer(Length(mDocument.Errors)));
  finally
    mDocument.Free;
  end;
end;

procedure TDfmTests.ParsesValuesOfAllKinds;
var
  mDocument: TDfmDocument;
  mItem: TDfmProperty;
  mNames: string;
begin
  mDocument := TDfmParser.Parse(cForm);
  try
    mNames := '';
    for mItem in mDocument.Root.Properties do
    begin
      mNames := mNames + mItem.Name + ';';
    end;
    Assert.AreEqual('Left;Caption;Font.Name;Anchors;OnCreate;', mNames);
    Assert.AreEqual('0', mDocument.Root.Properties[0].Value);
    Assert.AreEqual('[akLeft, akTop]', mDocument.Root.Properties[3].Value);
    mNames := '';
    for mItem in mDocument.Root.Children[1].Properties do
    begin
      mNames := mNames + mItem.Name + ';';
    end;
    Assert.AreEqual('Columns;Data;', mNames);
  finally
    mDocument.Free;
  end;
end;

procedure TDfmTests.ReadsValueOnNextLine;
var
  mDocument: TDfmDocument;
begin
  mDocument := TDfmParser.Parse(
    'object Form1: TForm1'#13#10 +
    '  Hint = '#13#10 +
    '    ''Bla''#123''Bla'' +'#13#10 +
    '    ''weiter'''#13#10 +
    '  Caption = ''Bla''#123''Bla'''#13#10 +
    '  Left = 0'#13#10 +
    'end'#13#10);
  try
    Assert.AreEqual(0, Integer(Length(mDocument.Errors)), 'kein „Property oder end erwartet“');
    Assert.AreEqual(3, Integer(Length(mDocument.Root.Properties)));
    Assert.AreEqual('''Bla''#123''Bla'' +'#13#10'    ''weiter''', mDocument.Root.Properties[0].Value);
    Assert.AreEqual(2, mDocument.Root.Properties[0].ValueRange.StartPos.Line, 'Wert beginnt in der nächsten Zeile');
    Assert.AreEqual('''Bla''#123''Bla''', mDocument.Root.Properties[1].Value);
    Assert.AreEqual('Left', mDocument.Root.Properties[2].Name);
  finally
    mDocument.Free;
  end;
end;

procedure TDfmTests.ReadsUnicodeNames;
var
  mDocument: TDfmDocument;
  mButton: TDfmObject;
begin
  mDocument := TDfmParser.Parse('object Form1: TForm1'#13#10 +
    '  object btnL' + #$00F6 + 'schen: TKn' + #$00F6 + 'pfchen'#13#10 +
    '    ' + #$00DC + 'berschrift = ''A''#13'#13#10 +
    '    OnClick = L' + #$00F6 + 'schenClick'#13#10 +
    '  end'#13#10 +
    'end'#13#10);
  try
    Assert.AreEqual(0, Integer(Length(mDocument.Errors)));
    mButton := mDocument.Root.Children[0];
    Assert.AreEqual('btnL' + #$00F6 + 'schen', mButton.Name);
    Assert.AreEqual('TKn' + #$00F6 + 'pfchen', mButton.TypeName);
    Assert.AreEqual(#$00DC + 'berschrift', mButton.Properties[0].Name);
    Assert.AreEqual('L' + #$00F6 + 'schenClick', mButton.Properties[1].Value);
  finally
    mDocument.Free;
  end;
end;

procedure TDfmTests.MarksEvents;
var
  mDocument: TDfmDocument;
begin
  mDocument := TDfmParser.Parse(cForm);
  try
    Assert.IsTrue(mDocument.Root.Properties[4].IsEvent);
    Assert.IsFalse(mDocument.Root.Properties[1].IsEvent);
    // Ereignisse von Datenmengen ohne On (#856); Wörter wie Online oder Afterglow zählen nicht.
    Assert.IsTrue(TDfmProperty.IsEventName('BeforePost'));
    Assert.IsTrue(TDfmProperty.IsEventName('AfterScroll'));
    Assert.IsTrue(TDfmProperty.IsEventName('OnCalcFields'));
    Assert.IsFalse(TDfmProperty.IsEventName('Online'));
    Assert.IsFalse(TDfmProperty.IsEventName('Afterglow'));
    Assert.IsFalse(TDfmProperty.IsEventName('Before'));
    Assert.AreEqual('Button1Click', mDocument.Root.Children[0].Properties[1].Value);
    Assert.AreEqual(8, mDocument.Root.Children[0].Properties[1].ValueRange.StartPos.Line);
  finally
    mDocument.Free;
  end;
end;

procedure TDfmTests.ReportsErrorsAndContinues;
var
  mDocument: TDfmDocument;
begin
  mDocument := TDfmParser.Parse(
    'object Form1: TForm1'#10 +
    '  ??? kaputt'#10 +
    '  object Button1: TButton'#10 +
    '  end'#10 +
    'end');
  try
    Assert.IsTrue(Length(mDocument.Errors) > 0);
    Assert.AreEqual(1, mDocument.Errors[0].Position.Line);
    Assert.AreEqual(1, Integer(mDocument.Root.Children.Count));
  finally
    mDocument.Free;
  end;
end;

procedure TDfmTests.RecognizesFormFiles;
begin
  Assert.IsTrue(TDfmParser.IsFormFile('C:\P\Unit1.dfm'));
  Assert.IsTrue(TDfmParser.IsFormFile('file:///c%3A/P/Main.FMX'));
  Assert.IsFalse(TDfmParser.IsFormFile('C:\P\Unit1.pas'));
end;

procedure TDfmTests.BuildsSymbolsAndFolding;
var
  mDocument: TDfmDocument;
  mSymbols, mFolding: TJSONArray;
  mName: string;
begin
  mDocument := TDfmParser.Parse(cForm);
  try
    mSymbols := TLspFormFiles.BuildSymbols(mDocument);
    try
      Assert.AreEqual(1, Integer(mSymbols.Count));
      // Gliederung zeigt Name und Typ, wie der Objektinspektor.
      mName := (mSymbols.Items[0] as TJSONObject).GetValue<string>('name');
      Assert.AreEqual('Form1: TForm1', mName);
      Assert.IsTrue(Pos('Button1', mSymbols.ToJSON) > 0);
      Assert.IsTrue(Pos('Button1Click', mSymbols.ToJSON) > 0);
    finally
      mSymbols.Free;
    end;
    mFolding := TLspFormFiles.BuildFoldingRanges(mDocument);
    try
      Assert.IsTrue(mFolding.Count >= 3);
    finally
      mFolding.Free;
    end;
  finally
    mDocument.Free;
  end;
end;

procedure TDfmTests.FindsComponentNamedItem;
var
  mDocument: TDfmDocument;
  mEntry: TDfmObject;
begin
  mDocument := TDfmParser.Parse(
    'object Form1: TForm1'#10 +
    '  object Grid: TStringGrid'#10 +
    '    Columns = <'#10 +
    '      item'#10 +
    '        Width = 20'#10 +
    '      end>'#10 +
    '  end'#10 +
    '  object Item: TButton'#10 +
    '  end'#10 +
    'end');
  try
    Assert.AreEqual(0, Integer(Length(mDocument.Errors)));
    Assert.AreEqual('TButton', mDocument.Root.FindNamed('Item').TypeName);
    mEntry := mDocument.Root.Children[0].Children[0];
    Assert.AreEqual('', mEntry.Name);
    Assert.AreEqual('item', mEntry.DisplayName);
    Assert.AreEqual(3, mEntry.NameRange.StartPos.Line);
    Assert.AreEqual('Grid', mDocument.Root.Children[0].DisplayName);
  finally
    mDocument.Free;
  end;
end;

/// <summary>APart ACount-mal hintereinander.</summary>
function Repeated(const APart: string; ACount: Integer): string;
var
  mBuilder: TStringBuilder;
  mIndex: Integer;
begin
  mBuilder := TStringBuilder.Create;
  try
    for mIndex := 1 to ACount do
    begin
      mBuilder.Append(APart);
    end;
    Result := mBuilder.ToString;
  finally
    mBuilder.Free;
  end;
end;

procedure TDfmTests.StopsAtExtremeNesting;
var
  mValue: string;
  mDocument: TDfmDocument;
begin
  for mValue in TArray<string>.Create(Repeated('(', 200000), Repeated('<item A = ', 100000)) do
  begin
    mDocument := TDfmParser.Parse('object Form1: TForm1'#10'  Liste = ' + mValue);
    try
      Assert.IsTrue(Length(mDocument.Errors) > 0);
      Assert.AreEqual('Zu tief verschachtelt', mDocument.Errors[0].Message);
    finally
      mDocument.Free;
    end;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDfmTests);

end.
