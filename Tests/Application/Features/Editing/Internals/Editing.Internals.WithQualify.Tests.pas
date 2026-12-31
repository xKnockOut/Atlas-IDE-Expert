unit Editing.Internals.WithQualify.Tests;

// Tests für das Ergänzen der with-Variable (Strg+F7 im Fenster „Auswerten“)
// mit einer festen Herkunftstabelle statt der Namensauflösung des Servers.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TWithQualifyTests = class
  public
    [Test]
    procedure MemberOfElementGetsPrefix;
    [Test]
    procedure OtherNamesStay;
    [Test]
    procedure UnknownLeavesExpressionUnchanged;
    [Test]
    procedure NestedWithQualifiesElementToo;
    [Test]
    procedure SecondElementOfOneWith;
    [Test]
    procedure CallElementLeavesExpressionUnchanged;
    [Test]
    procedure OutsideWithBodyStays;
    [Test]
    procedure LeadingNameOfExpressions;
    /// <summary>„with K, Adresse do“: Adresse gehört zu K, ihre Mitglieder also zu K.Adresse (#4591).</summary>
    [Test]
    procedure LaterElementGetsPrefix;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.Parser,
  Editing.Internals.WithResolution,
  Editing.Internals.WithQualify,
  Atlas.Tests.SourceText;

/// <summary>Liegt AOffset in einem Element von AWith hinter dem ersten?</summary>
function InLaterElement(ATree: TSyntaxTree; AWith: TSyntaxNode; AOffset: Integer): Boolean;
var
  mElements: TArray<TSyntaxNode>;
  mIndex: Integer;
begin
  Result := False;
  mElements := TWithResolution.Elements(ATree, AWith);
  for mIndex := 1 to High(mElements) do
  begin
    Result := Result or ((AOffset >= mElements[mIndex].StartOffset) and (AOffset < mElements[mIndex].EndOffset));
  end;
end;

/// <summary>Innerste with-Anweisung, in deren Rumpf oder hinter deren erstem Element AOffset liegt; nil ohne.
/// </summary>
function WithAround(ATree: TSyntaxTree; const AText: string; AOffset: Integer): TSyntaxNode;
var
  mBody: TSyntaxNode;
begin
  Result := TWithResolution.WithAt(ATree, TTestSource.PositionAt(AText, AOffset + 1));
  while Result <> nil do
  begin
    mBody := TWithResolution.BodyOf(ATree, Result);
    if InLaterElement(ATree, Result, AOffset) or
      ((mBody <> nil) and (AOffset >= mBody.StartOffset) and (AOffset < mBody.EndOffset)) then
    begin
      Exit;
    end;
    repeat
      Result := Result.Parent;
    until (Result = nil) or (Result.Kind = TSyntaxKind.WithStatement);
  end;
end;

/// <summary>Herkunft aus AOwners ("Name=0,Ort=1", Element der innersten with-Anweisung um die Stelle); fehlende
/// Namen sind Other, "?" ist Unknown.</summary>
function Lookup(ATree: TSyntaxTree; const AText, AOwners: string): TWithMemberFunc;
var
  mOwners, mText: string;
begin
  mOwners := ',' + LowerCase(AOwners) + ',';
  mText := AText;
  Result :=
    function(const AName: string; AOffset: Integer; out AStatement: TSyntaxNode; out AElement: Integer): TWithOwner
    var
      mAt: Integer;
      mValue: string;
    begin
      AStatement := WithAround(ATree, mText, AOffset);
      AElement := -1;
      Result := TWithOwner.Other;
      mAt := Pos(',' + LowerCase(AName) + '=', mOwners);
      if (mAt = 0) or (AStatement = nil) then
      begin
        Exit;
      end;
      mValue := Copy(mOwners, mAt + Length(AName) + 2, MaxInt);
      mValue := Copy(mValue, 1, Pos(',', mValue) - 1);
      if mValue = '?' then
      begin
        Exit(TWithOwner.Unknown);
      end;
      AElement := StrToInt(mValue);
      Result := TWithOwner.Element;
    end;
end;

/// <summary>Ergänzter Ausdruck AExpression, der am "|" in AMarked steht.</summary>
function Qualify(const AMarked, AExpression, AOwners: string): string;
var
  mText: string;
  mTree: TSyntaxTree;
begin
  mText := StringReplace(AMarked, '|', '', []);
  mTree := TPascalParser.Parse(mText);
  try
    Result := TWithQualify.Qualify(mTree, mText, AExpression, Pos('|', AMarked) - 1,
      Lookup(mTree, mText, AOwners));
  finally
    mTree.Free;
  end;
end;

{ TWithQualifyTests }

procedure TWithQualifyTests.MemberOfElementGetsPrefix;
var
  mSource: string;
begin
  mSource := TTestSource.Lines([
    'procedure Zeige;',
    'begin',
    '  with Form1 do',
    '    ShowMessage(|Caption.Text);',
    'end;']);
  Assert.AreEqual('Form1.Caption.Text', Qualify(mSource, 'Caption.Text', 'Caption=0'));
  Assert.AreEqual('Form1.Caption', Qualify(mSource, ' Caption ', 'Caption=0'), 'Leerzeichen am Rand');
end;

procedure TWithQualifyTests.OtherNamesStay;
begin
  // ShowMessage und lokale Namen gehören nicht zur with-Variable.
  Assert.AreEqual('Wert', Qualify(TTestSource.Lines([
    'procedure Zeige(Wert: Integer);',
    'begin',
    '  with Form1 do',
    '    Tag := |Wert;',
    'end;']), 'Wert', 'Tag=0'));
end;

procedure TWithQualifyTests.UnknownLeavesExpressionUnchanged;
begin
  Assert.AreEqual('Caption', Qualify(TTestSource.Lines([
    'procedure Zeige;',
    'begin',
    '  with Unbekannt do',
    '    ShowMessage(|Caption);',
    'end;']), 'Caption', 'Caption=?'));
end;

procedure TWithQualifyTests.NestedWithQualifiesElementToo;
begin
  // with Form1 do with Edit1 do Text: Edit1 ist selbst Mitglied von Form1.
  Assert.AreEqual('Form1.Edit1.Text', Qualify(TTestSource.Lines([
    'procedure Zeige;',
    'begin',
    '  with Form1 do',
    '    with Edit1 do',
    '      ShowMessage(|Text);',
    'end;']), 'Text', 'Text=0,Edit1=0'));
end;

procedure TWithQualifyTests.SecondElementOfOneWith;
begin
  Assert.AreEqual('Kunde.Adresse.Ort', Qualify(TTestSource.Lines([
    'procedure Zeige(Kunde: TKunde);',
    'begin',
    '  with Form1, Kunde.Adresse do',
    '    ShowMessage(|Ort);',
    'end;']), 'Ort', 'Ort=1'));
end;

procedure TWithQualifyTests.CallElementLeavesExpressionUnchanged;
begin
  // Ein Aufruf würde beim Auswerten noch einmal laufen.
  Assert.AreEqual('Ort', Qualify(TTestSource.Lines([
    'procedure Zeige;',
    'begin',
    '  with NeueAdresse(3) do',
    '    ShowMessage(|Ort);',
    'end;']), 'Ort', 'Ort=0'));
end;

procedure TWithQualifyTests.OutsideWithBodyStays;
begin
  Assert.AreEqual('Caption', Qualify(TTestSource.Lines([
    'procedure Zeige;',
    'begin',
    '  with Form1 do',
    '    Tag := 1;',
    '  ShowMessage(|Caption);',
    'end;']), 'Caption', 'Caption=0'));
end;

procedure TWithQualifyTests.LeadingNameOfExpressions;
begin
  Assert.AreEqual('Caption', TWithQualify.LeadingName('Caption.Text'));
  Assert.AreEqual('Items', TWithQualify.LeadingName('Items[I].Name'));
  Assert.AreEqual('Typ', TWithQualify.LeadingName('&Typ'));
  Assert.AreEqual('Größe', TWithQualify.LeadingName('Größe^'));
  Assert.AreEqual('', TWithQualify.LeadingName('(A + B)'));
  Assert.AreEqual('', TWithQualify.LeadingName('@Wert'));
  Assert.AreEqual('', TWithQualify.LeadingName(''));
end;

procedure TWithQualifyTests.LaterElementGetsPrefix;
begin
  Assert.AreEqual('K.Adresse', Qualify(TTestSource.Lines([
    'procedure Zeige;',
    'begin',
    '  with K, |Adresse do',
    '    ShowMessage(Ort);',
    'end;']), 'Adresse', 'Adresse=0,Ort=1'));
  Assert.AreEqual('K.Adresse.Ort', Qualify(TTestSource.Lines([
    'procedure Zeige;',
    'begin',
    '  with K, Adresse do',
    '    ShowMessage(|Ort);',
    'end;']), 'Ort', 'Adresse=0,Ort=1'));
end;

end.
