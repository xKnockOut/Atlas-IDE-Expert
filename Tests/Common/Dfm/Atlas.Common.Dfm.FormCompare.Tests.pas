unit Atlas.Common.Dfm.FormCompare.Tests;

// Tests für den Vergleich zweier Fassungen einer Formulardatei nach Komponenten (#2583).

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TFormCompareTests = class
  public
    /// <summary>Gleiche Fassungen ergeben keine Änderung.</summary>
    [Test]
    procedure IdenticalFormsHaveNoChanges;
    /// <summary>Neue und entfernte Komponenten mit Klasse.</summary>
    [Test]
    procedure DetectsAddedAndRemovedComponents;
    /// <summary>Umsortierte Objekte ohne inhaltliche Änderung zählen nicht.</summary>
    [Test]
    procedure IgnoresReorderedObjects;
    /// <summary>Gleiche Klasse, gleiche Eltern, ähnliche Eigenschaften, anderer Name: umbenannt.</summary>
    [Test]
    procedure DetectsRenamedComponent;
    /// <summary>Ohne ähnliche Eigenschaften bleiben entfernt und neu zwei Zeilen.</summary>
    [Test]
    procedure KeepsRemovedAndAddedWhenUnsure;
    /// <summary>Komponente in andere Eltern verschoben.</summary>
    [Test]
    procedure DetectsMoveToOtherParent;
    /// <summary>Eigenschaften vorher/nachher, auch neue und entfernte; Ereignisse markiert.</summary>
    [Test]
    procedure ReportsPropertiesBeforeAndAfter;
    /// <summary>Left, Top, Width, Height, Explicit* sind Positionen.</summary>
    [Test]
    procedure MarksPositionProperties;
    /// <summary>Kollektionen je Eintrag: Columns[1].Width, neuer Eintrag Columns[2].</summary>
    [Test]
    procedure ComparesCollectionItemsByIndex;
    /// <summary>Binärdaten als geändert mit Größe statt Hex.</summary>
    [Test]
    procedure ReportsBinaryDataBySize;
    /// <summary>Binäre Formulardatei (TPF0) wird wie Text verglichen.</summary>
    [Test]
    procedure ComparesBinaryFormWithText;
    /// <summary>Geerbte Objekte behalten ihre Art; Wechsel object → inherited ist eine Änderung.</summary>
    [Test]
    procedure KeepsInheritedObjects;
    /// <summary>Objekte in Inline-Frames tragen den Rahmen im Namen und werden je Rahmen verglichen.</summary>
    [Test]
    procedure QualifiesInlineFrameChildren;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Dfm.Contract,
  Atlas.Common.Dfm.FormCompare;

const
  cKindNames: array[TFormChangeKind] of string = ('Added', 'Removed', 'Renamed', 'Moved', 'TypeChanged',
    'PropertyAdded', 'PropertyRemoved', 'PropertyChanged');

  cBase = 'object Form1: TForm1'#13#10 +
    '  Caption = ''Kunden'''#13#10 +
    '  object Panel1: TPanel'#13#10 +
    '    Left = 8'#13#10 +
    '    Caption = ''Oben'''#13#10 +
    '    object Edit1: TEdit'#13#10 +
    '      Left = 16'#13#10 +
    '      Text = ''Name'''#13#10 +
    '      TabOrder = 0'#13#10 +
    '    end'#13#10 +
    '  end'#13#10 +
    '  object Button1: TButton'#13#10 +
    '    Caption = ''OK'''#13#10 +
    '    OnClick = Button1Click'#13#10 +
    '  end'#13#10 +
    'end'#13#10;

/// <summary>Eine Änderung als kurze Zeile: Art Komponente [Eigenschaft] [vorher->nachher].</summary>
function Describe(const AChange: TFormChange): string;
begin
  Result := cKindNames[AChange.Kind] + ' ' + AChange.Component;
  if AChange.PropertyName <> '' then
  begin
    Result := Result + ' ' + AChange.PropertyName;
  end;
  if (AChange.OldValue <> '') or (AChange.NewValue <> '') then
  begin
    Result := Result + ' ' + AChange.OldValue + '->' + AChange.NewValue;
  end;
end;

/// <summary>Alle Änderungen von AOld nach ANew als Zeilen, mit | verbunden.</summary>
function Compared(const AOld, ANew: string): string;
var
  mChanges: TArray<string>;
  mChange: TFormChange;
begin
  mChanges := nil;
  for mChange in TFormCompare.Compare(AOld, ANew) do
  begin
    mChanges := mChanges + [Describe(mChange)];
  end;
  Result := string.Join('|', mChanges);
end;

/// <summary>Einzige Änderung von AOld nach ANew; prüft, dass es genau eine gibt.</summary>
function OnlyChange(const AOld, ANew: string): TFormChange;
var
  mChanges: TArray<TFormChange>;
begin
  mChanges := TFormCompare.Compare(AOld, ANew);
  Assert.AreEqual(1, Integer(Length(mChanges)), Compared(AOld, ANew));
  Result := mChanges[0];
end;

/// <summary>Kurzer String mit Längenbyte (binäres Formular).</summary>
function S(const AText: string): TBytes;
begin
  Result := TBytes.Create(Length(AText)) + TEncoding.ASCII.GetBytes(AText);
end;

/// <summary>Bytes als Text, ein Zeichen je Byte, wie aus TFileEncoding.</summary>
function Decoded(const ABytes: TBytes): string;
var
  mIndex: Integer;
begin
  Result := '';
  for mIndex := 0 to High(ABytes) do
  begin
    Result := Result + Char(ABytes[mIndex]);
  end;
end;

{ TFormCompareTests }

procedure TFormCompareTests.IdenticalFormsHaveNoChanges;
begin
  Assert.AreEqual('', Compared(cBase, cBase));
  Assert.AreEqual('', Compared(cBase, StringReplace(cBase, #13#10, #10, [rfReplaceAll])));
end;

procedure TFormCompareTests.DetectsAddedAndRemovedComponents;
var
  mNew: string;
  mChange: TFormChange;
begin
  mNew := StringReplace(cBase, '  object Button1: TButton'#13#10 + '    Caption = ''OK'''#13#10 +
    '    OnClick = Button1Click'#13#10 + '  end'#13#10,
    '  object Label1: TLabel'#13#10 + '  end'#13#10, []);
  Assert.AreEqual('Added Label1|Removed Button1', Compared(cBase, mNew));
  mChange := TFormCompare.Compare(cBase, mNew)[0];
  Assert.AreEqual('TLabel', mChange.TypeName);
  Assert.AreEqual('Form1', mChange.Parent);
end;

procedure TFormCompareTests.IgnoresReorderedObjects;
const
  cOld = 'object Form1: TForm1'#13#10 +
    '  object A: TPanel'#13#10 + '    Left = 1'#13#10 + '  end'#13#10 +
    '  object B: TPanel'#13#10 + '    Left = 2'#13#10 + '  end'#13#10 +
    'end'#13#10;
  cNew = 'object Form1: TForm1'#13#10 +
    '  object B: TPanel'#13#10 + '    Left = 2'#13#10 + '  end'#13#10 +
    '  object A: TPanel'#13#10 + '    Left = 1'#13#10 + '  end'#13#10 +
    'end'#13#10;
begin
  Assert.AreEqual('', Compared(cOld, cNew));
end;

procedure TFormCompareTests.DetectsRenamedComponent;
var
  mNew: string;
begin
  mNew := StringReplace(cBase, 'Button1: TButton', 'btnOk: TButton', []);
  Assert.AreEqual('Renamed btnOk Button1->btnOk', Compared(cBase, mNew));
  mNew := StringReplace(mNew, '''OK''', '''Ja''', []);
  Assert.AreEqual('Renamed btnOk Button1->btnOk|PropertyChanged btnOk Caption ''OK''->''Ja''',
    Compared(cBase, mNew));
end;

procedure TFormCompareTests.KeepsRemovedAndAddedWhenUnsure;
var
  mNew: string;
begin
  mNew := StringReplace(cBase, 'Button1: TButton'#13#10 + '    Caption = ''OK'''#13#10 +
    '    OnClick = Button1Click', 'btnHilfe: TButton'#13#10 + '    Caption = ''Hilfe'''#13#10 +
    '    OnClick = btnHilfeClick', []);
  Assert.AreEqual('Added btnHilfe|Removed Button1', Compared(cBase, mNew));
end;

procedure TFormCompareTests.DetectsMoveToOtherParent;
const
  cOld = 'object Form1: TForm1'#13#10 +
    '  object Panel1: TPanel'#13#10 + '    object Edit1: TEdit'#13#10 + '    end'#13#10 + '  end'#13#10 +
    '  object Panel2: TPanel'#13#10 + '  end'#13#10 +
    'end'#13#10;
  cNew = 'object Form1: TForm1'#13#10 +
    '  object Panel1: TPanel'#13#10 + '  end'#13#10 +
    '  object Panel2: TPanel'#13#10 + '    object Edit1: TEdit'#13#10 + '    end'#13#10 + '  end'#13#10 +
    'end'#13#10;
begin
  Assert.AreEqual('Moved Edit1 Panel1->Panel2', Compared(cOld, cNew));
end;

procedure TFormCompareTests.ReportsPropertiesBeforeAndAfter;
var
  mNew: string;
  mChanges: TArray<TFormChange>;
begin
  mNew := StringReplace(cBase, 'OnClick = Button1Click', 'OnClick = OkClick', []);
  mNew := StringReplace(mNew, '      TabOrder = 0'#13#10, '      ReadOnly = True'#13#10, []);
  Assert.AreEqual('PropertyAdded Edit1 ReadOnly ->True|PropertyRemoved Edit1 TabOrder 0->|' +
    'PropertyChanged Button1 OnClick Button1Click->OkClick', Compared(cBase, mNew));
  mChanges := TFormCompare.Compare(cBase, mNew);
  Assert.IsFalse(mChanges[0].IsEvent);
  Assert.IsTrue(mChanges[2].IsEvent);
end;

procedure TFormCompareTests.MarksPositionProperties;
var
  mChange: TFormChange;
begin
  mChange := OnlyChange(cBase, StringReplace(cBase, 'Left = 16', 'Left = 24', []));
  Assert.AreEqual('PropertyChanged Edit1 Left 16->24', Describe(mChange));
  Assert.IsTrue(mChange.IsPosition);
  mChange := OnlyChange(cBase, StringReplace(cBase, '''Name''', '''Vorname''', []));
  Assert.IsFalse(mChange.IsPosition);
  mChange := OnlyChange(cBase, StringReplace(cBase, '      Left = 16'#13#10,
    '      Left = 16'#13#10'      ExplicitWidth = 90'#13#10, []));
  Assert.IsTrue(mChange.IsPosition);
end;

procedure TFormCompareTests.ComparesCollectionItemsByIndex;
const
  cOld = 'object Form1: TForm1'#13#10 +
    '  object lvKunden: TListView'#13#10 +
    '    Columns = <'#13#10 +
    '      item'#13#10 + '        Caption = ''Name'''#13#10 + '        Width = 80'#13#10 + '      end'#13#10 +
    '      item'#13#10 + '        Caption = ''Ort'''#13#10 + '        Width = 80'#13#10 + '      end>'#13#10 +
    '    ViewStyle = vsReport'#13#10 +
    '  end'#13#10 +
    'end'#13#10;
var
  mNew: string;
begin
  mNew := StringReplace(cOld, '''Ort'''#13#10 + '        Width = 80', '''Ort'''#13#10 + '        Width = 120', []);
  Assert.AreEqual('PropertyChanged lvKunden Columns[1].Width 80->120', Compared(cOld, mNew));
  mNew := StringReplace(mNew, '      end>', '      end'#13#10 + '      item'#13#10 +
    '        Caption = ''PLZ'''#13#10 + '      end>', []);
  Assert.AreEqual('PropertyChanged lvKunden Columns[1].Width 80->120|' +
    'PropertyAdded lvKunden Columns[2] ->Caption = ''PLZ''', Compared(cOld, mNew));
  Assert.AreEqual('PropertyChanged lvKunden Columns[1].Width 120->80|' +
    'PropertyRemoved lvKunden Columns[2] Caption = ''PLZ''->', Compared(mNew, cOld));
end;

procedure TFormCompareTests.ReportsBinaryDataBySize;
const
  cOld = 'object Form1: TForm1'#13#10 +
    '  object imgLogo: TImage'#13#10 +
    '    Picture.Data = {'#13#10 + '      0A544269746D6170'#13#10 + '      00112233}'#13#10 +
    '  end'#13#10 +
    'end'#13#10;
var
  mChange: TFormChange;
begin
  Assert.AreEqual('', Compared(cOld, StringReplace(cOld, '0A544269746D6170'#13#10 + '      00112233',
    '0A544269746D617000112233', [])));
  mChange := OnlyChange(cOld, StringReplace(cOld, '00112233}', '0011}', []));
  Assert.AreEqual('PropertyChanged imgLogo Picture.Data', Describe(mChange));
  Assert.IsTrue(mChange.IsData);
  Assert.AreEqual(12, mChange.OldDataSize);
  Assert.AreEqual(10, mChange.NewDataSize);
end;

procedure TFormCompareTests.ComparesBinaryFormWithText;
const
  cText = 'object Form1: TForm1'#13#10 +
    '  Width = 300'#13#10 +
    '  object Button1: TButton'#13#10 + '    OnClick = Button1Click'#13#10 + '  end'#13#10 +
    'end'#13#10;
var
  mBinary: string;
begin
  mBinary := Decoded(TEncoding.ASCII.GetBytes('TPF0') + S('TForm1') + S('Form1') +
    S('Width') + TBytes.Create(3, $2C, $01) + TBytes.Create(0) +
    S('TButton') + S('Button1') + S('OnClick') + TBytes.Create(7) + S('Button1Click') + TBytes.Create(0, 0) +
    TBytes.Create(0));
  Assert.AreEqual('', Compared(cText, mBinary));
  Assert.AreEqual('PropertyChanged Form1 Width 200->300',
    Compared(StringReplace(cText, '300', '200', []), mBinary));
end;

procedure TFormCompareTests.KeepsInheritedObjects;
const
  cOld = 'inherited Form2: TForm2'#13#10 +
    '  inherited Panel1: TPanel'#13#10 + '    Caption = ''A'''#13#10 + '  end'#13#10 +
    '  object Edit1: TEdit'#13#10 + '  end'#13#10 +
    'end'#13#10;
var
  mChange: TFormChange;
begin
  mChange := OnlyChange(cOld, StringReplace(cOld, '''A''', '''B''', []));
  Assert.AreEqual('PropertyChanged Panel1 Caption ''A''->''B''', Describe(mChange));
  Assert.AreEqual(Integer(Ord(TDfmObjectKind.Inherited_)), Integer(Ord(mChange.ObjectKind)));
  mChange := OnlyChange(cOld, StringReplace(cOld, 'object Edit1', 'inherited Edit1', []));
  Assert.AreEqual('TypeChanged Edit1 object TEdit->inherited TEdit', Describe(mChange));
end;

procedure TFormCompareTests.QualifiesInlineFrameChildren;
const
  cOld = 'object Form1: TForm1'#13#10 +
    '  inline Frame1: TKundenFrame'#13#10 +
    '    inherited Button1: TButton'#13#10 + '      Caption = ''A'''#13#10 + '    end'#13#10 +
    '  end'#13#10 +
    '  inline Frame2: TKundenFrame'#13#10 +
    '    inherited Button1: TButton'#13#10 + '      Caption = ''A'''#13#10 + '    end'#13#10 +
    '  end'#13#10 +
    'end'#13#10;
var
  mNew: string;
  mChange: TFormChange;
begin
  mNew := StringReplace(cOld, 'Frame2: TKundenFrame'#13#10 + '    inherited Button1: TButton'#13#10 +
    '      Caption = ''A''', 'Frame2: TKundenFrame'#13#10 + '    inherited Button1: TButton'#13#10 +
    '      Caption = ''B''', []);
  mChange := OnlyChange(cOld, mNew);
  Assert.AreEqual('PropertyChanged Frame2.Button1 Caption ''A''->''B''', Describe(mChange));
  mChange := OnlyChange(cOld, StringReplace(cOld, '  inline Frame2: TKundenFrame'#13#10 +
    '    inherited Button1: TButton'#13#10 + '      Caption = ''A'''#13#10 + '    end'#13#10 + '  end'#13#10, '', []));
  Assert.AreEqual('Removed Frame2', Describe(mChange));
  Assert.AreEqual(Integer(Ord(TDfmObjectKind.Inline_)), Integer(Ord(mChange.ObjectKind)));
end;

end.
