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
    /// <summary>Zwei Rahmen aus dem Vorfahr (inherited) mit gleich benannten Kindern: ohne Änderung keine Zeile, eine
    /// Änderung nennt den Rahmen.</summary>
    [Test]
    procedure InheritedFramesKeepTheirChildren;
    /// <summary>Rahmen in einem Rahmen mit gleich benannten Kindern.</summary>
    [Test]
    procedure NestedFramesKeepTheirChildren;
    /// <summary>Umbenannter Rahmen: Seine Kinder bleiben zugeordnet, auch ohne eigene Eigenschaften.</summary>
    [Test]
    procedure RenamedFrameKeepsItsChildren;
    /// <summary>Umbenannter Rahmen mit vertauschten Werten: Der Name der Kinder zählt, nicht die
    /// Ähnlichkeit.</summary>
    [Test]
    procedure RenamedFrameMatchesChildrenByName;
    /// <summary>Verschoben gilt auch, wenn ein geerbter Rahmen eine gleichnamige Komponente trägt.</summary>
    [Test]
    procedure MovesNextToAFrameWithTheSameName;
    /// <summary>Objekte ohne Namen: Ein entferntes verschiebt die übrigen nicht, die Reihenfolge zählt nicht.</summary>
    [Test]
    procedure NamelessObjectsKeepTheirPartner;
    /// <summary>Stark geänderte Objekte ohne Namen bleiben eine geänderte Komponente.</summary>
    [Test]
    procedure ChangedNamelessObjectIsNotReplaced;
    /// <summary>Gleitkommawerte aus dem Designer (binär) gegen dieselben als Text.</summary>
    [Test]
    procedure ComparesBinaryFloatsWithText;
    /// <summary>Große Ganzzahlen werden nicht als Gleitkommawert verglichen.</summary>
    [Test]
    procedure KeepsLargeIntegersApart;
    /// <summary>Leere Kollektion auf nur einer Seite (Columns = &lt;&gt;).</summary>
    [Test]
    procedure ReportsEmptiedCollection;
    /// <summary>Neuer Kollektionseintrag nennt Binärdaten mit ihrer Größe, auch in inneren Kollektionen.</summary>
    [Test]
    procedure NewItemShowsDataSizes;
    /// <summary>Neuer Eintrag nach einem, der mit einem Ereignis endet.</summary>
    [Test]
    procedure NewItemIsNoEvent;
    /// <summary>Umlaute stehen lesbar in den Werten, Listen mit einer Zeile je Eintrag.</summary>
    [Test]
    procedure ShowsReadableValues;
    /// <summary>Umlaute in Komponentennamen.</summary>
    [Test]
    procedure ReadsUnicodeNames;
    /// <summary>40 Bilder je 50 KB mit neuem Namen und Inhalt.</summary>
    [Test]
    [Category('Benchmark')]
    procedure ReplacedImagesStayFast;
    /// <summary>1000 ausgetauschte Beschriftungen.</summary>
    [Test]
    [Category('Benchmark')]
    procedure ReplacedLabelsStayFast;
  end;

implementation

uses
  System.SysUtils,
  System.Diagnostics,
  Atlas.Common.Dfm.Contract,
  Atlas.Common.Dfm.BinaryForm,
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

/// <summary>AForm mit AInner als Inhalt eines Formulars Form1.</summary>
function Form(const AInner: string): string;
begin
  Result := 'object Form1: TForm1'#13#10 + AInner + 'end'#13#10;
end;

/// <summary>Geerbtes Formular mit zwei Rahmen des Vorfahren, in jedem Edit1 mit eigener Breite.</summary>
function InheritedFrames(const AFirst, ASecond: string): string;
const
  cFrame = '  inherited %s: TKundenFrame'#13#10 +
    '    inherited Edit1: TEdit'#13#10 + '      Width = %s'#13#10 + '    end'#13#10 + '  end'#13#10;
begin
  Result := 'inherited Form2: TForm2'#13#10 + Format(cFrame, ['Frame1', AFirst]) + Format(cFrame, ['Frame2', ASecond]) +
    'end'#13#10;
end;

procedure TFormCompareTests.InheritedFramesKeepTheirChildren;
begin
  Assert.AreEqual('', Compared(InheritedFrames('100', '200'), InheritedFrames('100', '200')));
  Assert.AreEqual('PropertyChanged Frame1.Edit1 Width 100->111',
    Compared(InheritedFrames('100', '200'), InheritedFrames('111', '200')));
  Assert.AreEqual('PropertyChanged Frame2.Edit1 Width 200->222',
    Compared(InheritedFrames('100', '200'), InheritedFrames('100', '222')));
end;

procedure TFormCompareTests.NestedFramesKeepTheirChildren;
const
  cInner = '  inline FrameA: TFrameA'#13#10 +
    '    inherited Button1: TButton'#13#10 + '      Caption = ''A'''#13#10 + '    end'#13#10 +
    '    inherited FrameB: TFrameB'#13#10 +
    '      inherited Button1: TButton'#13#10 + '        Caption = ''B'''#13#10 + '      end'#13#10 +
    '    end'#13#10 + '  end'#13#10;
begin
  Assert.AreEqual('', Compared(Form(cInner), Form(cInner)));
  Assert.AreEqual('PropertyChanged FrameA.FrameB.Button1 Caption ''B''->''C''',
    Compared(Form(cInner), Form(StringReplace(cInner, '''B''', '''C''', []))));
  Assert.AreEqual('PropertyChanged FrameA.Button1 Caption ''A''->''C''',
    Compared(Form(cInner), Form(StringReplace(cInner, '''A''', '''C''', []))));
end;

procedure TFormCompareTests.RenamedFrameKeepsItsChildren;
const
  cInner = '  inline Frame1: TKundenFrame'#13#10 + '    Left = 8'#13#10 + '    Top = 8'#13#10 +
    '    inherited Panel1: TPanel'#13#10 +
    '      inherited Edit1: TEdit'#13#10 + '        Width = 100'#13#10 + '      end'#13#10 +
    '    end'#13#10 + '  end'#13#10;
begin
  Assert.AreEqual('Renamed KundenRahmen Frame1->KundenRahmen',
    Compared(Form(cInner), Form(StringReplace(cInner, 'Frame1', 'KundenRahmen', []))));
end;

procedure TFormCompareTests.RenamedFrameMatchesChildrenByName;
const
  cInner = '  inline %s: TKundenFrame'#13#10 + '    Left = 8'#13#10 +
    '    inherited Edit1: TEdit'#13#10 + '      Width = %s'#13#10 + '    end'#13#10 +
    '    inherited Edit2: TEdit'#13#10 + '      Width = %s'#13#10 + '    end'#13#10 +
    '  end'#13#10;
begin
  Assert.AreEqual('Renamed KundenRahmen Frame1->KundenRahmen|' +
    'PropertyChanged KundenRahmen.Edit1 Width 100->200|PropertyChanged KundenRahmen.Edit2 Width 200->100',
    Compared(Form(Format(cInner, ['Frame1', '100', '200'])), Form(Format(cInner, ['KundenRahmen', '200', '100']))));
end;

procedure TFormCompareTests.MovesNextToAFrameWithTheSameName;
const
  cFrame = '  inherited Frame1: TKundenFrame'#13#10 + '    inherited Edit1: TEdit'#13#10 + '    end'#13#10 +
    '  end'#13#10;
  cEdit = '    object Edit1: TEdit'#13#10 + '    end'#13#10;
  cPanels = '  object Panel1: TPanel'#13#10 + '%s' + '  end'#13#10 + '  object Panel2: TPanel'#13#10 + '%s' +
    '  end'#13#10;
begin
  Assert.AreEqual('Moved Panel2.Edit1 Panel1->Panel2',
    Compared(Form(cFrame + Format(cPanels, [cEdit, ''])), Form(cFrame + Format(cPanels, ['', cEdit]))));
end;

/// <summary>Beschriftung ohne Namen; Breite und Höhe sind bei allen gleich.</summary>
function NamelessLabel(const ALeft, ACaption: string): string;
begin
  Result := '  object TLabel'#13#10 + '    Left = ' + ALeft + #13#10 + '    Width = 50'#13#10 +
    '    Height = 13'#13#10 + '    Caption = ''' + ACaption + ''''#13#10 + '  end'#13#10;
end;

procedure TFormCompareTests.NamelessObjectsKeepTheirPartner;
var
  mA, mB, mC: string;
begin
  mA := NamelessLabel('1', 'A');
  mB := NamelessLabel('2', 'B');
  mC := NamelessLabel('3', 'C');
  Assert.AreEqual('Removed Form1.TLabel[0]', Compared(Form(mA + mB + mC), Form(mB + mC)));
  Assert.AreEqual('Added Form1.TLabel[0]', Compared(Form(mB + mC), Form(mA + mB + mC)));
  Assert.AreEqual('', Compared(Form(mA + mB + mC), Form(mC + mB + mA)));
end;

procedure TFormCompareTests.ChangedNamelessObjectIsNotReplaced;
const
  cOld = '  object TLabel'#13#10 + '    Left = 1'#13#10 + '    Caption = ''A'''#13#10 + '  end'#13#10;
  cNew = '  object TLabel'#13#10 + '    Left = 2'#13#10 + '    Caption = ''B'''#13#10 + '  end'#13#10;
begin
  Assert.AreEqual('PropertyChanged Form1.TLabel[0] Left 1->2|PropertyChanged Form1.TLabel[0] Caption ''A''->''B''',
    Compared(Form(cOld), Form(cNew)));
end;

/// <summary>Umgewandeltes binäres Formular Form1 mit Button1 und der Eigenschaft Position.X = AValue (Typbyte und
/// Bytes), wie es der Server vergleicht.</summary>
function BinaryPosition(const AValue: TBytes): string;
begin
  Assert.IsTrue(TDfmBinary.ToText(TEncoding.ASCII.GetBytes('TPF0') + S('TForm1') + S('Form1') + TBytes.Create(0) +
    S('TButton') + S('Button1') + S('Position.X') + AValue + TBytes.Create(0, 0, 0), Result));
end;

/// <summary>Dasselbe Formular als Text mit Position.X = AValue.</summary>
function TextPosition(const AValue: string): string;
begin
  Result := Form('  object Button1: TButton'#13#10 + '    Position.X = ' + AValue + #13#10 + '  end'#13#10);
end;

procedure TFormCompareTests.ComparesBinaryFloatsWithText;
const
  cName = 'PropertyChanged Button1 Position.X ';
var
  mExtended, mDouble: string;
begin
  // 24 als Extended: 0,75 * 2^5; Double(Single(10,3)), wie FMX es aus einem Single speichert.
  mExtended := BinaryPosition(TBytes.Create(5, 0, 0, 0, 0, 0, 0, 0, $C0, $03, $40));
  mDouble := BinaryPosition(TBytes.Create(21, 0, 0, 0, $A0, $99, $99, $24, $40));
  Assert.AreEqual('', Compared(TextPosition('24.000000000000000000'), mExtended));
  Assert.AreEqual('', Compared(TextPosition('24'), mExtended));
  Assert.AreEqual(cName + '25.000000000000000000->24.000000000000000000',
    Compared(TextPosition('25.000000000000000000'), mExtended));
  Assert.AreEqual('', Compared(TextPosition('10.300000190734860000'), mDouble));
  Assert.AreEqual(1, Integer(Length(TFormCompare.Compare(TextPosition('10.300000190735000000'), mDouble))));
end;

procedure TFormCompareTests.KeepsLargeIntegersApart;
begin
  Assert.AreEqual('PropertyChanged Form1 Tag 9007199254740993->9007199254740992',
    Compared(Form('  Tag = 9007199254740993'#13#10), Form('  Tag = 9007199254740992'#13#10)));
end;

procedure TFormCompareTests.ReportsEmptiedCollection;
const
  cGrid = 'inherited Form2: TForm2'#13#10 + '  inherited Grid: TDBGrid'#13#10 + '%s' + '  end'#13#10 + 'end'#13#10;
var
  mWithout, mEmpty: string;
begin
  mWithout := Format(cGrid, ['']);
  mEmpty := Format(cGrid, ['    Columns = <>'#13#10]);
  Assert.AreEqual('PropertyAdded Grid Columns -><>', Compared(mWithout, mEmpty));
  Assert.AreEqual('PropertyRemoved Grid Columns <>->', Compared(mEmpty, mWithout));
end;

procedure TFormCompareTests.NewItemShowsDataSizes;
const
  cImages = '  object Images: TImageCollection'#13#10 + '    Images = <%s>'#13#10 + '  end'#13#10;
  cItem = #13#10 + '      item'#13#10 + '        Name = ''b'''#13#10 + '        SourceImages = <'#13#10 +
    '          item'#13#10 + '            Image.Data = {'#13#10 + '              00112233}'#13#10 +
    '          end'#13#10 +
    '          item'#13#10 + '            Image.Data = {FF}'#13#10 + '          end>'#13#10 + '      end';
begin
  Assert.AreEqual('PropertyAdded Images Images[0] ->' +
    'Name = ''b''; SourceImages = <Image.Data = {4}, Image.Data = {1}>',
    Compared(Form(Format(cImages, [''])), Form(Format(cImages, [cItem]))));
end;

procedure TFormCompareTests.NewItemIsNoEvent;
const
  cActions = '  Actions = <'#13#10 + '    item'#13#10 + '      Name = ''A'''#13#10 + '      OnAction = ActA'#13#10 +
    '    end%s>'#13#10;
  cItem = #13#10 + '    item'#13#10 + '      Name = ''B'''#13#10 + '    end';
var
  mChange: TFormChange;
begin
  mChange := OnlyChange(Form(Format(cActions, [''])), Form(Format(cActions, [cItem])));
  Assert.AreEqual('PropertyAdded Form1 Actions[1] ->Name = ''B''', Describe(mChange));
  Assert.IsFalse(mChange.IsEvent);
end;

procedure TFormCompareTests.ShowsReadableValues;
const
  cItems = '  Items.Strings = ('#13#10 + '    ''L''#246''schen'''#13#10 + '    ''zwei'')'#13#10;
begin
  Assert.AreEqual('PropertyChanged Form1 Caption ''Gr' + #$00F6#$00DF + 'e''->''L' + #$00F6 + 'schen''',
    Compared(Form('  Caption = ''Gr''#246#223''e'''#13#10), Form('  Caption = ''L''#246''schen'''#13#10)));
  Assert.AreEqual('PropertyChanged Form1 Caption ''''->''A''',
    Compared(Form('  Caption = '''''#13#10), Form('  Caption = ''A'''#13#10)));
  Assert.AreEqual('PropertyRemoved Form1 Items.Strings ('#13#10'''L' + #$00F6 + 'schen'''#13#10'''zwei'')->',
    Compared(Form(cItems), Form('')));
end;

procedure TFormCompareTests.ReadsUnicodeNames;
var
  mForm, mName: string;
  mChanges: TArray<TFormChange>;
begin
  mName := 'btnL' + #$00F6 + 'schen';
  mForm := Form('  object ' + mName + ': TButton'#13#10 + '    Left = 1'#13#10 + '  end'#13#10);
  Assert.IsTrue(TFormCompare.TryCompare(mForm, StringReplace(mForm, 'Left = 1', 'Left = 2', []), mChanges), 'lesbar');
  Assert.AreEqual(1, Integer(Length(mChanges)));
  Assert.AreEqual('PropertyChanged ' + mName + ' Left 1->2', Describe(mChanges[0]));
end;

/// <summary>ACount Komponenten der Klasse AType, APrefix vor Nummer und Eigenschaften AProperties (mit %d für die
/// Nummer).</summary>
function Repeated(ACount: Integer; const APrefix, AType, AProperties: string): string;
var
  mParts: TArray<string>;
  mIndex: Integer;
begin
  SetLength(mParts, ACount);
  for mIndex := 0 to High(mParts) do
  begin
    mParts[mIndex] := '  object ' + APrefix + IntToStr(mIndex) + ': ' + AType + #13#10 +
      StringReplace(AProperties, '%d', IntToStr(mIndex), [rfReplaceAll]) + '  end'#13#10;
  end;
  Result := Form(string.Join('', mParts));
end;

procedure TFormCompareTests.ReplacedImagesStayFast;
const
  cCount = 40;
  cLimitMs = 3000;
var
  mOld, mNew: string;
  mWatch: TStopwatch;
begin
  mOld := Repeated(cCount, 'Alt', 'TImage', '    Picture.Data = {' + StringOfChar(Char('A'), 100000) + '%d}'#13#10);
  mNew := Repeated(cCount, 'Neu', 'TImage', '    Picture.Data = {' + StringOfChar(Char('B'), 100000) + '%d}'#13#10);
  mWatch := TStopwatch.StartNew;
  Assert.AreEqual(2 * cCount, Integer(Length(TFormCompare.Compare(mOld, mNew))));
  Assert.IsTrue(mWatch.ElapsedMilliseconds < cLimitMs, IntToStr(mWatch.ElapsedMilliseconds) + ' ms');
end;

procedure TFormCompareTests.ReplacedLabelsStayFast;
const
  cCount = 1000;
  cLimitMs = 3000;
var
  mOld, mNew: string;
  mWatch: TStopwatch;
begin
  mOld := Repeated(cCount, 'Alt', 'TLabel', '    Left = %d'#13#10 + '    Top = 1%d'#13#10 + '    Width = 31'#13#10 +
    '    Height = 13'#13#10 + '    Caption = ''Alt %d'''#13#10);
  mNew := Repeated(cCount, 'Neu', 'TLabel', '    Left = -1%d'#13#10 + '    Top = -2%d'#13#10 + '    Width = 31'#13#10 +
    '    Height = 13'#13#10 + '    Caption = ''Neu %d'''#13#10);
  mWatch := TStopwatch.StartNew;
  Assert.AreEqual(2 * cCount, Integer(Length(TFormCompare.Compare(mOld, mNew))));
  Assert.IsTrue(mWatch.ElapsedMilliseconds < cLimitMs, IntToStr(mWatch.ElapsedMilliseconds) + ' ms');
end;

end.
