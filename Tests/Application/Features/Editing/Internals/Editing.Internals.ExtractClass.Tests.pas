unit Editing.Internals.ExtractClass.Tests;

// Tests für „Klasse herauslösen“ (#2151): Kandidaten und Vorauswahl ab einem
// Feld, Hinweis „nutzt auch …“, Weiterleitung öffentlicher Methoden und
// Properties, Umschreiben der übrigen Rümpfe, Erzeugen und Freigeben mit und
// ohne Konstruktor und Destruktor, gesperrte Fälle. Jedes Ergebnis parst.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TExtractClassTests = class
  public
    [Test]
    procedure PreselectsFromField;
    [Test]
    procedure ForwardsPublicMembers;
    [Test]
    procedure RewriteCallersAddsProperty;
    [Test]
    procedure CreatesConstructorAndDestructor;
    [Test]
    procedure UsesExistingConstructorAndDestructor;
    [Test]
    procedure AfterConstructionWithAncestor;
    [Test]
    procedure BlockedCandidates;
    [Test]
    procedure RejectsMissingDependency;
    [Test]
    procedure RejectsUseBeforeCreation;
    [Test]
    procedure RejectsBadNames;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.TreeCache,
  Atlas.Common.Pascal.ClassLayout,
  Atlas.Common.Pascal.Destructors,
  Editing.Internals.ExtractClass;

const
  cKunde =
    'unit Kunden;'#10 +                                       // 0
    'interface'#10 +                                          // 1
    'type'#10 +                                               // 2
    '  TKunde = class'#10 +                                   // 3
    '  private'#10 +                                          // 4
    '    FName: string;'#10 +                                 // 5
    '    FStrasse, FPlz, FOrt: string;'#10 +                  // 6
    '    function GetOrt: string;'#10 +                       // 7
    '  public'#10 +                                           // 8
    '    function FormatAdresse: string;'#10 +                // 9
    '    function Anschrift: string;'#10 +                    // 10
    '    procedure Umziehen(const AOrt: string);'#10 +        // 11
    '    property Ort: string read GetOrt;'#10 +              // 12
    '  end;'#10 +                                            // 13
    'implementation'#10 +                                     // 14
    #10 +
    'function TKunde.GetOrt: string;'#10 +
    'begin'#10 +
    '  Result := FOrt;'#10 +
    'end;'#10 +
    #10 +
    'function TKunde.FormatAdresse: string;'#10 +
    'begin'#10 +
    '  Result := FStrasse + '', '' + FPlz + '' '' + FOrt;'#10 +
    'end;'#10 +
    #10 +
    'function TKunde.Anschrift: string;'#10 +
    'begin'#10 +
    '  Result := FName + #10 + FormatAdresse + #10 + Self.FPlz;'#10 +
    'end;'#10 +
    #10 +
    'procedure TKunde.Umziehen(const AOrt: string);'#10 +
    'begin'#10 +
    '  FOrt := AOrt;'#10 +
    'end;'#10 +
    #10 +
    'end.'#10;

function Prepared(const AText: string; ALine: Integer): TExtractClassInfo;
var
  mTree: TSyntaxTree;
  mReason: string;
begin
  mTree := TSyntaxTreeCache.Parse(AText);
  try
    Assert.IsTrue(TExtractClass.Prepare(TClassSource.Create(mTree, AText, ALine), nil, Result, mReason), mReason);
  finally
    mTree.Free;
  end;
end;

function Find(const AInfo: TExtractClassInfo; const AName: string): TExtractClassCandidate;
var
  mItem: TExtractClassCandidate;
begin
  for mItem in AInfo.Candidates do
  begin
    if SameText(mItem.Item.Name, AName) then
    begin
      Exit(mItem);
    end;
  end;
  Assert.Fail('Kein Kandidat ' + AName);
  Result := Default(TExtractClassCandidate);
end;

function Ids(const AInfo: TExtractClassInfo; const ANames: array of string): TArray<Integer>;
var
  mName: string;
begin
  Result := nil;
  for mName in ANames do
  begin
    Result := Result + [Find(AInfo, mName).Item.Id];
  end;
end;

/// <summary>Plan für ANames; AOk: gelingt es? AReason bzw. der neue Text.</summary>
function Planned(const AText: string; ALine: Integer; const ANames: array of string; const AName, AField: string;
  out AResult: string): Boolean;
var
  mTree, mCheck: TSyntaxTree;
  mRequest: TExtractClassRequest;
  mPlan: TExtractClassPlan;
begin
  mTree := TSyntaxTreeCache.Parse(AText);
  try
    mRequest := Default(TExtractClassRequest);
    mRequest.Name := AName;
    mRequest.Field := AField;
    mRequest.Members := Ids(Prepared(AText, ALine), ANames);
    mRequest.SameUnit := True;
    mRequest.FreeStyle := TFreeFieldsStyle.Free;
    Result := TExtractClass.Plan(TClassSource.Create(mTree, AText, ALine), mRequest, nil, mPlan, AResult);
    if Result then
    begin
      AResult := mPlan.Text;
      mCheck := TSyntaxTreeCache.Parse(AResult);
      try
        Assert.AreEqual(0, Integer(Length(mCheck.Diagnostics)), AResult);
      finally
        mCheck.Free;
      end;
      Assert.StartsWith('  ' + AName + ' = class', AResult.Split([#10])[mPlan.NewLine], AResult);
    end;
  finally
    mTree.Free;
  end;
end;

/// <summary>Plan mit „Aufrufer umschreiben“; AKeep bleiben Weiterleitungen. AResult: Grund bzw. neuer Text.
/// </summary>
function PlannedRewrite(const ANames, AKeep: array of string; out AResult: string): Boolean;
var
  mTree: TSyntaxTree;
  mRequest: TExtractClassRequest;
  mPlan: TExtractClassPlan;
  mName: string;
begin
  mTree := TSyntaxTreeCache.Parse(cKunde);
  try
    mRequest := Default(TExtractClassRequest);
    mRequest.Name := 'TKundenAdresse';
    mRequest.Field := 'FAdresse';
    mRequest.Members := Ids(Prepared(cKunde, 6), ANames);
    mRequest.SameUnit := True;
    mRequest.FreeStyle := TFreeFieldsStyle.Free;
    mRequest.RewriteCallers := True;
    for mName in AKeep do
    begin
      mRequest.Keep := mRequest.Keep + [mName];
    end;
    Result := TExtractClass.Plan(TClassSource.Create(mTree, cKunde, 6), mRequest, nil, mPlan, AResult);
    if Result then
    begin
      AResult := mPlan.Text;
      Assert.AreEqual('Adresse', mPlan.Accessor);
    end;
  finally
    mTree.Free;
  end;
end;

procedure TExtractClassTests.PreselectsFromField;
var
  mInfo: TExtractClassInfo;
begin
  mInfo := Prepared(cKunde, 6);
  Assert.AreEqual('TKundeStrasse', mInfo.SuggestedName);
  Assert.AreEqual('FKundeStrasse', mInfo.SuggestedField);
  Assert.IsTrue(Find(mInfo, 'FStrasse').Checked);
  Assert.IsTrue(Find(mInfo, 'FOrt').Checked);
  Assert.IsTrue(Find(mInfo, 'FormatAdresse').Checked);
  Assert.IsTrue(Find(mInfo, 'GetOrt').Checked);
  Assert.IsTrue(Find(mInfo, 'Ort').Checked);
  Assert.IsFalse(Find(mInfo, 'FName').Checked);
  Assert.IsFalse(Find(mInfo, 'Anschrift').Checked);
  Assert.AreEqual('nutzt auch FName', Find(mInfo, 'Anschrift').Note);
  // Umziehen benutzt nur FOrt.
  Assert.IsTrue(Find(mInfo, 'Umziehen').Checked);
  // Auf der Kopfzeile ohne Vorauswahl.
  mInfo := Prepared(cKunde, 3);
  Assert.IsFalse(Find(mInfo, 'FStrasse').Checked);
  Assert.AreEqual('TKundePart', mInfo.SuggestedName);
  Assert.AreEqual('FPart', mInfo.SuggestedField);
end;

procedure TExtractClassTests.ForwardsPublicMembers;
var
  mText: string;
begin
  Assert.IsTrue(Planned(cKunde, 6, ['FStrasse', 'FPlz', 'FOrt', 'GetOrt', 'FormatAdresse', 'Ort'],
    'TKundenAdresse', 'FAdresse', mText), mText);
  Assert.Contains(mText, '  TKundenAdresse = class'#10'  private'#10'    FStrasse: string;'#10'    FPlz: string;'#10 +
    '    FOrt: string;'#10'    function GetOrt: string;'#10'  public'#10'    function FormatAdresse: string;'#10 +
    '    property Ort: string read GetOrt;'#10'  end;'#10#10'  TKunde = class'#10, mText);
  // Die alte Klasse behält öffentliche Mitglieder als Weiterleitung, GetOrt als Zugriff der Property.
  Assert.Contains(mText, 'function TKunde.FormatAdresse: string;'#10'begin'#10'  Result := FAdresse.FormatAdresse;' +
    #10'end;', mText);
  Assert.Contains(mText, 'function TKunde.GetOrt: string;'#10'begin'#10'  Result := FAdresse.GetOrt;'#10'end;', mText);
  Assert.Contains(mText, '    FAdresse: TKundenAdresse;'#10'    function GetOrt: string;'#10'  public'#10 +
    '    function FormatAdresse: string;'#10'    function Anschrift: string;'#10, mText);
  // Die übrigen Rümpfe greifen über FAdresse zu.
  Assert.Contains(mText, '  Result := FName + #10 + FormatAdresse + #10 + FAdresse.FPlz;', mText);
  Assert.Contains(mText, '  FAdresse.FOrt := AOrt;', mText);
  Assert.Contains(mText, 'function TKundenAdresse.FormatAdresse: string;'#10'begin'#10 +
    '  Result := FStrasse + '', '' + FPlz + '' '' + FOrt;', mText);
  Assert.DoesNotContain(mText, 'FStrasse, FPlz', mText);
end;

procedure TExtractClassTests.RewriteCallersAddsProperty;
var
  mText: string;
begin
  Assert.IsTrue(PlannedRewrite(['FStrasse', 'FPlz', 'FOrt', 'GetOrt', 'FormatAdresse', 'Ort'], [], mText), mText);
  // Keine Weiterleitungen: Die alte Klasse zeigt das neue Feld als Property.
  Assert.Contains(mText, '    property Adresse: TKundenAdresse read FAdresse;', mText);
  Assert.DoesNotContain(mText, 'function TKunde.FormatAdresse', mText);
  Assert.DoesNotContain(mText, 'function TKunde.GetOrt', mText);
  Assert.DoesNotContain(mText, 'property Ort: string read GetOrt;'#10'    property Adresse', mText);
  Assert.Contains(mText, '  Result := FName + #10 + FAdresse.FormatAdresse + #10 + FAdresse.FPlz;', mText);
  Assert.Contains(mText, '  public'#10'    function FormatAdresse: string;'#10'    property Ort: string read GetOrt;' +
    #10'  end;'#10#10'  TKunde = class', mText);
  // Was in Keep steht, bleibt Weiterleitung.
  Assert.IsTrue(PlannedRewrite(['FStrasse', 'FPlz', 'FOrt', 'GetOrt', 'FormatAdresse', 'Ort'], ['FormatAdresse'],
    mText), mText);
  Assert.Contains(mText, 'function TKunde.FormatAdresse: string;'#10'begin'#10'  Result := FAdresse.FormatAdresse;',
    mText);
  Assert.DoesNotContain(mText, 'function TKunde.GetOrt', mText);
end;

procedure TExtractClassTests.CreatesConstructorAndDestructor;
var
  mText: string;
begin
  Assert.IsTrue(Planned(cKunde, 6, ['FStrasse', 'FPlz', 'FOrt', 'GetOrt', 'FormatAdresse', 'Ort'],
    'TKundenAdresse', 'FAdresse', mText), mText);
  Assert.Contains(mText, '    FAdresse: TKundenAdresse;', mText);
  Assert.Contains(mText, '    constructor Create;', mText);
  Assert.Contains(mText, '    destructor Destroy; override;', mText);
  Assert.Contains(mText, 'constructor TKunde.Create;'#10'begin'#10'  inherited Create;'#10 +
    '  FAdresse := TKundenAdresse.Create;'#10'end;', mText);
  Assert.Contains(mText, 'destructor TKunde.Destroy;'#10'begin'#10'  FAdresse.Free;'#10'  inherited;'#10'end;', mText);
end;

procedure TExtractClassTests.UsesExistingConstructorAndDestructor;
const
  cText =
    'unit U;'#10 +                                            // 0
    'interface'#10 +                                          // 1
    'uses Classes;'#10 +                                      // 2
    'type'#10 +                                               // 3
    '  TLog = class'#10 +                                     // 4
    '  private'#10 +                                          // 5
    '    FName: string;'#10 +                                 // 6
    '    FZeilen: TStringList;'#10 +                          // 7
    '    procedure Merke(const AText: string);'#10 +          // 8
    '  public'#10 +                                           // 9
    '    constructor Create(const AName: string);'#10 +       // 10
    '    destructor Destroy; override;'#10 +                  // 11
    '    procedure Schreibe(const AText: string);'#10 +       // 12
    '  end;'#10 +
    'implementation'#10 +
    'constructor TLog.Create(const AName: string);'#10 +
    'begin'#10 +
    '  inherited Create;'#10 +
    '  FName := AName;'#10 +
    '  FZeilen := TStringList.Create;'#10 +
    'end;'#10 +
    'destructor TLog.Destroy;'#10 +
    'begin'#10 +
    '  FZeilen.Free;'#10 +
    '  inherited;'#10 +
    'end;'#10 +
    'procedure TLog.Merke(const AText: string);'#10 +
    'begin'#10 +
    '  FZeilen.Add(AText);'#10 +
    'end;'#10 +
    'procedure TLog.Schreibe(const AText: string);'#10 +
    'begin'#10 +
    '  Merke(FName + AText);'#10 +
    'end;'#10 +
    'end.'#10;
var
  mText: string;
begin
  Assert.IsTrue(Planned(cText, 7, ['FZeilen', 'Merke'], 'TLogZeilen', 'FLogZeilen', mText), mText);
  // Merke ist privat und wird umgeschrieben, nicht weitergeleitet; die alte Klasse erreicht es in derselben Unit.
  Assert.Contains(mText, '  FLogZeilen.Merke(FName + AText);', mText);
  Assert.Contains(mText, '  inherited Create;'#10'  FLogZeilen := TLogZeilen.Create;'#10'  FName := AName;'#10 +
    '  FLogZeilen.FZeilen := TStringList.Create;', mText);
  Assert.Contains(mText, 'destructor TLog.Destroy;'#10'begin'#10'  FLogZeilen.Free;'#10'  inherited;'#10'end;',
    mText);
  // Die Freigabe von FZeilen wandert in den Destruktor der neuen Klasse.
  Assert.Contains(mText, 'destructor TLogZeilen.Destroy;'#10'begin'#10'  FZeilen.Free;'#10'  inherited;'#10'end;',
    mText);
  Assert.Contains(mText, '  public'#10'    destructor Destroy; override;'#10'  end;'#10#10'  TLog = class', mText);
  Assert.DoesNotContain(mText, 'TLog.Merke', mText);
end;

procedure TExtractClassTests.AfterConstructionWithAncestor;
const
  cText =
    'unit U;'#10 +                                            // 0
    'interface'#10 +                                          // 1
    'uses Classes;'#10 +                                      // 2
    'type'#10 +                                               // 3
    '  TTeil = class(TComponent)'#10 +                        // 4
    '  private'#10 +                                          // 5
    '    FZahl: Integer;'#10 +                                // 6
    '  public'#10 +                                           // 7
    '    property Zahl: Integer read FZahl write FZahl;'#10 + // 8
    '  end;'#10 +
    'implementation'#10 +
    'end.'#10;
var
  mText: string;
begin
  Assert.IsTrue(Planned(cText, 6, ['FZahl', 'Zahl'], 'TTeilWerte', 'FWerte', mText), mText);
  Assert.Contains(mText, '    procedure AfterConstruction; override;', mText);
  Assert.Contains(mText, 'procedure TTeil.AfterConstruction;'#10'begin'#10'  inherited;'#10 +
    '  FWerte := TTeilWerte.Create;'#10'end;', mText);
  // Die Property mit Feldzugriff bekommt Get und Set; das Feld wird dafür sichtbar (dieselbe Unit: private reicht).
  Assert.Contains(mText, '    property Zahl: Integer read GetZahl write SetZahl;', mText);
  Assert.Contains(mText, 'function TTeil.GetZahl: Integer;'#10'begin'#10'  Result := FWerte.FZahl;'#10'end;', mText);
  Assert.Contains(mText, 'procedure TTeil.SetZahl(const AValue: Integer);'#10'begin'#10'  FWerte.FZahl := AValue;' +
    #10'end;', mText);
end;

procedure TExtractClassTests.BlockedCandidates;
const
  cText =
    'unit U;'#10 +                                            // 0
    'interface'#10 +                                          // 1
    'type'#10 +                                               // 2
    '  TA = class'#10 +                                       // 3
    '  private'#10 +                                          // 4
    '    FX: Integer;'#10 +                                   // 5
    '    procedure Melde;'#10 +                               // 6
    '  protected'#10 +                                        // 7
    '    FY: Integer;'#10 +                                   // 8
    '    procedure Tu; virtual;'#10 +                         // 9
    '  public'#10 +                                           // 10
    '    class var FZ: Integer;'#10 +                         // 11
    '  published'#10 +                                        // 12
    '    property X: Integer read FX;'#10 +                   // 13
    '  end;'#10 +
    'implementation'#10 +
    'procedure TA.Melde;'#10 +
    'begin'#10 +
    '  Writeln(Self.ClassName, FX);'#10 +
    '  Writeln(Self = nil);'#10 +
    'end;'#10 +
    'procedure TA.Tu;'#10 +
    'begin'#10 +
    'end;'#10 +
    'end.'#10;
var
  mInfo: TExtractClassInfo;
begin
  mInfo := Prepared(cText, 5);
  Assert.IsTrue(Find(mInfo, 'FX').Item.Enabled);
  Assert.AreEqual('benutzt inherited oder Self allein', Find(mInfo, 'Melde').Item.Reason);
  Assert.AreEqual('nur private Felder wandern', Find(mInfo, 'FY').Item.Reason);
  Assert.AreEqual('virtuelle Methoden und Nachrichten bleiben', Find(mInfo, 'Tu').Item.Reason);
  Assert.AreEqual('class-Mitglieder bleiben', Find(mInfo, 'FZ').Item.Reason);
  Assert.AreEqual('gehört als published zur Formulardatei', Find(mInfo, 'X').Item.Reason);
end;

procedure TExtractClassTests.RejectsMissingDependency;
var
  mText: string;
begin
  Assert.IsFalse(Planned(cKunde, 6, ['FStrasse', 'Anschrift'], 'TKundenAdresse', 'FAdresse', mText));
  Assert.StartsWith('Anschrift braucht', mText);
  Assert.IsFalse(Planned(cKunde, 6, ['GetOrt'], 'TKundenAdresse', 'FAdresse', mText));
  Assert.AreEqual('GetOrt braucht FOrt, das in TKunde bleibt. Bitte mitnehmen.', mText);
  // Die Property bleibt, ihr privater Getter wandert ohne sie: Sie greift auf ihn zu.
  Assert.IsFalse(Planned(cKunde, 6, ['FOrt', 'GetOrt'], 'TKundenAdresse', 'FAdresse', mText));
  Assert.AreEqual('Die Property Ort greift auf GetOrt zu. Bitte mitnehmen.', mText);
end;

procedure TExtractClassTests.RejectsUseBeforeCreation;
const
  cText =
    'unit U;'#10 +                                            // 0
    'interface'#10 +                                          // 1
    'type'#10 +                                               // 2
    '  TA = class'#10 +                                       // 3
    '  private'#10 +                                          // 4
    '    FX: Integer;'#10 +                                   // 5
    '  public'#10 +                                           // 6
    '    constructor Create;'#10 +                            // 7
    '  end;'#10 +
    'implementation'#10 +
    'constructor TA.Create;'#10 +
    'begin'#10 +
    '  FX := 1;'#10 +
    '  inherited Create;'#10 +
    'end;'#10 +
    'end.'#10;
var
  mText: string;
begin
  Assert.IsFalse(Planned(cText, 5, ['FX'], 'TAWerte', 'FWerte', mText));
  Assert.AreEqual('Create benutzt FX, bevor FWerte erzeugt ist.', mText);
end;

procedure TExtractClassTests.RejectsBadNames;
var
  mText: string;
begin
  Assert.IsFalse(Planned(cKunde, 6, ['FOrt', 'GetOrt', 'Ort'], 'TKunde', 'FAdresse', mText));
  Assert.AreEqual('Die neue Klasse darf nicht wie die Klasse heißen.', mText);
  Assert.IsFalse(Planned(cKunde, 6, ['FOrt', 'GetOrt', 'Ort'], 'TAdresse', 'FName', mText));
  Assert.AreEqual('TKunde hat schon ein Mitglied FName.', mText);
  Assert.IsFalse(Planned(cKunde, 6, ['FOrt', 'GetOrt', 'Ort'], '1A', 'FAdresse', mText));
  Assert.AreEqual('"1A" ist kein gültiger Bezeichner.', mText);
  Assert.IsFalse(Planned(cKunde, 6, [], 'TAdresse', 'FAdresse', mText));
  Assert.AreEqual('Bitte mindestens ein Mitglied wählen.', mText);
end;

initialization
  TDUnitX.RegisterTestFixture(TExtractClassTests);

end.
