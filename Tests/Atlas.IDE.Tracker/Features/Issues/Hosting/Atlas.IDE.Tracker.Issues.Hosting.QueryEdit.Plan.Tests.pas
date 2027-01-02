/// <summary>Tests der Regeln des Eingabefelds für Abfragen (#2438), ohne VCL.</summary>
unit Atlas.IDE.Tracker.Issues.Hosting.QueryEdit.Plan.Tests;

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Wann die Liste aufgeht und was ihre Tasten tun.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasQueryListPlanTests = class
  public
    /// <summary>Im Wort und direkt hinter dem Doppelpunkt geht die Liste von selbst auf.</summary>
    [Test]
    procedure OpensInAWordAndBehindTheColon;
    /// <summary>An leeren Stellen und hinter fertigen Werten bleibt sie zu.</summary>
    [Test]
    procedure StaysClosedElsewhere;
    /// <summary>Strg+Leertaste öffnet überall, ohne Vorschläge aber nie.</summary>
    [Test]
    procedure OnDemandOpensAnywhere;
    /// <summary>Der einzige Vorschlag steht schon da: keine Liste.</summary>
    [Test]
    procedure TypedAnswerShowsNoList;
    /// <summary>Tasten bei offener Liste.</summary>
    [Test]
    procedure KeysOfTheOpenList;
    /// <summary>Ohne Liste bleiben Enter, Esc und Tab beim Dialog; nur Strg+Leertaste gehört dem Feld.</summary>
    [Test]
    procedure KeysWithoutList;
    /// <summary>Wählen endet an den Rändern der Liste.</summary>
    [Test]
    procedure SelectionStaysInTheList;
    /// <summary>Nach einem Feldnamen mit Doppelpunkt geht die Liste mit seinen Werten weiter, nach einem Wert
    /// nicht.</summary>
    [Test]
    procedure FieldNameGoesOnWithItsValues;
  end;

  /// <summary>Fehlerstellen und ihr Ersatz.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasQueryErrorPlanTests = class
  public
    /// <summary>Nur eine Antwort zum angezeigten Text zählt.</summary>
    [Test]
    procedure AnswerBelongsToTheShownText;
    /// <summary>Die Stelle an der Einfügemarke bleibt ohne Welle, solange es dort Vorschläge gibt.</summary>
    [Test]
    procedure PlaceBeingTypedIsHidden;
    /// <summary>Fehlerstelle unter einem Zeichen.</summary>
    [Test]
    procedure FindsTheErrorAtACharacter;
    /// <summary>Der Ersatz ist der ähnlichste Vorschlag; Gleichstand: der erste.</summary>
    [Test]
    procedure BestMatchIsTheClosest;
    /// <summary>Zu verschiedene, gleiche und fremde Vorschläge sind kein Ersatz.</summary>
    [Test]
    procedure NoMatchWhenTooDifferent;
    /// <summary>Gefragt wird hinter dem ersten Zeichen der Fehlerstelle.</summary>
    [Test]
    procedure ProbeStartsInTheErrorPlace;
    /// <summary>Ein Ersatz bleibt gemerkt, solange der Text gleich bleibt, auch „keiner“.</summary>
    [Test]
    procedure ReplacementsBelongToOneText;
  end;

  /// <summary>Weitertippen und Lage von Liste und Wellenlinie.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasQueryTypingPlanTests = class
  public
    /// <summary>Beim Weitertippen im Wort bleiben die Vorschläge, die noch passen.</summary>
    [Test]
    procedure TypingNarrowsTheSuggestions;
    /// <summary>Auch die Rücktaste behält sie; die ergänzte Einfügemarke bleibt.</summary>
    [Test]
    procedure BackspaceKeepsTheSuggestions;
    /// <summary>Fehlerstellen neben dem Wort wandern mit, die getippte entfällt.</summary>
    [Test]
    procedure ErrorsMoveWithTheText;
    /// <summary>Ein anders geänderter Text beginnt leer.</summary>
    [Test]
    procedure OtherTextStartsEmpty;
    /// <summary>Gleicher Text, andere Einfügemarke: nur die Fehlerstellen bleiben.</summary>
    [Test]
    procedure MovedCaretKeepsTheErrors;
    /// <summary>Die Wellenlinie geht auf und ab und endet an der Stelle.</summary>
    [Test]
    procedure WaveStaysInItsPlace;
    /// <summary>Die Liste steht unter dem Feld, ohne Platz darüber, nie über den Rand.</summary>
    [Test]
    procedure ListFitsIntoTheForm;
  end;

implementation

uses
  System.Classes,
  System.SysUtils,
  System.Types,
  Atlas.IDE.Tracker.Issues.Contract.QueryAssist,
  Atlas.IDE.Tracker.Issues.Hosting.QueryEdit.Plan;

const
  /// <summary>Virtueller Tastencode von F5.</summary>
  cKeyF5 = 116;

/// <summary>Antwort zu AText mit Einfügemarke am Ende und den Vorschlägen AOptions ab AStart.</summary>
function AnswerOf(const AText: string; AStart: Integer; const AOptions: TArray<string>): TAtlasQueryAnswer;
var
  mIndex: Integer;
begin
  Result := TAtlasQueryAnswer.None(AText, Length(AText));
  SetLength(Result.Suggestions, Length(AOptions));
  for mIndex := 0 to High(AOptions) do
  begin
    Result.Suggestions[mIndex] := TAtlasQuerySuggestion.Create(AOptions[mIndex], '',
      TAtlasQueryRange.Create(AStart, Length(AText) - AStart));
  end;
end;

/// <summary>Geht die Liste von selbst auf, wenn AText mit Einfügemarke ACaret einen Vorschlag hat?</summary>
function Opens(const AText: string; ACaret: Integer): Boolean;
var
  mAnswer: TAtlasQueryAnswer;
begin
  mAnswer := AnswerOf(AText, Length(AText), ['Vorschlag']);
  mAnswer.Caret := ACaret;
  Result := TAtlasQueryEditPlan.ShowsList(mAnswer, False);
end;

/// <summary>Taste AKey ohne Umschalter.</summary>
function KeyOf(AKey: Word; AListShown: Boolean): TAtlasQueryKey;
begin
  Result := TAtlasQueryEditPlan.KeyAction(AKey, [], AListShown);
end;

/// <summary>Prüft die Wirkung einer Taste.</summary>
procedure CheckKey(AExpected, AActual: TAtlasQueryKey; const AHint: string);
begin
  Assert.AreEqual(Ord(AExpected), Ord(AActual), AHint);
end;

/// <summary>Sichtbare Fehlerstellen von AAnswer bei Einfügemarke ACaret als „Anfang+Länge“, mit Semikolon.</summary>
function Marked(const AAnswer: TAtlasQueryAnswer; ACaret: Integer): string;
var
  mRange: TAtlasQueryRange;
begin
  Result := '';
  for mRange in TAtlasQueryEditPlan.VisibleErrors(AAnswer, ACaret) do
  begin
    Result := Result + Format('%d+%d;', [mRange.Start, mRange.Length]);
  end;
end;

/// <summary>Vorschläge von AAnswer als „Wort@Anfang+Länge“, mit Semikolon.</summary>
function Offered(const AAnswer: TAtlasQueryAnswer): string;
var
  mItem: TAtlasQuerySuggestion;
begin
  Result := '';
  for mItem in AAnswer.Suggestions do
  begin
    Result := Result + Format('%s@%d+%d;', [mItem.Option, mItem.Completion.Start, mItem.Completion.Length]);
  end;
end;

/// <summary>Rechteck als „links,oben,rechts,unten“.</summary>
function Box(const ARect: TRect): string;
begin
  Result := Format('%d,%d,%d,%d', [ARect.Left, ARect.Top, ARect.Right, ARect.Bottom]);
end;

/// <summary>Ersatz für das Wort ab AStart am Ende von AText unter den Vorschlägen AOptions.</summary>
function BestOf(const AText: string; AStart: Integer; const AOptions: TArray<string>): string;
begin
  Result := TAtlasQueryEditPlan.BestMatch(AnswerOf(AText, AStart, AOptions),
    TAtlasQueryRange.Create(AStart, Length(AText) - AStart));
end;

{ TAtlasQueryListPlanTests }

procedure TAtlasQueryListPlanTests.OpensInAWordAndBehindTheColon;
begin
  Assert.IsTrue(Opens('Sta', 3), 'am Ende des Worts');
  Assert.IsTrue(Opens('Status', 3), 'mitten im Wort');
  Assert.IsTrue(Opens('Status:', 7), 'hinter dem Doppelpunkt');
  Assert.IsTrue(Opens('Status: ', 8), 'hinter Doppelpunkt und Leerzeichen');
  Assert.IsTrue(Opens('Status: Größ', 12), 'Umlaut');
  Assert.IsTrue(Opens('#', 1), 'Raute');
  Assert.IsTrue(Opens('Status: {', 9), 'geschweifte Klammer');
end;

procedure TAtlasQueryListPlanTests.StaysClosedElsewhere;
begin
  Assert.IsFalse(Opens('', 0), 'leer');
  Assert.IsFalse(Opens('Status', 0), 'vor dem ersten Zeichen');
  Assert.IsFalse(Opens('Status: Offen ', 14), 'hinter dem Wert');
  Assert.IsFalse(Opens('Status:  ', 9), 'zwei Leerzeichen');
  Assert.IsFalse(Opens('Status: {in Arbeit}', 19), 'hinter der Klammer');
  Assert.IsFalse(Opens('Status', 99), 'hinter dem Text');
end;

procedure TAtlasQueryListPlanTests.OnDemandOpensAnywhere;
begin
  Assert.IsTrue(TAtlasQueryEditPlan.ShowsList(AnswerOf('', 0, ['Status']), True));
  Assert.IsFalse(TAtlasQueryEditPlan.ShowsList(AnswerOf('', 0, nil), True), 'ohne Vorschläge');
end;

procedure TAtlasQueryListPlanTests.TypedAnswerShowsNoList;
var
  mAnswer: TAtlasQueryAnswer;
begin
  Assert.IsFalse(TAtlasQueryEditPlan.ShowsList(AnswerOf('Status: Offen', 8, ['Offen']), False), 'gleich');
  Assert.IsFalse(TAtlasQueryEditPlan.ShowsList(AnswerOf('Status: offen', 8, ['Offen']), True), 'andere Schreibung');
  Assert.IsFalse(TAtlasQueryEditPlan.ShowsList(AnswerOf('Status: Offen', 8, ['Offene', 'Offen']), False),
    'Enter gehört dem Dialog, auch wenn es längere gibt');
  Assert.IsTrue(TAtlasQueryEditPlan.ShowsList(AnswerOf('Status: Offen', 8, ['Offene', 'Offen']), True), 'verlangt');
  Assert.IsTrue(TAtlasQueryEditPlan.ShowsList(AnswerOf('Status: Of', 8, ['Offen']), False), 'unvollständig');
  mAnswer := AnswerOf('Status: {in Arbeit', 8, ['in Arbeit']);
  mAnswer.Suggestions[0].Prefix := '{';
  mAnswer.Suggestions[0].Suffix := '} ';
  Assert.IsTrue(TAtlasQueryEditPlan.ShowsList(mAnswer, False), 'Klammer fehlt noch');
  mAnswer := AnswerOf('Status: {in Arbeit}', 8, ['in Arbeit']);
  mAnswer.Suggestions[0].Prefix := '{';
  mAnswer.Suggestions[0].Suffix := '} ';
  Assert.IsFalse(TAtlasQueryEditPlan.ShowsList(mAnswer, True), 'mit Klammern gleich');
end;

procedure TAtlasQueryListPlanTests.KeysOfTheOpenList;
begin
  CheckKey(TAtlasQueryKey.Up, KeyOf(TAtlasQueryEditPlan.cKeyUp, True), 'Auf');
  CheckKey(TAtlasQueryKey.Down, KeyOf(TAtlasQueryEditPlan.cKeyDown, True), 'Ab');
  CheckKey(TAtlasQueryKey.PageUp, KeyOf(TAtlasQueryEditPlan.cKeyPrior, True), 'Bild auf');
  CheckKey(TAtlasQueryKey.PageDown, KeyOf(TAtlasQueryEditPlan.cKeyNext, True), 'Bild ab');
  CheckKey(TAtlasQueryKey.Accept, KeyOf(TAtlasQueryEditPlan.cKeyReturn, True), 'Enter');
  CheckKey(TAtlasQueryKey.Accept, KeyOf(TAtlasQueryEditPlan.cKeyTab, True), 'Tab');
  CheckKey(TAtlasQueryKey.Close, KeyOf(TAtlasQueryEditPlan.cKeyEscape, True), 'Esc');
  CheckKey(TAtlasQueryKey.None, KeyOf(cKeyF5, True), 'andere Taste');
  CheckKey(TAtlasQueryKey.None, TAtlasQueryEditPlan.KeyAction(TAtlasQueryEditPlan.cKeyTab, [ssShift], True),
    'Umschalt+Tab');
end;

procedure TAtlasQueryListPlanTests.KeysWithoutList;
begin
  CheckKey(TAtlasQueryKey.None, KeyOf(TAtlasQueryEditPlan.cKeyReturn, False), 'Enter');
  CheckKey(TAtlasQueryKey.None, KeyOf(TAtlasQueryEditPlan.cKeyEscape, False), 'Esc');
  CheckKey(TAtlasQueryKey.None, KeyOf(TAtlasQueryEditPlan.cKeyTab, False), 'Tab');
  CheckKey(TAtlasQueryKey.None, KeyOf(TAtlasQueryEditPlan.cKeySpace, False), 'Leertaste');
  CheckKey(TAtlasQueryKey.Open, TAtlasQueryEditPlan.KeyAction(TAtlasQueryEditPlan.cKeySpace, [ssCtrl], False),
    'Strg+Leertaste');
  CheckKey(TAtlasQueryKey.Open, TAtlasQueryEditPlan.KeyAction(TAtlasQueryEditPlan.cKeySpace, [ssCtrl], True),
    'Strg+Leertaste mit Liste');
end;

procedure TAtlasQueryListPlanTests.SelectionStaysInTheList;
begin
  Assert.AreEqual(1, TAtlasQueryEditPlan.Moved(TAtlasQueryKey.Down, 0, 3));
  Assert.AreEqual(2, TAtlasQueryEditPlan.Moved(TAtlasQueryKey.Down, 2, 3));
  Assert.AreEqual(0, TAtlasQueryEditPlan.Moved(TAtlasQueryKey.Up, 0, 3));
  Assert.AreEqual(2, TAtlasQueryEditPlan.Moved(TAtlasQueryKey.PageDown, 0, 3));
  Assert.AreEqual(0, TAtlasQueryEditPlan.Moved(TAtlasQueryKey.PageUp, 2, 3));
  Assert.AreEqual(1, TAtlasQueryEditPlan.Moved(TAtlasQueryKey.Close, 1, 3), 'keine Bewegung');
  Assert.AreEqual(-1, TAtlasQueryEditPlan.Moved(TAtlasQueryKey.Down, -1, 0), 'leere Liste');
end;

procedure TAtlasQueryListPlanTests.FieldNameGoesOnWithItsValues;
var
  mItem: TAtlasQuerySuggestion;
begin
  mItem := TAtlasQuerySuggestion.Create('Status', '', TAtlasQueryRange.Create(0, 2));
  Assert.IsFalse(TAtlasQueryEditPlan.GoesOn(mItem));
  mItem.Suffix := ': ';
  Assert.IsTrue(TAtlasQueryEditPlan.GoesOn(mItem), 'Leerzeichen dahinter zählt nicht');
  mItem.Suffix := '} ';
  mItem.Prefix := 'Status: {';
  Assert.IsFalse(TAtlasQueryEditPlan.GoesOn(mItem), 'Doppelpunkt nur davor');
end;

{ TAtlasQueryErrorPlanTests }

procedure TAtlasQueryErrorPlanTests.AnswerBelongsToTheShownText;
var
  mAnswer: TAtlasQueryAnswer;
begin
  mAnswer := TAtlasQueryAnswer.None('Status: Of', 10);
  Assert.IsTrue(TAtlasQueryEditPlan.BelongsTo(mAnswer, 'Status: Of'));
  Assert.IsFalse(TAtlasQueryEditPlan.BelongsTo(mAnswer, 'Status: Off'));
  Assert.IsFalse(TAtlasQueryEditPlan.BelongsTo(mAnswer, 'status: Of'));
end;

procedure TAtlasQueryErrorPlanTests.PlaceBeingTypedIsHidden;
var
  mAnswer: TAtlasQueryAnswer;
begin
  mAnswer := AnswerOf('Foo: a Status: Of', 15, ['Offen']);
  mAnswer.Errors := [TAtlasQueryRange.Create(0, 3), TAtlasQueryRange.Create(15, 2)];
  Assert.AreEqual('0+3;', Marked(mAnswer, 17), 'Einfügemarke dahinter');
  Assert.AreEqual('0+3;', Marked(mAnswer, 15), 'Einfügemarke davor');
  Assert.AreEqual('0+3;15+2;', Marked(mAnswer, 14), 'Einfügemarke woanders');
  // Zu dieser Stelle gibt es keine Vorschläge.
  Assert.AreEqual('0+3;15+2;', Marked(mAnswer, 2), 'andere Fehlerstelle');
  mAnswer.Suggestions := nil;
  Assert.AreEqual('0+3;15+2;', Marked(mAnswer, 17), 'ohne Vorschläge');
end;

procedure TAtlasQueryErrorPlanTests.FindsTheErrorAtACharacter;
var
  mErrors: TArray<TAtlasQueryRange>;
  mRange: TAtlasQueryRange;
begin
  mErrors := [TAtlasQueryRange.Create(0, 3), TAtlasQueryRange.Create(8, 4)];
  Assert.IsTrue(TAtlasQueryEditPlan.ErrorAt(mErrors, 11, mRange));
  Assert.AreEqual(8, mRange.Start);
  Assert.IsFalse(TAtlasQueryEditPlan.ErrorAt(mErrors, 12, mRange), 'dahinter');
  Assert.IsFalse(TAtlasQueryEditPlan.ErrorAt(mErrors, 3, mRange), 'dazwischen');
  Assert.IsFalse(TAtlasQueryEditPlan.ErrorAt(mErrors, -1, mRange), 'kein Zeichen');
end;

procedure TAtlasQueryErrorPlanTests.BestMatchIsTheClosest;
begin
  Assert.AreEqual('Offen', BestOf('Status: Offn', 8, ['Erledigt', 'Offen', 'Oft']));
  Assert.AreEqual('Behoben', BestOf('Status: Beohben', 8, ['Belegt', 'Behoben']), 'Drehung kostet zwei');
  Assert.AreEqual('ab', BestOf('ax', 0, ['ab', 'ay']), 'Gleichstand');
  Assert.AreEqual('in Arbeit', BestOf('Status: {in Arbiet}', 8, ['in Arbeit']), 'Klammern zählen nicht');
end;

procedure TAtlasQueryErrorPlanTests.NoMatchWhenTooDifferent;
begin
  Assert.AreEqual('', BestOf('Status: Offn', 8, ['Fertig', 'Offene']), 'mehr als ein Drittel');
  Assert.AreEqual('', BestOf('Status: Offn', 8, ['Offn']), 'dasselbe');
  Assert.AreEqual('', BestOf('Status: Offn', 8, nil), 'keine Vorschläge');
  // Der Vorschlag gehört zu einer anderen Stelle.
  Assert.AreEqual('', TAtlasQueryEditPlan.BestMatch(AnswerOf('Stats: Offen', 7, ['Stat']),
    TAtlasQueryRange.Create(0, 5)), 'andere Stelle');
end;

procedure TAtlasQueryErrorPlanTests.ProbeStartsInTheErrorPlace;
begin
  Assert.AreEqual(9, TAtlasQueryEditPlan.ProbeCaret(TAtlasQueryRange.Create(8, 4)));
  Assert.AreEqual(9, TAtlasQueryEditPlan.ProbeCaret(TAtlasQueryRange.Create(8, 1)));
  Assert.AreEqual(8, TAtlasQueryEditPlan.ProbeCaret(TAtlasQueryRange.Create(8, 0)));
end;

procedure TAtlasQueryErrorPlanTests.ReplacementsBelongToOneText;
var
  mMemory: TAtlasQueryReplacements;
  mFirst, mSecond: TAtlasQueryRange;
  mValue: string;
begin
  mMemory := Default(TAtlasQueryReplacements);
  mFirst := TAtlasQueryRange.Create(8, 4);
  mSecond := TAtlasQueryRange.Create(0, 6);
  Assert.IsFalse(mMemory.Find('Statsu: Offn', mFirst, mValue), 'noch nichts');
  mMemory.Put('Statsu: Offn', mFirst, '');
  Assert.IsTrue(mMemory.Find('Statsu: Offn', mFirst, mValue), 'gefragt, ohne Ersatz');
  Assert.AreEqual('', mValue);
  mMemory.Put('Statsu: Offn', mFirst, 'Offen');
  mMemory.Put('Statsu: Offn', mSecond, 'Status');
  Assert.IsTrue(mMemory.Find('Statsu: Offn', mFirst, mValue));
  Assert.AreEqual('Offen', mValue);
  Assert.IsTrue(mMemory.Find('Statsu: Offn', mSecond, mValue));
  Assert.AreEqual('Status', mValue);
  Assert.IsFalse(mMemory.Find('Status: Offn', mFirst, mValue), 'anderer Text');
  mMemory.Put('Status: Offn', mFirst, 'Offen');
  Assert.IsFalse(mMemory.Find('Statsu: Offn', mSecond, mValue), 'der alte Text ist vergessen');
end;

{ TAtlasQueryTypingPlanTests }

procedure TAtlasQueryTypingPlanTests.TypingNarrowsTheSuggestions;
var
  mAnswer: TAtlasQueryAnswer;
begin
  mAnswer := TAtlasQueryEditPlan.Carried(AnswerOf('Status: O', 8, ['Offen', 'in Arbeit', 'Kopf']), 'Status: Of', 10);
  Assert.AreEqual('Offen@8+2;', Offered(mAnswer));
  Assert.AreEqual('Status: Of', mAnswer.Text);
  Assert.AreEqual(10, mAnswer.Caret);
  mAnswer := TAtlasQueryEditPlan.Carried(AnswerOf('Status: ', 8, ['Offen', 'in Arbeit', 'Kopf']), 'Status: o', 9);
  Assert.AreEqual('Offen@8+1;Kopf@8+1;', Offered(mAnswer), 'auch mitten im Wort');
end;

procedure TAtlasQueryTypingPlanTests.BackspaceKeepsTheSuggestions;
var
  mAnswer: TAtlasQueryAnswer;
begin
  mAnswer := AnswerOf('Status: Of', 8, ['Offen']);
  mAnswer.Suggestions[0].Caret := 13;
  mAnswer := TAtlasQueryEditPlan.Carried(mAnswer, 'Status: O', 9);
  Assert.AreEqual('Offen@8+1;', Offered(mAnswer));
  Assert.AreEqual(13, mAnswer.Suggestions[0].Caret);
  Assert.AreEqual('Offen@8+0;', Offered(TAtlasQueryEditPlan.Carried(mAnswer, 'Status: ', 8)), 'Wort leer');
  // Bis vor den Anfang der Stelle gelöscht.
  Assert.AreEqual('', Offered(TAtlasQueryEditPlan.Carried(mAnswer, 'Status:', 7)));
end;

procedure TAtlasQueryTypingPlanTests.ErrorsMoveWithTheText;
var
  mAnswer: TAtlasQueryAnswer;
begin
  mAnswer := TAtlasQueryAnswer.None('Foo: O Bar', 6);
  mAnswer.Errors := [TAtlasQueryRange.Create(0, 3), TAtlasQueryRange.Create(5, 1), TAtlasQueryRange.Create(7, 3)];
  mAnswer := TAtlasQueryEditPlan.Carried(mAnswer, 'Foo: Off Bar', 8);
  Assert.AreEqual('0+3;9+3;', Marked(mAnswer, 8));
end;

procedure TAtlasQueryTypingPlanTests.OtherTextStartsEmpty;
var
  mAnswer: TAtlasQueryAnswer;
begin
  mAnswer := AnswerOf('Status: O', 8, ['Offen']);
  mAnswer.Errors := [TAtlasQueryRange.Create(0, 6)];
  mAnswer := TAtlasQueryEditPlan.Carried(mAnswer, 'Typ: Bug', 8);
  Assert.AreEqual('Typ: Bug', mAnswer.Text);
  Assert.AreEqual('', Offered(mAnswer));
  Assert.AreEqual('', Marked(mAnswer, 8));
end;

procedure TAtlasQueryTypingPlanTests.MovedCaretKeepsTheErrors;
var
  mAnswer: TAtlasQueryAnswer;
begin
  mAnswer := AnswerOf('Foo: Of', 5, ['Offen']);
  mAnswer.Errors := [TAtlasQueryRange.Create(0, 3), TAtlasQueryRange.Create(5, 2)];
  Assert.AreEqual('Offen@5+2;', Offered(TAtlasQueryEditPlan.Carried(mAnswer, 'Foo: Of', 7)), 'nichts geändert');
  mAnswer := TAtlasQueryEditPlan.Carried(mAnswer, 'Foo: Of', 1);
  Assert.AreEqual('', Offered(mAnswer));
  Assert.AreEqual('0+3;5+2;', Marked(mAnswer, 1));
end;

procedure TAtlasQueryTypingPlanTests.WaveStaysInItsPlace;
var
  mPoints: TArray<TPoint>;
  mText: string;
  mPoint: TPoint;
begin
  mPoints := TAtlasQueryEditPlan.WavePoints(10, 17, 20, 2);
  mText := '';
  for mPoint in mPoints do
  begin
    mText := mText + Format('%d,%d;', [mPoint.X, mPoint.Y]);
  end;
  Assert.AreEqual('10,20;12,18;14,20;16,18;17,20;', mText);
  Assert.AreEqual(0, Integer(Length(TAtlasQueryEditPlan.WavePoints(10, 10, 20, 2))), 'leere Stelle');
end;

procedure TAtlasQueryTypingPlanTests.ListFitsIntoTheForm;
begin
  // Feld von Zeile 40 bis 60, Einfügemarke bei 30; Liste 200 x 100.
  Assert.AreEqual('30,60,230,160', Box(TAtlasQueryEditPlan.ListPlace(Rect(30, 40, 30, 60), TSize.Create(200, 100),
    TSize.Create(400, 300))), 'darunter');
  Assert.AreEqual('30,140,230,240', Box(TAtlasQueryEditPlan.ListPlace(Rect(30, 240, 30, 260), TSize.Create(200, 100),
    TSize.Create(400, 300))), 'darüber');
  Assert.AreEqual('200,60,400,160', Box(TAtlasQueryEditPlan.ListPlace(Rect(350, 40, 350, 60), TSize.Create(200, 100),
    TSize.Create(400, 300))), 'am rechten Rand');
  Assert.AreEqual('0,60,150,110', Box(TAtlasQueryEditPlan.ListPlace(Rect(30, 40, 30, 60), TSize.Create(200, 100),
    TSize.Create(150, 110))), 'kleines Formular');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasQueryTypingPlanTests);
  TDUnitX.RegisterTestFixture(TAtlasQueryListPlanTests);
  TDUnitX.RegisterTestFixture(TAtlasQueryErrorPlanTests);

end.
