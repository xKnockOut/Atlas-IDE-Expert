unit Lsp.Internals.Definition.Forms.Tests;

// Sprünge aus einem Formular in die Unit daneben (#44, #87).

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TDefinitionFormsTests = class
  public
    [Test]
    procedure FindsInnermostObject;
    [Test]
    procedure JumpsFromEventToImplementation;
    [Test]
    procedure JumpsFromPlatformViewToUnit;
    [Test]
    procedure JumpsFromComponentToField;
    [Test]
    procedure JumpsFromFormToClass;
    [Test]
    procedure NoJumpWithoutUnit;
    /// <summary>#44: Ein Handler, der nur in der Vorfahrklasse steht, ergibt in einer inherited-DFM kein
    /// falsches Ziel (auch nicht eine gleichnamige Methode einer anderen Klasse der Unit).</summary>
    [Test]
    procedure InheritedHandlerHasNoWrongTarget;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Dfm.Contract,
  Atlas.Common.Dfm.Parser,
  Lsp.Internals.Definition.Forms;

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

  cFormUnit =
    'unit Unit1;'#10 +                              // 0
    'interface'#10 +                                // 1
    'type'#10 +                                     // 2
    '  TForm1 = class(TForm)'#10 +                  // 3
    '    Button1: TButton;'#10 +                    // 4
    '    procedure Button1Click(Sender: TObject);'#10 + // 5
    '  end;'#10 +                                   // 6
    'implementation'#10 +                           // 7
    'procedure TForm1.Button1Click(Sender: TObject);'#10 + // 8
    'begin'#10 +                                    // 9
    'end;'#10 +                                     // 10
    'end.';                                         // 11

function Position(ALine, ACharacter: Integer): TTextPosition;
begin
  Result.Line := ALine;
  Result.Character := ACharacter;
end;

function ReadUnit(const AFileName: string; out AText: string): Boolean;
begin
  Result := SameText(ExtractFileName(AFileName), 'Unit1.pas');
  if Result then
  begin
    AText := cFormUnit;
  end;
end;

const
  cInheritedForm =
    'inherited Form2: TForm2'#10 +                  // 0
    '  inherited Button1: TButton'#10 +             // 1
    '    OnClick = Button1Click'#10 +               // 2
    '  end'#10 +                                    // 3
    '  object Button2: TButton'#10 +                // 4
    '    OnClick = Button2Click'#10 +               // 5
    '  end'#10 +                                    // 6
    'end'#10;
  cInheritedUnit =
    'unit Unit2;'#10 +                              // 0
    'interface'#10 +                                // 1
    'uses Unit1;'#10 +                              // 2
    'type'#10 +                                     // 3
    '  TForm2 = class(TForm1)'#10 +                 // 4
    '    Button2: TButton;'#10 +                    // 5
    '    procedure Button2Click(Sender: TObject);'#10 + // 6
    '  end;'#10 +                                   // 7
    '  THelfer = class'#10 +                        // 8
    '    procedure Button1Click(Sender: TObject);'#10 + // 9
    '  end;'#10 +                                   // 10
    'implementation'#10 +                           // 11
    'procedure TForm2.Button2Click(Sender: TObject);'#10 + // 12
    'begin'#10 +                                    // 13
    'end;'#10 +                                     // 14
    'procedure THelfer.Button1Click(Sender: TObject);'#10 + // 15
    'begin'#10 +                                    // 16
    'end;'#10 +                                     // 17
    'end.'#10;

function ReadInheritedUnit(const AFileName: string; out AText: string): Boolean;
begin
  Result := SameText(ExtractFileName(AFileName), 'Unit2.pas');
  if Result then
  begin
    AText := cInheritedUnit;
  end;
end;

function NoUnit(const AFileName: string; out AText: string): Boolean;
begin
  AText := '';
  Result := False;
end;

{ TDefinitionFormsTests }

procedure TDefinitionFormsTests.FindsInnermostObject;
var
  mDocument: TDfmDocument;
begin
  mDocument := TDfmParser.Parse(cForm);
  try
    Assert.AreEqual('Button1', TDfmNavigation.ObjectAt(mDocument, Position(7, 6)).Name);
    Assert.AreEqual('Form1', TDfmNavigation.ObjectAt(mDocument, Position(2, 4)).Name);
  finally
    mDocument.Free;
  end;
end;

procedure TDefinitionFormsTests.JumpsFromEventToImplementation;
var
  mTargets: TArray<TDfmTarget>;
begin
  mTargets := TDfmNavigation.Targets(cForm, 'C:\P\Unit1.dfm', Position(8, 16), ReadUnit);
  Assert.AreEqual(1, Integer(Length(mTargets)));
  Assert.AreEqual('C:\P\Unit1.pas', mTargets[0].FileName);
  Assert.AreEqual(8, mTargets[0].SelectionRange.StartPos.Line);
end;

procedure TDefinitionFormsTests.JumpsFromPlatformViewToUnit;
var
  mTargets: TArray<TDfmTarget>;
begin
  // Abnahme #87: F12 auf einen Handler in Unit1.Windows.fmx springt in Unit1.pas, nicht Unit1.Windows.pas.
  mTargets := TDfmNavigation.Targets(cForm, 'C:\P\Unit1.Windows.fmx', Position(8, 16), ReadUnit);
  Assert.AreEqual(1, Integer(Length(mTargets)));
  Assert.AreEqual('C:\P\Unit1.pas', mTargets[0].FileName);
  Assert.AreEqual(8, mTargets[0].SelectionRange.StartPos.Line);
  mTargets := TDfmNavigation.Targets(cForm, 'C:\P\Unit1.Android.fmx', Position(8, 16), ReadUnit);
  Assert.AreEqual(1, Integer(Length(mTargets)));
  Assert.AreEqual('C:\P\Unit1.pas', mTargets[0].FileName);
end;

procedure TDefinitionFormsTests.JumpsFromComponentToField;
var
  mTargets: TArray<TDfmTarget>;
begin
  mTargets := TDfmNavigation.Targets(cForm, 'C:\P\Unit1.dfm', Position(6, 10), ReadUnit);
  Assert.AreEqual(1, Integer(Length(mTargets)));
  Assert.AreEqual(4, mTargets[0].SelectionRange.StartPos.Line);
end;

procedure TDefinitionFormsTests.JumpsFromFormToClass;
var
  mTargets: TArray<TDfmTarget>;
begin
  mTargets := TDfmNavigation.Targets(cForm, 'C:\P\Unit1.dfm', Position(0, 8), ReadUnit);
  Assert.AreEqual(1, Integer(Length(mTargets)));
  Assert.AreEqual(3, mTargets[0].SelectionRange.StartPos.Line);
end;

procedure TDefinitionFormsTests.NoJumpWithoutUnit;
begin
  Assert.AreEqual(0, Integer(Length(TDfmNavigation.Targets(cForm, 'C:\P\Unit1.dfm', Position(8, 16), NoUnit))));
  // Auf einem gewöhnlichen Wert gibt es kein Ziel.
  Assert.AreEqual(0, Integer(Length(TDfmNavigation.Targets(cForm, 'C:\P\Unit1.dfm', Position(1, 9), ReadUnit))));
end;

procedure TDefinitionFormsTests.InheritedHandlerHasNoWrongTarget;
var
  mTargets: TArray<TDfmTarget>;
begin
  // Button1Click gehört zu TForm1 (Vorfahr, andere Unit); THelfer.Button1Click ist nicht gemeint.
  mTargets := TDfmNavigation.Targets(cInheritedForm, 'C:\P\Unit2.dfm', Position(2, 16), ReadInheritedUnit);
  Assert.AreEqual(0, Integer(Length(mTargets)));
  // Der eigene Handler der abgeleiteten Klasse wird gefunden, die Implementierung gewinnt.
  mTargets := TDfmNavigation.Targets(cInheritedForm, 'C:\P\Unit2.dfm', Position(5, 16), ReadInheritedUnit);
  Assert.AreEqual(1, Integer(Length(mTargets)));
  Assert.AreEqual('C:\P\Unit2.pas', mTargets[0].FileName);
  Assert.AreEqual(12, mTargets[0].SelectionRange.StartPos.Line);
end;

initialization
  TDUnitX.RegisterTestFixture(TDefinitionFormsTests);

end.
