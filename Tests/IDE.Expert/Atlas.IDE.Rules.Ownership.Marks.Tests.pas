unit Atlas.IDE.Rules.Ownership.Marks.Tests;

// Tests für die Marke „Wer gibt das frei?“ (#1877): Antwort lesen, Ton je Art, nur Problemfälle, Zeile nur mit
// gleichem Text, Beschriftung mit Behälter, Tooltip mit Weg und Sprung, wann neu gefragt wird.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Rules')]
  TAtlasOwnershipMarksTests = class
  public
    [Test]
    procedure ParseReadsSites;
    [Test]
    procedure ParseSkipsUnknownKindsAndBadAnswers;
    [Test]
    procedure ToneFollowsKind;
    [Test]
    procedure OnlyProblemsDropsGreen;
    [Test]
    procedure AtLineNeedsSameText;
    [Test]
    procedure CaptionNamesLineAndContainer;
    [Test]
    procedure LineJoinsMarksWithStrongestTone;
    [Test]
    procedure TipExplainsWayAndJump;
    [Test]
    procedure FetchAfterNewCheckOrOtherFile;
    [Test]
    procedure ArgumentsCarryUri;
    [Test]
    procedure LogicProviderReadsLikeMarksAndPlan;
    /// <summary>Die Marke im Editor fragt nur das Interface: Sicht, Beschriftung, Tooltip und Sprung (#3990).
    /// </summary>
    [Test]
    procedure LogicProviderForwardsMarkView;
    /// <summary>Klick, Rollen, gleiche Zeile und Tooltip-Schritt über das Interface (#3990).</summary>
    [Test]
    procedure LogicProviderForwardsPlan;
  end;

implementation

uses
  System.Generics.Collections, // Inline-Funktionen von TJSONArray (H2443)
  System.SysUtils,
  System.JSON,
  Atlas.IDE.Rules.Ownership.Contract,
  Atlas.IDE.Rules.Ownership.Marks,
  Atlas.IDE.Rules.Ownership.Plan,
  Atlas.IDE.Rules.Ownership.Providers.Logic;

const
  cAnswer = '{"uri":"file:///C:/P/U.pas","sites":[' +
    '{"line":16,"character":12,"endLine":16,"endCharacter":31,"lineText":"  FNamen := TStringList.Create;",' +
    '"className":"TStringList","target":"FNamen","kind":"destroy","freeLine":21,"detail":"Destroy",' +
    '"container":"ownsElements","containerOwner":""},' +
    '{"line":17,"character":10,"endLine":17,"endCharacter":29,"lineText":"  FAlt := TStringList.Create;",' +
    '"className":"TStringList","target":"FAlt","kind":"never","detail":"","rule":"field-not-freed",' +
    '"message":"FAlt wird nie freigegeben"},' +
    '{"line":30,"character":2,"endLine":30,"endCharacter":20,"lineText":"x","className":"TFoo","target":"",' +
    '"kind":"something","detail":""}]}';

function Texts: TAtlasOwnershipTexts;
begin
  Result := Default(TAtlasOwnershipTexts);
  Result.Labels[TAtlasOwnershipKind.InDestroy] := 'frei in Destroy, Z. %d';
  Result.Labels[TAtlasOwnershipKind.InFinally] := 'frei in finally, Z. %d';
  Result.Labels[TAtlasOwnershipKind.Freed] := 'frei, Z. %d';
  Result.Labels[TAtlasOwnershipKind.Owner] := 'Owner %s';
  Result.Labels[TAtlasOwnershipKind.OwnedList] := 'gehört %s';
  Result.Labels[TAtlasOwnershipKind.RefCounted] := 'Referenzzählung';
  Result.Labels[TAtlasOwnershipKind.Returned] := 'an Aufrufer zurückgegeben';
  Result.Labels[TAtlasOwnershipKind.Passed] := 'weitergegeben an %s';
  Result.Labels[TAtlasOwnershipKind.Unknown] := 'unklar';
  Result.Labels[TAtlasOwnershipKind.Never] := 'nie freigegeben';
  Result.Labels[TAtlasOwnershipKind.FreedBy] := 'frei in %s';
  Result.Labels[TAtlasOwnershipKind.TakenBy] := 'übernommen von %s';
  Result.Labels[TAtlasOwnershipKind.Lent] := 'nur geliehen an %s';
  Result.FreedIn := 'frei in %s, Z. %d';
  Result.PassedSomewhere := 'weitergegeben';
  Result.Reasons[TAtlasOwnershipKind.InDestroy] := 'Destructor gibt frei.';
  Result.Reasons[TAtlasOwnershipKind.Never] := 'Regel %s meldet:';
  Result.ContainerLabels[TAtlasOwnershipContainer.OwnsElements] := ' · besitzt Elemente';
  Result.ContainerLabels[TAtlasOwnershipContainer.ElementsOwned] := ' · Elemente gehören %s';
  Result.ContainerReasons[TAtlasOwnershipContainer.OwnsElements] := 'Liste gibt Elemente frei.';
  Result.ContainerReasons[TAtlasOwnershipContainer.ElementsOwned] := 'Elemente gehören %s.';
  Result.Title := 'Wer gibt %s frei?';
  Result.Jump := 'Klick: Zeile %d';
end;

function Mark(AKind: TAtlasOwnershipKind): TAtlasOwnershipMark;
begin
  Result := Default(TAtlasOwnershipMark);
  Result.Kind := AKind;
  Result.FreeLine := -1;
  Result.Line := 3;
  Result.LineText := '  X := TFoo.Create;';
  Result.ClassName := 'TFoo';
end;

{ TAtlasOwnershipMarksTests }

procedure TAtlasOwnershipMarksTests.ParseReadsSites;
var
  mMarks: TArray<TAtlasOwnershipMark>;
begin
  mMarks := TAtlasOwnershipMarks.Parse(cAnswer);
  Assert.AreEqual(2, Integer(Length(mMarks)));
  Assert.AreEqual(16, mMarks[0].Line);
  Assert.AreEqual(12, mMarks[0].Character);
  Assert.AreEqual('  FNamen := TStringList.Create;', mMarks[0].LineText);
  Assert.AreEqual('FNamen', mMarks[0].Target);
  Assert.AreEqual<TAtlasOwnershipKind>(TAtlasOwnershipKind.InDestroy, mMarks[0].Kind);
  Assert.AreEqual(21, mMarks[0].FreeLine);
  Assert.AreEqual<TAtlasOwnershipContainer>(TAtlasOwnershipContainer.OwnsElements, mMarks[0].Container);
  Assert.AreEqual<TAtlasOwnershipKind>(TAtlasOwnershipKind.Never, mMarks[1].Kind);
  Assert.AreEqual(-1, mMarks[1].FreeLine);
  Assert.AreEqual('field-not-freed', mMarks[1].Rule);
  Assert.AreEqual('FAlt wird nie freigegeben', mMarks[1].Message);
end;

procedure TAtlasOwnershipMarksTests.ParseSkipsUnknownKindsAndBadAnswers;
begin
  Assert.AreEqual(0, Integer(Length(TAtlasOwnershipMarks.Parse(''))));
  Assert.AreEqual(0, Integer(Length(TAtlasOwnershipMarks.Parse('kein JSON'))));
  Assert.AreEqual(0, Integer(Length(TAtlasOwnershipMarks.Parse('{"uri":"x"}'))));
  Assert.AreEqual(0, Integer(Length(TAtlasOwnershipMarks.Parse('{"sites":[{"kind":"destroy"}]}'))),
    'ohne Zeile');
end;

procedure TAtlasOwnershipMarksTests.ToneFollowsKind;
var
  mKind: TAtlasOwnershipKind;
begin
  for mKind in [TAtlasOwnershipKind.InDestroy, TAtlasOwnershipKind.InFinally, TAtlasOwnershipKind.Owner,
    TAtlasOwnershipKind.OwnedList, TAtlasOwnershipKind.RefCounted] do
  begin
    Assert.AreEqual<TAtlasOwnershipTone>(TAtlasOwnershipTone.Safe,
      Mark(mKind).Tone, TAtlasOwnershipMarks.cKindNames[mKind]);
  end;
  for mKind in [TAtlasOwnershipKind.Freed, TAtlasOwnershipKind.Returned, TAtlasOwnershipKind.Passed,
    TAtlasOwnershipKind.Unknown, TAtlasOwnershipKind.FreedBy, TAtlasOwnershipKind.TakenBy,
    TAtlasOwnershipKind.Lent] do
  begin
    Assert.AreEqual<TAtlasOwnershipTone>(TAtlasOwnershipTone.Elsewhere,
      Mark(mKind).Tone, TAtlasOwnershipMarks.cKindNames[mKind]);
  end;
  Assert.AreEqual<TAtlasOwnershipTone>(TAtlasOwnershipTone.Never, Mark(TAtlasOwnershipKind.Never).Tone);
end;

procedure TAtlasOwnershipMarksTests.OnlyProblemsDropsGreen;
var
  mMarks: TArray<TAtlasOwnershipMark>;
begin
  mMarks := TAtlasOwnershipMarks.Parse(cAnswer);
  Assert.AreEqual(2, Integer(Length(TAtlasOwnershipMarks.Visible(mMarks, False))));
  mMarks := TAtlasOwnershipMarks.Visible(mMarks, True);
  Assert.AreEqual(1, Integer(Length(mMarks)));
  Assert.AreEqual('FAlt', mMarks[0].Target);
end;

procedure TAtlasOwnershipMarksTests.AtLineNeedsSameText;
var
  mMarks: TArray<TAtlasOwnershipMark>;
begin
  mMarks := TAtlasOwnershipMarks.Parse(cAnswer);
  Assert.AreEqual(1, Integer(Length(TAtlasOwnershipMarks.AtLine(mMarks, 16, '  FNamen := TStringList.Create;  '))),
    'Leerraum am Ende zählt nicht');
  Assert.AreEqual(0, Integer(Length(TAtlasOwnershipMarks.AtLine(mMarks, 16, '  FNamen := nil;'))),
    'Zeile geändert');
  Assert.AreEqual(0, Integer(Length(TAtlasOwnershipMarks.AtLine(mMarks, 15, '  FNamen := TStringList.Create;'))),
    'andere Zeile');
end;

procedure TAtlasOwnershipMarksTests.CaptionNamesLineAndContainer;
var
  mMark: TAtlasOwnershipMark;
begin
  mMark := Mark(TAtlasOwnershipKind.InDestroy);
  mMark.FreeLine := 47;
  Assert.AreEqual('frei in Destroy, Z. 48', TAtlasOwnershipMarks.Caption(mMark, Texts));
  mMark.Kind := TAtlasOwnershipKind.Freed;
  mMark.Detail := 'Clear';
  Assert.AreEqual('frei in Clear, Z. 48', TAtlasOwnershipMarks.Caption(mMark, Texts));
  mMark.Detail := '';
  Assert.AreEqual('frei, Z. 48', TAtlasOwnershipMarks.Caption(mMark, Texts));
  mMark.Kind := TAtlasOwnershipKind.Passed;
  Assert.AreEqual('weitergegeben', TAtlasOwnershipMarks.Caption(mMark, Texts));
  mMark.Detail := 'Registry.Add';
  Assert.AreEqual('weitergegeben an Registry.Add', TAtlasOwnershipMarks.Caption(mMark, Texts));
  mMark.Kind := TAtlasOwnershipKind.FreedBy;
  mMark.Detail := 'Weiter › Weg';
  Assert.AreEqual('frei in Weiter › Weg', TAtlasOwnershipMarks.Caption(mMark, Texts));
  mMark.Kind := TAtlasOwnershipKind.TakenBy;
  mMark.Detail := 'THalter.Create';
  Assert.AreEqual('übernommen von THalter.Create', TAtlasOwnershipMarks.Caption(mMark, Texts));
  mMark.Kind := TAtlasOwnershipKind.Lent;
  mMark.Detail := 'StrBreakApart';
  Assert.AreEqual('nur geliehen an StrBreakApart', TAtlasOwnershipMarks.Caption(mMark, Texts));
  mMark.Kind := TAtlasOwnershipKind.Owner;
  mMark.Detail := 'Self';
  Assert.AreEqual('Owner Self', TAtlasOwnershipMarks.Caption(mMark, Texts));
  mMark.Kind := TAtlasOwnershipKind.OwnedList;
  mMark.Detail := 'FItems';
  mMark.Container := TAtlasOwnershipContainer.ElementsOwned;
  mMark.ContainerOwner := 'FAlle';
  Assert.AreEqual('gehört FItems · Elemente gehören FAlle', TAtlasOwnershipMarks.Caption(mMark, Texts));
end;

procedure TAtlasOwnershipMarksTests.LineJoinsMarksWithStrongestTone;
var
  mMarks: TArray<TAtlasOwnershipMark>;
begin
  mMarks := [Mark(TAtlasOwnershipKind.RefCounted), Mark(TAtlasOwnershipKind.Returned)];
  Assert.AreEqual('Referenzzählung | an Aufrufer zurückgegeben', TAtlasOwnershipMarks.LineCaption(mMarks, Texts));
  Assert.AreEqual<TAtlasOwnershipTone>(TAtlasOwnershipTone.Elsewhere, TAtlasOwnershipMarks.LineTone(mMarks));
  mMarks := mMarks + [Mark(TAtlasOwnershipKind.Never)];
  Assert.AreEqual<TAtlasOwnershipTone>(TAtlasOwnershipTone.Never, TAtlasOwnershipMarks.LineTone(mMarks));
  Assert.AreEqual<TAtlasOwnershipTone>(TAtlasOwnershipTone.Safe, TAtlasOwnershipMarks.LineTone(nil));
  Assert.AreEqual(-1, TAtlasOwnershipMarks.JumpLine(mMarks));
  mMarks[1].FreeLine := 9;
  Assert.AreEqual(9, TAtlasOwnershipMarks.JumpLine(mMarks));
end;

procedure TAtlasOwnershipMarksTests.TipExplainsWayAndJump;
var
  mMarks: TArray<TAtlasOwnershipMark>;
  mText: string;
begin
  mMarks := TAtlasOwnershipMarks.Parse(cAnswer);
  Assert.AreEqual('Wer gibt FNamen frei?', TAtlasOwnershipMarks.TipTitle(mMarks, Texts));
  mText := TAtlasOwnershipMarks.TipText([mMarks[0]], Texts);
  Assert.IsTrue(mText.StartsWith('TStringList: frei in Destroy, Z. 22 · besitzt Elemente'), mText);
  Assert.IsTrue(mText.Contains('Destructor gibt frei.'), mText);
  Assert.IsTrue(mText.Contains('Liste gibt Elemente frei.'), mText);
  Assert.IsTrue(mText.EndsWith('Klick: Zeile 22'), mText);
  mText := TAtlasOwnershipMarks.TipText([mMarks[1]], Texts);
  Assert.IsTrue(mText.Contains('Regel field-not-freed meldet:' + sLineBreak + 'FAlt wird nie freigegeben'), mText);
  Assert.IsFalse(mText.Contains('Klick'), 'ohne Freigabe kein Sprung');
  mMarks[1].Target := '';
  Assert.AreEqual('Wer gibt TStringList frei?', TAtlasOwnershipMarks.TipTitle([mMarks[1]], Texts));
  Assert.AreEqual('', TAtlasOwnershipMarks.TipTitle(nil, Texts));
end;

procedure TAtlasOwnershipMarksTests.FetchAfterNewCheckOrOtherFile;
var
  mFetch: TAtlasOwnershipFetch;
begin
  mFetch := Default(TAtlasOwnershipFetch);
  Assert.IsFalse(mFetch.Due('', '', 0), 'ohne Datei');
  Assert.IsTrue(mFetch.Due('C:\P\U.pas', '', 0), 'erste Datei');
  mFetch.Asked('C:\P\U.pas', '', 0);
  Assert.IsFalse(mFetch.Due('C:\P\U.pas', '', 0), 'gleicher Stand');
  Assert.IsTrue(mFetch.Due('C:\P\U.pas', 'c:\p\u.pas', 10), 'neue Prüfung');
  mFetch.Asked('C:\P\U.pas', 'c:\p\u.pas', 10);
  Assert.IsFalse(mFetch.Due('C:\P\U.pas', 'c:\p\u.pas', 10), 'gefragt');
  Assert.IsFalse(mFetch.Due('C:\P\U.pas', 'C:\P\V.pas', 20), 'Prüfung einer anderen Datei');
  Assert.IsTrue(mFetch.Due('C:\P\V.pas', 'C:\P\V.pas', 20), 'andere Datei vorn');
  mFetch.Reset;
  Assert.IsTrue(mFetch.Due('C:\P\U.pas', 'c:\p\u.pas', 10), 'nach Reset');
end;

procedure TAtlasOwnershipMarksTests.ArgumentsCarryUri;
var
  mValue: TJSONValue;
begin
  // Schrägstriche darf ToJSON maskieren; es zählt der gelesene Wert.
  mValue := TJSONObject.ParseJSONValue(TAtlasOwnershipMarks.Arguments('file:///C:/P/%C3%9Cber.pas'));
  try
    Assert.IsTrue(mValue is TJSONArray);
    Assert.AreEqual(1, TJSONArray(mValue).Count);
    Assert.AreEqual('file:///C:/P/%C3%9Cber.pas', TJSONArray(mValue).Items[0].Value);
  finally
    mValue.Free;
  end;
end;

procedure TAtlasOwnershipMarksTests.LogicProviderReadsLikeMarksAndPlan;
var
  mLogic: IAtlasOwnershipLogic;
  mMarks: TArray<TAtlasOwnershipMark>;
begin
  mLogic := TAtlasOwnershipLogic.Create;
  mMarks := mLogic.Parse(cAnswer);
  Assert.AreEqual(Integer(Length(TAtlasOwnershipMarks.Parse(cAnswer))), Integer(Length(mMarks)));
  Assert.AreEqual(TAtlasOwnershipMarks.Arguments('file:///C:/P/U.pas'), mLogic.Arguments('file:///C:/P/U.pas'));
  Assert.IsTrue(TAtlasOwnershipPlan.MarksFile('C:\P\U.pas') = mLogic.MarksFile('C:\P\U.pas'));
  Assert.IsTrue(TAtlasOwnershipPlan.Wanted(True, True, False) = mLogic.Wanted(True, True, False));
  mMarks := nil;
end;

procedure TAtlasOwnershipMarksTests.LogicProviderForwardsMarkView;
var
  mLogic: IAtlasOwnershipLogic;
  mMarks: TArray<TAtlasOwnershipMark>;
  mLine: TArray<TAtlasOwnershipMark>;
begin
  mLogic := TAtlasOwnershipLogic.Create;
  mMarks := mLogic.Parse(cAnswer);
  Assert.AreEqual(2, Integer(Length(mLogic.Visible(mMarks, False))));
  Assert.AreEqual(1, Integer(Length(mLogic.Visible(mMarks, True))), 'nur Problemfälle');
  Assert.AreEqual('FAlt', mLogic.Visible(mMarks, True)[0].Target);
  mLine := mLogic.AtLine(mMarks, 16, '  FNamen := TStringList.Create;');
  Assert.AreEqual(1, Integer(Length(mLine)));
  Assert.AreEqual(0, Integer(Length(mLogic.AtLine(mMarks, 16, '  FNamen := nil;'))), 'Zeile geändert');
  Assert.AreEqual('frei in Destroy, Z. 22 · besitzt Elemente', mLogic.LineCaption(mLine, Texts));
  Assert.AreEqual<TAtlasOwnershipTone>(TAtlasOwnershipTone.Safe, mLogic.LineTone(mLine));
  Assert.AreEqual<TAtlasOwnershipTone>(TAtlasOwnershipTone.Never, mLogic.LineTone(mMarks));
  Assert.AreEqual(21, mLogic.JumpLine(mLine));
  Assert.AreEqual('Wer gibt FNamen frei?', mLogic.TipTitle(mLine, Texts));
  Assert.IsTrue(mLogic.TipText(mLine, Texts).EndsWith('Klick: Zeile 22'), mLogic.TipText(mLine, Texts));
end;

procedure TAtlasOwnershipMarksTests.LogicProviderForwardsPlan;
var
  mLogic: IAtlasOwnershipLogic;
begin
  mLogic := TAtlasOwnershipLogic.Create;
  Assert.IsTrue(mLogic.Wanted(True, True, False));
  Assert.IsFalse(mLogic.Wanted(True, True, True), 'abgeschaltet');
  Assert.IsTrue(mLogic.MarksFile('C:\P\App.dpr'));
  Assert.IsFalse(mLogic.MarksFile('C:\P\Pkg.dpk'));
  Assert.IsTrue(mLogic.ClickJumps(True, False, True, True));
  Assert.IsFalse(mLogic.ClickJumps(True, True, True, True), 'mit Strg');
  Assert.IsTrue(mLogic.ForgetsHits(True, 10, 11));
  Assert.IsFalse(mLogic.ForgetsHits(True, 10, 10));
  Assert.AreEqual(1, mLogic.SameLine(TArray<Integer>.Create(4, 7, 9), 7));
  Assert.AreEqual(-1, mLogic.SameLine(TArray<Integer>.Create(4, 7, 9), 8));
  Assert.AreEqual(Ord(TAtlasOwnershipTipStep.Show), Ord(mLogic.TipStep(True, False, 1000, 1500, 500)));
  Assert.AreEqual(Ord(TAtlasOwnershipTipStep.Stay), Ord(mLogic.TipStep(True, False, 1000, 1499, 500)));
  Assert.AreEqual(Ord(TAtlasOwnershipTipStep.Close), Ord(mLogic.TipStep(False, True, 0, 0, 500)));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasOwnershipMarksTests);

end.
