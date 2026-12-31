unit Editing.Internals.OutToResult.Tests;

// Tests für die Bausteine von „out-Parameter zum Rückgabewert machen“ und zurück (#2152) in einer Datei: Angebot am
// Kopf, Zuweisung an den Funktionsnamen, Hilfsvariable im var-Abschnitt ohne Inline-Variablen, Abbruch in
// Schleifenköpfen, hinter and/or und außerhalb einer Anweisungsliste, inherited ohne Namen.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TOutToResultTests = class
  public
    [Test]
    procedure OfferOnKeywordNameAndParameter;
    [Test]
    procedure DefaultAtEndBlocksResultToOut;
    [Test]
    procedure FunctionNameAssignmentBecomesParameter;
    [Test]
    procedure TemporaryGoesToVarSectionWithoutInlineVar;
    [Test]
    procedure LoopConditionIsRefused;
    [Test]
    procedure CallAfterAndIsRefused;
    [Test]
    procedure SingleStatementOfIfIsRefused;
    [Test]
    procedure BareInheritedAssignsResult;
    /// <summary>Steht das Ziel der Zuweisung auch in den Argumenten, läuft der Aufruf über eine Hilfsvariable
    /// (#4528).</summary>
    [Test]
    procedure TargetInArgumentsGoesThroughTemporary;
    /// <summary>Result eines anderen Typs als der Funktion läuft über eine Hilfsvariable, gleicher Typ direkt (#4591).
    /// </summary>
    [Test]
    procedure ResultOfOtherTypeGoesThroughTemporary;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.TreeCache,
  Editing.Internals.OutToResult;

const
  cFile = 'C:\P\Einheit.pas';

function OfferAt(const AText: string; ALine, ACharacter: Integer; out AOffer: TOutToResultOffer): Boolean;
var
  mTree: TSyntaxTree;
begin
  mTree := TSyntaxTreeCache.Parse(AText);
  try
    Result := TOutToResult.Offer(AText, mTree, TTextPosition.Create(ALine, ACharacter), AOffer);
  finally
    mTree.Free;
  end;
end;

/// <summary>Neuer Text nach Kopf (Zeile AHeaderLine, Rumpf) und den Aufrufen an ACalls (Zeile, Zeichen).</summary>
function Rewrite(const AText: string; AHeaderLine: Integer; const ACalls: array of TTextPosition;
  AInlineVar: Boolean; const ATargets: TFunc<Integer, TOutToResultTargetKind> = nil): string;
var
  mTree: TSyntaxTree;
  mOffer: TOutToResultOffer;
  mFile: TOutToResultFile;
  mOptions: TOutToResultOptions;
  mCall: TTextPosition;
begin
  mTree := TSyntaxTreeCache.Parse(AText);
  try
    Assert.IsTrue(TOutToResult.Offer(AText, mTree, TTextPosition.Create(AHeaderLine, 1), mOffer));
    mOptions := Default(TOutToResultOptions);
    mOptions.InlineVar := AInlineVar;
    mOptions.Targets := ATargets;
    mFile := TOutToResultFile.Create(cFile, AText, mTree, mOffer, mOptions);
    try
      mFile.AddHeader(mOffer.NamePosition, True);
      for mCall in ACalls do
      begin
        mFile.AddCall(mCall);
      end;
      Result := mFile.NewText;
    finally
      mFile.Free;
    end;
  finally
    mTree.Free;
  end;
end;

const
  cZahl =
    'unit Einheit;'#10 +                                  // 0
    'interface'#10 +                                      // 1
    'implementation'#10 +                                 // 2
    'function Zahl(A: Integer): Integer;'#10 +            // 3
    'begin'#10 +                                          // 4
    '  Zahl := A + 1;'#10 +                               // 5
    'end;'#10 +                                           // 6
    'procedure Nutze;'#10 +                               // 7
    'var'#10 +                                            // 8
    '  I: Integer;'#10 +                                  // 9
    'begin'#10 +                                          // 10
    '  I := 0;'#10 +                                      // 11
    '  if (I > 0) and (Zahl(I) > 1) then'#10 +            // 12
    '    I := 1;'#10 +                                    // 13
    '  while Zahl(I) < 3 do'#10 +                         // 14
    '    Inc(I);'#10 +                                    // 15
    '  if I = 2 then'#10 +                                // 16
    '    Zahl(5);'#10 +                                   // 17
    '  Writeln(Zahl(I));'#10 +                            // 18
    'end;'#10 +
    'end.'#10;

  cDoppelt =
    'unit Einheit;'#10 +                                  // 0
    'interface'#10 +                                      // 1
    'implementation'#10 +                                 // 2
    'function Klein(const A: string): string;'#10 +       // 3
    'begin'#10 +                                          // 4
    '  Result := A;'#10 +                                 // 5
    'end;'#10 +                                           // 6
    'function Nutze(const S: string): string;'#10 +       // 7
    'begin'#10 +                                          // 8
    '  Result := Klein(Result + ''x'');'#10 +              // 9
    '  Result := Klein(S);'#10 +                          // 10
    'end;'#10 +
    'end.'#10;

procedure TOutToResultTests.OfferOnKeywordNameAndParameter;
var
  mOffer: TOutToResultOffer;
begin
  Assert.IsTrue(OfferAt(cZahl, 3, 2, mOffer));
  Assert.AreEqual(Ord(TOutToResultDirection.ResultToOut), Ord(mOffer.Direction));
  Assert.AreEqual('AResult', mOffer.ParameterName);
  Assert.AreEqual('Integer', mOffer.TypeName);
  Assert.AreEqual('', mOffer.Disabled);
  Assert.AreEqual(3, mOffer.NamePosition.Line);
  Assert.AreEqual(9, mOffer.NamePosition.Character);
  Assert.IsTrue(OfferAt(cZahl, 3, 15, mOffer));
  // Im Rumpf gibt es kein Angebot.
  Assert.IsFalse(OfferAt(cZahl, 5, 4, mOffer));
  Assert.IsTrue(OfferAt('unit U; interface procedure P(X: Integer; out AText: string); implementation end.', 0, 30,
    mOffer));
  Assert.AreEqual(Ord(TOutToResultDirection.OutToResult), Ord(mOffer.Direction));
  Assert.AreEqual(1, mOffer.Parameter);
  Assert.AreEqual('AText', mOffer.ParameterName);
  Assert.AreEqual('string', mOffer.TypeName);
  Assert.IsTrue(OfferAt('unit U; interface procedure P(out ABuffer); implementation end.', 0, 30, mOffer));
  Assert.AreEqual('Der out-Parameter ABuffer hat keinen Typ', mOffer.Disabled);
end;

procedure TOutToResultTests.DefaultAtEndBlocksResultToOut;
var
  mOffer: TOutToResultOffer;
begin
  Assert.IsTrue(OfferAt('unit U; interface function F(A: Integer = 0): Integer; implementation end.', 0, 28, mOffer));
  Assert.AreEqual('Der letzte Parameter hat einen Standardwert; ein out-Parameter dahinter geht nicht',
    mOffer.Disabled);
end;

procedure TOutToResultTests.FunctionNameAssignmentBecomesParameter;
var
  mText: string;
begin
  mText := Rewrite(cZahl, 3, [TTextPosition.Create(18, 10)], True);
  Assert.Contains(mText, 'procedure Zahl(A: Integer; out AResult: Integer);'#10'begin'#10 +
    '  AResult := A + 1;'#10, mText);
  Assert.Contains(mText, '  var mZahl: Integer;'#10'  Zahl(I, mZahl);'#10'  Writeln(mZahl);'#10, mText);
end;

procedure TOutToResultTests.TemporaryGoesToVarSectionWithoutInlineVar;
var
  mText: string;
begin
  mText := Rewrite(cZahl, 3, [TTextPosition.Create(18, 10)], False);
  Assert.Contains(mText, 'var'#10'  I: Integer;'#10'  mZahl: Integer;'#10, mText);
  Assert.Contains(mText, '  Zahl(I, mZahl);'#10'  Writeln(mZahl);'#10, mText);
end;

procedure TOutToResultTests.LoopConditionIsRefused;
begin
  Assert.WillRaiseWithMessage(
    procedure
    begin
      Rewrite(cZahl, 3, [TTextPosition.Create(14, 8)], True);
    end, EOutToResult, 'Einheit.pas, Zeile 15: Aufruf in der Bedingung einer Schleife');
end;

procedure TOutToResultTests.CallAfterAndIsRefused;
begin
  Assert.WillRaiseWithMessage(
    procedure
    begin
      Rewrite(cZahl, 3, [TTextPosition.Create(12, 18)], True);
    end, EOutToResult, 'Einheit.pas, Zeile 13: Aufruf hinter and/or oder in einem bedingten Ausdruck (würde sonst ' +
    'immer ausgewertet)');

end;

procedure TOutToResultTests.SingleStatementOfIfIsRefused;
begin
  Assert.WillRaiseWithMessage(
    procedure
    begin
      Rewrite(cZahl, 3, [TTextPosition.Create(17, 4)], True);
    end, EOutToResult, 'Einheit.pas, Zeile 18: Die Anweisung steht nicht in einer Anweisungsliste (erst begin … ' +
    'end setzen)');
end;

procedure TOutToResultTests.BareInheritedAssignsResult;
const
  cText =
    'unit U;'#10 +                                                 // 0
    'interface'#10 +                                               // 1
    'type'#10 +                                                    // 2
    '  TB = class(TA)'#10 +                                        // 3
    '    procedure Lies(AId: Integer; out AText: string); override;'#10 + // 4
    '  end;'#10 +                                                  // 5
    'implementation'#10 +                                          // 6
    'procedure TB.Lies(AId: Integer; out AText: string);'#10 +     // 7
    'begin'#10 +
    '  inherited;'#10 +
    '  AText := AText + ''.'';'#10 +
    'end;'#10 +
    'end.'#10;
var
  mText: string;
begin
  mText := Rewrite(cText, 7, [], False);
  Assert.Contains(mText, 'function TB.Lies(AId: Integer): string;'#10'begin'#10 +
    '  Result := inherited Lies(AId);'#10'  Result := Result + ''.'';'#10, mText);
end;

procedure TOutToResultTests.TargetInArgumentsGoesThroughTemporary;
var
  mText: string;
begin
  mText := Rewrite(cDoppelt, 3, [TTextPosition.Create(9, 12)], True);
  Assert.Contains(mText, '  var mKlein: string;'#10'  Klein(Result + ''x'', mKlein);'#10'  Result := mKlein;'#10, mText);
  // Ohne das Ziel in den Argumenten bleibt es beim direkten Aufruf.
  mText := Rewrite(cDoppelt, 3, [TTextPosition.Create(10, 12)], True);
  Assert.Contains(mText, '  Klein(S, Result);'#10, mText);
end;

procedure TOutToResultTests.ResultOfOtherTypeGoesThroughTemporary;
var
  mText: string;
begin
  mText := Rewrite(cDoppelt, 3, [TTextPosition.Create(10, 12)], True,
    function(AOffset: Integer): TOutToResultTargetKind
    begin
      Result := TOutToResultTargetKind.Other;
    end);
  Assert.Contains(mText, '  var mKlein: string;'#10'  Klein(S, mKlein);'#10'  Result := mKlein;'#10, mText);
  mText := Rewrite(cDoppelt, 3, [TTextPosition.Create(10, 12)], True,
    function(AOffset: Integer): TOutToResultTargetKind
    begin
      Result := TOutToResultTargetKind.SameTypeVariable;
    end);
  Assert.Contains(mText, '  Klein(S, Result);'#10, mText);
end;

initialization
  TDUnitX.RegisterTestFixture(TOutToResultTests);

end.
