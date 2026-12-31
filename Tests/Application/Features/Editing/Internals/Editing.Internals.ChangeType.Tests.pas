unit Editing.Internals.ChangeType.Tests;

// Tests für „Typ ändern über den Datenfluss“ (#2153) mit einem nachgebauten Datenfluss: Integer → Int64 über
// Feld, Property, Setter, lokale Variable und Rückgabetyp samt Überschreibung, Parameter mit Überschreibung,
// Abbruch an einer abgewählten Stelle, Ziele außerhalb des Projekts und mit anderem Typ, geteilte Deklaration,
// string → TGUID, TList → TObjectList<T> mit uses, Befund der Prüfung, Ablehnungen. Jedes Ergebnis parst.

interface

uses
  Editing.Contract.ChangeType,
  System.Generics.Collections,
  DUnitX.TestFramework,
  Atlas.Common.Documents.Contract,
  Editing.Internals.ChangeType;

type
  [TestFixture]
  TChangeTypeTests = class
  private
    FTexts: TDictionary<string, string>;
    FLinks: TDictionary<string, TArray<TChangeTypeLink>>;
    FHeaders: TDictionary<string, TArray<TChangeTypePlace>>;
    FFindings: TArray<TChangeTypeFinding>;
    function Context: TChangeTypeContext;
    function At(const AFileName, AWord: string; AOccurrence: Integer): TTextPosition;
    procedure Connect(const AFrom, AWord: string; AOccurrence: Integer; const ATo, AToWord: string;
      AToOccurrence: Integer);
    procedure AddLink(const AFileName, AWord: string; AOccurrence: Integer; const ALink: TChangeTypeLink);
    procedure Family(const AFileName, AWord: string; const AOccurrences: array of Integer);
    function Run(const AFileName, AWord: string; AOccurrence: Integer; const ANewType: string;
      const AExcluded: TArray<string>; out APlan: TChangeTypePlan): Boolean;
    function NewText(const APlan: TChangeTypePlan; const AFileName: string): string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure IntegerToInt64AlongTheFlow;
    [Test]
    procedure ParameterWithOverride;
    [Test]
    procedure ExcludedStopsPropagation;
    [Test]
    procedure ListsOutsideAndOtherTypes;
    [Test]
    procedure SplitsSharedDeclaration;
    [Test]
    procedure StringToGuid;
    [Test]
    procedure ListToGenericAddsUses;
    [Test]
    procedure CheckNamesRule;
    [Test]
    procedure PrepareOnlyCollects;
    [Test]
    procedure Rejects;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  Atlas.Tests.SourceText;

const
  cKundenFile = 'Kunden.pas';
  cKunden =
    'unit Kunden;'#10 +
    'interface'#10 +
    'uses'#10 +
    '  System.Classes;'#10 +
    'type'#10 +
    '  TKunde = class'#10 +
    '  private'#10 +
    '    FUmsatzCent: Integer;'#10 +
    '    FAnzahl, FRest: Integer;'#10 +
    '    FAnteil: Double;'#10 +
    '    FListe: TList;'#10 +
    '    FWerte: array of Integer;'#10 +
    '    procedure SetUmsatzCent(AValue: Integer);'#10 +
    '  public'#10 +
    '    function SummeCent(ABasis: Integer): Integer; virtual;'#10 +
    '    property UmsatzCent: Integer read FUmsatzCent write SetUmsatzCent;'#10 +
    '  end;'#10 +
    '  TSonderkunde = class(TKunde)'#10 +
    '  public'#10 +
    '    function SummeCent(ABasis: Integer): Integer; override;'#10 +
    '  end;'#10 +
    'implementation'#10 +
    'procedure TKunde.SetUmsatzCent(AValue: Integer);'#10 +
    'begin'#10 +
    '  FUmsatzCent := AValue;'#10 +
    'end;'#10 +
    'function TKunde.SummeCent(ABasis: Integer): Integer;'#10 +
    'var'#10 +
    '  mSumme: Integer;'#10 +
    'begin'#10 +
    '  mSumme := ABasis + FUmsatzCent;'#10 +
    '  FAnteil := mSumme;'#10 +
    '  Result := mSumme;'#10 +
    'end;'#10 +
    'function TSonderkunde.SummeCent(ABasis: Integer): Integer;'#10 +
    'begin'#10 +
    '  Result := ABasis;'#10 +
    'end;'#10 +
    'end.'#10;

  cAuftragFile = 'Auftrag.pas';
  cAuftrag =
    'unit Auftrag;'#10 +
    'interface'#10 +
    'type'#10 +
    '  TAuftrag = class'#10 +
    '  private'#10 +
    '    FKundenId: string;'#10 +
    '  public'#10 +
    '    procedure Zuordnen(const AKundenId: string);'#10 +
    '  end;'#10 +
    'implementation'#10 +
    'procedure TAuftrag.Zuordnen(const AKundenId: string);'#10 +
    'begin'#10 +
    '  FKundenId := AKundenId;'#10 +
    'end;'#10 +
    'end.'#10;

function IsWordChar(AChar: Char): Boolean;
begin
  Result := CharInSet(AChar, ['A'..'Z', 'a'..'z', '0'..'9', '_']);
end;

function KeyOf(const AFileName: string; const APosition: TTextPosition): string;
begin
  Result := UpperCase(AFileName) + '|' + IntToStr(APosition.Line) + ':' + IntToStr(APosition.Character);
end;

{ TChangeTypeTests }

procedure TChangeTypeTests.Setup;
begin
  FTexts := TDictionary<string, string>.Create;
  FLinks := TDictionary<string, TArray<TChangeTypeLink>>.Create;
  FHeaders := TDictionary<string, TArray<TChangeTypePlace>>.Create;
  FTexts.Add(cKundenFile, cKunden);
  FTexts.Add(cAuftragFile, cAuftrag);
  FFindings := nil;
end;

procedure TChangeTypeTests.TearDown;
begin
  FHeaders.Free;
  FLinks.Free;
  FTexts.Free;
  FFindings := nil;
end;

function TChangeTypeTests.At(const AFileName, AWord: string; AOccurrence: Integer): TTextPosition;
var
  mText: string;
  mOffset, mCount, mLine, mLineStart, mIndex: Integer;
begin
  mText := FTexts[AFileName];
  mCount := 0;
  mOffset := Pos(AWord, mText);
  while mOffset > 0 do
  begin
    if ((mOffset = 1) or not IsWordChar(mText[mOffset - 1])) and ((mOffset + Length(AWord) > Length(mText)) or
      not IsWordChar(mText[mOffset + Length(AWord)])) then
    begin
      Inc(mCount);
      if mCount = AOccurrence then
      begin
        Break;
      end;
    end;
    mOffset := PosEx(AWord, mText, mOffset + 1);
  end;
  Assert.IsTrue(mOffset > 0, AWord + ' #' + IntToStr(AOccurrence));
  mLine := 0;
  mLineStart := 1;
  for mIndex := 1 to mOffset - 1 do
  begin
    if mText[mIndex] = #10 then
    begin
      Inc(mLine);
      mLineStart := mIndex + 1;
    end;
  end;
  Result := TTextPosition.Create(mLine, mOffset - mLineStart);
end;

procedure TChangeTypeTests.AddLink(const AFileName, AWord: string; AOccurrence: Integer;
  const ALink: TChangeTypeLink);
var
  mKey: string;
  mLinks: TArray<TChangeTypeLink>;
begin
  mKey := KeyOf(AFileName, At(AFileName, AWord, AOccurrence));
  if not FLinks.TryGetValue(mKey, mLinks) then
  begin
    mLinks := nil;
  end;
  FLinks.AddOrSetValue(mKey, mLinks + [ALink]);
end;

procedure TChangeTypeTests.Connect(const AFrom, AWord: string; AOccurrence: Integer; const ATo, AToWord: string;
  AToOccurrence: Integer);
var
  mLink: TChangeTypeLink;
begin
  mLink := Default(TChangeTypeLink);
  mLink.Kind := TChangeTypeLinkKind.Symbol;
  mLink.Name := AToWord;
  mLink.FileName := ATo;
  mLink.Position := At(ATo, AToWord, AToOccurrence);
  mLink.Place := TChangeTypePlace.Create(ATo, mLink.Position, AToWord);
  AddLink(AFrom, AWord, AOccurrence, mLink);
  mLink.Name := AWord;
  mLink.FileName := AFrom;
  mLink.Position := At(AFrom, AWord, AOccurrence);
  mLink.Place := TChangeTypePlace.Create(AFrom, mLink.Position, AWord);
  AddLink(ATo, AToWord, AToOccurrence, mLink);
end;

procedure TChangeTypeTests.Family(const AFileName, AWord: string; const AOccurrences: array of Integer);
var
  mPlaces: TArray<TChangeTypePlace>;
  mOccurrence: Integer;
begin
  mPlaces := nil;
  for mOccurrence in AOccurrences do
  begin
    mPlaces := mPlaces + [TChangeTypePlace.Create(AFileName, At(AFileName, AWord, mOccurrence), '')];
  end;
  for mOccurrence in AOccurrences do
  begin
    FHeaders.AddOrSetValue(KeyOf(AFileName, At(AFileName, AWord, mOccurrence)), mPlaces);
  end;
end;

function TChangeTypeTests.Context: TChangeTypeContext;
begin
  Result := Default(TChangeTypeContext);
  Result.ReadText :=
    function(const AFileName: string; out AText: string): Boolean
    begin
      Result := FTexts.TryGetValue(AFileName, AText);
    end;
  Result.Flow :=
    function(const AFileName: string; const APosition: TTextPosition): TArray<TChangeTypeLink>
    begin
      if not FLinks.TryGetValue(KeyOf(AFileName, APosition), Result) then
      begin
        Result := nil;
      end;
    end;
  Result.Headers :=
    function(const AFileName: string; const APosition: TTextPosition): TArray<TChangeTypePlace>
    begin
      if not FHeaders.TryGetValue(KeyOf(AFileName, APosition), Result) then
      begin
        Result := nil;
      end;
    end;
  Result.UnitsOf :=
    function(const ATypeName: string): TArray<string>
    begin
      Result := nil;
      if SameText(ATypeName, 'TObjectList') then
      begin
        Result := TArray<string>.Create('System.Generics.Collections');
      end
      else if SameText(ATypeName, 'TPosition') then
      begin
        Result := TArray<string>.Create('Positionen');
      end
      else if SameText(ATypeName, 'TList') then
      begin
        Result := TArray<string>.Create('System.Classes');
      end;
    end;
  Result.Check :=
    function(const AFileName, AOldText, ANewText: string): TArray<TChangeTypeFinding>
    begin
      Result := Copy(FFindings);
    end;
end;

function TChangeTypeTests.Run(const AFileName, AWord: string; AOccurrence: Integer; const ANewType: string;
  const AExcluded: TArray<string>; out APlan: TChangeTypePlan): Boolean;
var
  mRequest: TChangeTypeRequest;
  mReason: string;
begin
  mRequest := Default(TChangeTypeRequest);
  mRequest.FileName := AFileName;
  mRequest.Position := At(AFileName, AWord, AOccurrence);
  mRequest.NewType := ANewType;
  mRequest.Excluded := AExcluded;
  Result := TChangeType.Plan(mRequest, Context, APlan, mReason);
  if not Result then
  begin
    APlan.Warnings := TArray<string>.Create(mReason);
  end;
end;

function TChangeTypeTests.NewText(const APlan: TChangeTypePlan; const AFileName: string): string;
var
  mChange: TChangeTypeFileChange;
begin
  for mChange in APlan.Files do
  begin
    if SameText(mChange.FileName, AFileName) then
    begin
      TTestSource.AssertParses(mChange.NewText);
      Exit(mChange.NewText);
    end;
  end;
  Result := '';
end;

procedure TChangeTypeTests.IntegerToInt64AlongTheFlow;
var
  mPlan: TChangeTypePlan;
  mText: string;
begin
  Connect(cKundenFile, 'FUmsatzCent', 1, cKundenFile, 'UmsatzCent', 1);
  Connect(cKundenFile, 'FUmsatzCent', 1, cKundenFile, 'AValue', 1);
  Connect(cKundenFile, 'FUmsatzCent', 1, cKundenFile, 'mSumme', 1);
  Connect(cKundenFile, 'mSumme', 1, cKundenFile, 'SummeCent', 3);
  Family(cKundenFile, 'SetUmsatzCent', [1, 3]);
  Family(cKundenFile, 'SummeCent', [1, 2, 3, 4]);
  Assert.IsTrue(Run(cKundenFile, 'FUmsatzCent', 1, 'Int64', nil, mPlan), string.Join(', ', mPlan.Warnings));
  Assert.AreEqual('Integer', mPlan.OldType);
  Assert.AreEqual(1, Integer(Length(mPlan.Files)));
  mText := NewText(mPlan, cKundenFile);
  Assert.IsTrue(ContainsStr(mText, 'FUmsatzCent: Int64;'), mText);
  Assert.IsTrue(ContainsStr(mText, 'property UmsatzCent: Int64 read'), mText);
  Assert.IsTrue(ContainsStr(mText, 'procedure SetUmsatzCent(AValue: Int64);'), mText);
  Assert.IsTrue(ContainsStr(mText, 'procedure TKunde.SetUmsatzCent(AValue: Int64);'), mText);
  Assert.IsTrue(ContainsStr(mText, 'mSumme: Int64;'), mText);
  Assert.IsTrue(ContainsStr(mText, 'function SummeCent(ABasis: Integer): Int64; virtual;'), mText);
  Assert.IsTrue(ContainsStr(mText, 'function SummeCent(ABasis: Integer): Int64; override;'), mText);
  Assert.IsTrue(ContainsStr(mText, 'function TSonderkunde.SummeCent(ABasis: Integer): Int64;'), mText);
  Assert.IsTrue(ContainsStr(mText, 'FAnzahl, FRest: Integer;'), mText);
  Assert.AreEqual(9, mPlan.CheckedCount);
end;

procedure TChangeTypeTests.ParameterWithOverride;
var
  mPlan: TChangeTypePlan;
  mText: string;
begin
  Family(cKundenFile, 'SummeCent', [1, 2, 3, 4]);
  Assert.IsTrue(Run(cKundenFile, 'ABasis', 1, 'Int64', nil, mPlan), string.Join(', ', mPlan.Warnings));
  Assert.AreEqual(4, mPlan.CheckedCount);
  mText := NewText(mPlan, cKundenFile);
  Assert.IsTrue(ContainsStr(mText, 'function SummeCent(ABasis: Int64): Integer; virtual;'), mText);
  Assert.IsTrue(ContainsStr(mText, 'function SummeCent(ABasis: Int64): Integer; override;'), mText);
  Assert.IsTrue(ContainsStr(mText, 'function TKunde.SummeCent(ABasis: Int64): Integer;'), mText);
  Assert.IsTrue(ContainsStr(mText, 'function TSonderkunde.SummeCent(ABasis: Int64): Integer;'), mText);
end;

procedure TChangeTypeTests.ExcludedStopsPropagation;
var
  mPlan: TChangeTypePlan;
  mText: string;
begin
  Connect(cKundenFile, 'FUmsatzCent', 1, cKundenFile, 'mSumme', 1);
  Connect(cKundenFile, 'mSumme', 1, cKundenFile, 'SummeCent', 3);
  Family(cKundenFile, 'SummeCent', [1, 2, 3, 4]);
  Assert.IsTrue(Run(cKundenFile, 'FUmsatzCent', 1, 'Int64',
    TArray<string>.Create(KeyOf(cKundenFile, At(cKundenFile, 'mSumme', 1))), mPlan));
  Assert.AreEqual(2, Integer(Length(mPlan.Declarations)));
  Assert.IsFalse(mPlan.Declarations[1].Checked);
  Assert.AreEqual(1, mPlan.CheckedCount);
  mText := NewText(mPlan, cKundenFile);
  Assert.IsTrue(ContainsStr(mText, 'mSumme: Integer;'), mText);
  Assert.IsTrue(ContainsStr(mText, 'function SummeCent(ABasis: Integer): Integer; virtual;'), mText);
end;

procedure TChangeTypeTests.ListsOutsideAndOtherTypes;
var
  mPlan: TChangeTypePlan;
  mLink: TChangeTypeLink;
  mReasons: string;
  mIssue: TChangeTypeIssue;
begin
  Connect(cKundenFile, 'mSumme', 1, cKundenFile, 'FAnteil', 1);
  mLink := Default(TChangeTypeLink);
  mLink.Kind := TChangeTypeLinkKind.Outside;
  mLink.Name := 'Value';
  mLink.Place := TChangeTypePlace.Create('KundeFrm.pas', TTextPosition.Create(140, 2),
    'SpinEdit.Value := Kunde.UmsatzCent;');
  AddLink(cKundenFile, 'mSumme', 1, mLink);
  mLink := Default(TChangeTypeLink);
  mLink.Kind := TChangeTypeLinkKind.Leaves;
  mLink.Via := 'IntToStr';
  mLink.Place := TChangeTypePlace.Create(cKundenFile, TTextPosition.Create(30, 2), 'Text := IntToStr(mSumme);');
  AddLink(cKundenFile, 'mSumme', 1, mLink);
  Assert.IsTrue(Run(cKundenFile, 'mSumme', 1, 'Int64', nil, mPlan));
  Assert.AreEqual(1, mPlan.CheckedCount);
  Assert.AreEqual(3, Integer(Length(mPlan.Issues)));
  mReasons := '';
  for mIssue in mPlan.Issues do
  begin
    mReasons := mReasons + mIssue.Reason + '|';
  end;
  Assert.IsTrue(ContainsStr(mReasons, 'FAnteil') and ContainsStr(mReasons, 'Double'), mReasons);
  Assert.IsTrue(ContainsStr(mReasons, 'Value'), mReasons);
  Assert.IsTrue(ContainsStr(mReasons, 'IntToStr'), mReasons);
  Assert.IsTrue(ContainsStr(NewText(mPlan, cKundenFile), 'FAnteil: Double;'));
end;

procedure TChangeTypeTests.SplitsSharedDeclaration;
var
  mPlan: TChangeTypePlan;
  mText: string;
begin
  Assert.IsTrue(Run(cKundenFile, 'FAnzahl', 1, 'Int64', nil, mPlan));
  mText := NewText(mPlan, cKundenFile);
  Assert.IsTrue(ContainsStr(mText, '    FAnzahl: Int64; FRest: Integer;'), mText);
  Assert.IsTrue(Run(cKundenFile, 'FRest', 1, 'Int64', nil, mPlan));
  mText := NewText(mPlan, cKundenFile);
  Assert.IsTrue(ContainsStr(mText, '    FAnzahl: Integer; FRest: Int64;'), mText);
end;

procedure TChangeTypeTests.StringToGuid;
var
  mPlan: TChangeTypePlan;
  mText: string;
begin
  Connect(cAuftragFile, 'AKundenId', 1, cAuftragFile, 'FKundenId', 1);
  Family(cAuftragFile, 'Zuordnen', [1, 2]);
  Assert.IsTrue(Run(cAuftragFile, 'AKundenId', 2, 'TGUID', nil, mPlan), string.Join(', ', mPlan.Warnings));
  mText := NewText(mPlan, cAuftragFile);
  Assert.IsTrue(ContainsStr(mText, 'FKundenId: TGUID;'), mText);
  Assert.IsTrue(ContainsStr(mText, 'procedure Zuordnen(const AKundenId: TGUID);'), mText);
  Assert.IsTrue(ContainsStr(mText, 'procedure TAuftrag.Zuordnen(const AKundenId: TGUID);'), mText);
  Assert.AreEqual(3, mPlan.CheckedCount);
end;

procedure TChangeTypeTests.ListToGenericAddsUses;
var
  mPlan: TChangeTypePlan;
  mText: string;
begin
  Assert.IsTrue(Run(cKundenFile, 'FListe', 1, 'TObjectList<TPosition>', nil, mPlan),
    string.Join(', ', mPlan.Warnings));
  Assert.AreEqual('TList', mPlan.OldType);
  mText := NewText(mPlan, cKundenFile);
  Assert.IsTrue(ContainsStr(mText, 'FListe: TObjectList<TPosition>;'), mText);
  Assert.IsTrue(ContainsStr(mText, 'System.Generics.Collections'), mText);
  Assert.IsTrue(ContainsStr(mText, 'Positionen'), mText);
  Assert.AreEqual(1, Integer(Length(mText.Split(['System.Classes'])) - 1), mText);
end;

procedure TChangeTypeTests.CheckNamesRule;
var
  mPlan: TChangeTypePlan;
  mLink: TChangeTypeLink;
  mFinding: TChangeTypeFinding;
begin
  mLink := Default(TChangeTypeLink);
  mLink.Kind := TChangeTypeLinkKind.Outside;
  mLink.Name := 'Value';
  mLink.Place := TChangeTypePlace.Create(cKundenFile, At(cKundenFile, 'FAnteil', 2), 'FAnteil := mSumme;');
  AddLink(cKundenFile, 'mSumme', 1, mLink);
  mFinding.Line := At(cKundenFile, 'FAnteil', 2).Line;
  mFinding.Rule := 'narrowing-assignment';
  mFinding.Message := 'Int64 to Double';
  FFindings := TArray<TChangeTypeFinding>.Create(mFinding);
  mFinding.Line := 0;
  mFinding.Rule := 'type-mismatch';
  mFinding.Message := 'other';
  FFindings := FFindings + [mFinding];
  Assert.IsTrue(Run(cKundenFile, 'mSumme', 1, 'Int64', nil, mPlan));
  Assert.AreEqual(2, Integer(Length(mPlan.Issues)));
  Assert.AreEqual('narrowing-assignment', mPlan.Issues[0].Rule);
  Assert.AreEqual('type-mismatch', mPlan.Issues[1].Rule);
  Assert.IsTrue(ContainsStr(mPlan.Issues[1].Reason, 'other'), mPlan.Issues[1].Reason);
end;

procedure TChangeTypeTests.PrepareOnlyCollects;
var
  mPlan: TChangeTypePlan;
begin
  Connect(cKundenFile, 'FUmsatzCent', 1, cKundenFile, 'mSumme', 1);
  Assert.IsTrue(Run(cKundenFile, 'Integer', 1, '', nil, mPlan));
  Assert.AreEqual('FUmsatzCent', mPlan.Name);
  Assert.AreEqual('field', TChangeType.KindName(mPlan.Kind));
  Assert.AreEqual(2, Integer(Length(mPlan.Declarations)));
  Assert.AreEqual('', mPlan.Declarations[0].Via.FileName);
  Assert.AreEqual(cKundenFile, mPlan.Declarations[1].Via.FileName);
  Assert.AreEqual('mSumme: Integer;', mPlan.Declarations[1].LineText);
  Assert.AreEqual(0, Integer(Length(mPlan.Files)));
end;

procedure TChangeTypeTests.Rejects;
var
  mPlan: TChangeTypePlan;
begin
  Assert.IsFalse(Run(cKundenFile, 'implementation', 1, 'Int64', nil, mPlan));
  Assert.IsFalse(Run(cKundenFile, 'FWerte', 1, 'Int64', nil, mPlan));
  Assert.IsTrue(ContainsStr(mPlan.Warnings[0], 'array of Integer'), mPlan.Warnings[0]);
  Assert.IsFalse(Run(cKundenFile, 'FUmsatzCent', 1, ' integer ', nil, mPlan));
  Assert.IsFalse(Run(cKundenFile, 'FUmsatzCent', 1, 'Int64; X', nil, mPlan));
  Assert.IsFalse(Run(cKundenFile, 'FUmsatzCent', 1, 'TList<', nil, mPlan));
  Assert.IsFalse(Run(cKundenFile, 'SetUmsatzCent', 1, 'Int64', nil, mPlan));
end;

initialization
  TDUnitX.RegisterTestFixture(TChangeTypeTests);

end.
