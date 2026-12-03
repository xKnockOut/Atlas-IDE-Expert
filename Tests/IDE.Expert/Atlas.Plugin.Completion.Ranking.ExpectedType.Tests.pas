unit Atlas.Plugin.Completion.Ranking.ExpectedType.Tests;

// Reihenfolge der Vervollständigung nach erwartetem Typ (#3233) und nach dem Verlauf der Routine (#3248–#3253):
// Gruppen „Passt zu“, „Enthält“, „Weitere“, Formularblock, Stufen in „Passt zu“, Abblenden unpassender Typen,
// Marke „freigegeben“ und der Schalter ExpectedTypeGroups. Ohne Fenster und Editor, läuft auch unter FPC.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TAtlasExpectedTypeRankingTests = class
  public
    /// <summary>„Passt zu T“, dann „Enthält T“, dann „Weitere“; Enthält gruppiert auch ohne Passendes.</summary>
    [Test]
    procedure ContainsGroupBetweenFitsAndRest;
    /// <summary>Abstrakte passende Typen hinter den konkreten (#3435, Punkt 1).</summary>
    [Test]
    procedure AbstractFitsAfterConcrete;
    /// <summary>Typ-Einträge, die weder passen noch T enthalten, werden abgeblendet.</summary>
    [Test]
    procedure UnfitTypeIsDimmed;
    /// <summary>Ein Enthält-Eintrag mit Formular- oder Prüfmarke bleibt unter „Enthält“.</summary>
    [Test]
    procedure ContainsStaysOutOfFormAndGuardGroups;
    /// <summary>Unpassende Formularfelder hinter „Passt zu“ und „Enthält“, passende oben.</summary>
    [Test]
    procedure UnfitFormFieldsAfterFits;
    /// <summary>FitsLate: Typ mit .Create für ein belegtes Ziel hinter den passenden Werten (#3251).</summary>
    [Test]
    procedure LateTypeAfterFittingValues;
    /// <summary>#3249: freigegebene Werte hinter den übrigen passenden, mit Marke.</summary>
    [Test]
    procedure ReleasedAfterOtherFits;
    /// <summary>#3250: bei Result := steht die angelegte lokale Variable vorn.</summary>
    [Test]
    procedure CreatedHereFirst;
    /// <summary>#3252: der vorgeschlagene Owner steht vorn.</summary>
    [Test]
    procedure PreferredOwnerFirst;
    /// <summary>#3253: ohne Präfix die zuletzt verwendeten zuerst, mit Präfix nur bei gleicher Güte.</summary>
    [Test]
    procedure RecentUseOrdersFits;
    /// <summary>Schalter aus: keine Enthält-Einträge, Verlauf und Formularblock wie früher.</summary>
    [Test]
    procedure SwitchOffKeepsFormerOrder;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Completion.Contract,
  Atlas.Plugin.Completion.Ranking,
  Atlas.Plugin.Completion.Presentation;

function OrderText(const AItems: TAtlasCompletionItems; const AOrder: TArray<Integer>): string;
var
  mIndex: Integer;
begin
  Result := '';
  for mIndex in AOrder do
  begin
    if Result <> '' then
    begin
      Result := Result + ',';
    end;
    if TAtlasRanking.IsHeader(mIndex) then
    begin
      Result := Result + '#';
    end
    else
    begin
      Result := Result + AItems[mIndex].Name;
    end;
  end;
end;

function Ordered(const AItems: TAtlasCompletionItems; const APattern: string): string;
begin
  Result := OrderText(AItems, TAtlasRanking.Order(AItems, APattern, TAtlasRankOptions.Defaults));
end;

/// <summary>Eintrag mit erwartetem Typ TStrings.</summary>
function Expecting(const AName: string; ARank: Integer; AKind: TAtlasItemKind): TAtlasCompletionItem;
begin
  Result := Default(TAtlasCompletionItem);
  Result.Name := AName;
  Result.Rank := ARank;
  Result.Kind := AKind;
  Result.ExpectedType := 'TStrings';
end;

function Fitting(const AName: string; ARank: Integer): TAtlasCompletionItem;
begin
  Result := Expecting(AName, ARank, TAtlasItemKind.Variable);
  Result.Fits := True;
end;

{ TAtlasExpectedTypeRankingTests }

procedure TAtlasExpectedTypeRankingTests.ContainsGroupBetweenFitsAndRest;
var
  mItems: TAtlasCompletionItems;
begin
  mItems := [Expecting('Memo1', 0, TAtlasItemKind.Field), Expecting('Memo1.Lines', 1, TAtlasItemKind.Property_),
    Expecting('TStringList', 2, TAtlasItemKind.Class_)];
  mItems[1].ContainsVia := 'Lines';
  mItems[2].Fits := True;
  Assert.AreEqual('#,TStringList,#,Memo1.Lines,#,Memo1', Ordered(mItems, ''));
  // Nichts passt, aber Memo1.Lines enthält TStrings: Die Gruppen bleiben.
  mItems := Copy(mItems, 0, 2);
  Assert.AreEqual('#,Memo1.Lines,#,Memo1', Ordered(mItems, ''));
  // Ohne erwarteten Typ bleibt die Liste ohne Gruppen.
  mItems := [Expecting('Memo1', 0, TAtlasItemKind.Field), Expecting('Edit1', 1, TAtlasItemKind.Field)];
  mItems[0].ExpectedType := '';
  mItems[1].ExpectedType := '';
  Assert.AreEqual('Memo1,Edit1', Ordered(mItems, ''));
end;

procedure TAtlasExpectedTypeRankingTests.AbstractFitsAfterConcrete;
var
  mItems: TAtlasCompletionItems;
begin
  mItems := [Expecting('TStrings', 0, TAtlasItemKind.Class_), Expecting('TStringList', 1, TAtlasItemKind.Class_),
    Expecting('TStream', 2, TAtlasItemKind.Class_)];
  mItems[0].Fits := True;
  mItems[0].AbstractType := True;
  mItems[1].Fits := True;
  Assert.AreEqual('#,TStringList,TStrings,#,TStream', Ordered(mItems, ''));
  // Mit Präfix ebenso; TStream passt unscharf und bleibt unter „Weitere“.
  Assert.AreEqual('#,TStringList,TStrings,#,TStream', Ordered(mItems, 'TStrin'));
end;

procedure TAtlasExpectedTypeRankingTests.UnfitTypeIsDimmed;
var
  mItems: TAtlasCompletionItems;
  mItem: TAtlasCompletionItem;
begin
  // Nichts passt: nichts abblenden.
  mItems := [Expecting('TStream', 0, TAtlasItemKind.Class_), Expecting('TList', 1, TAtlasItemKind.Class_)];
  Assert.IsFalse(TAtlasRanking.AnyTypeFits(mItems));
  Assert.IsFalse(TAtlasRanking.UnfitType(mItems[0], TAtlasRanking.AnyTypeFits(mItems)));
  // Nur Werte passen (erwarteter Record): Typen nicht abblenden.
  mItems := mItems + [Fitting('Punkt', 2)];
  Assert.IsFalse(TAtlasRanking.AnyTypeFits(mItems));
  // Ein Klassentyp passt: der unpassende Typ wird abgeblendet, der passende nicht.
  mItems[1].Fits := True;
  Assert.IsTrue(TAtlasRanking.AnyTypeFits(mItems));
  Assert.IsTrue(TAtlasRanking.UnfitType(mItems[0], True));
  Assert.IsFalse(TAtlasRanking.UnfitType(mItems[1], True));
  mItem := mItems[0];
  mItem.ContainsVia := 'Lines';
  Assert.IsFalse(TAtlasRanking.UnfitType(mItem, True));
  // Nur Typ-Einträge; ohne erwarteten Typ nie.
  Assert.IsFalse(TAtlasRanking.UnfitType(Expecting('Memo1', 0, TAtlasItemKind.Field), True));
  mItem := Expecting('TStream', 0, TAtlasItemKind.Class_);
  mItem.ExpectedType := '';
  Assert.IsFalse(TAtlasRanking.UnfitType(mItem, True));
end;

procedure TAtlasExpectedTypeRankingTests.ContainsStaysOutOfFormAndGuardGroups;
var
  mItems: TAtlasCompletionItems;
begin
  mItems := [Expecting('Edit1', 0, TAtlasItemKind.Field), Expecting('Memo1.Lines', 1, TAtlasItemKind.Property_),
    Expecting('TStringList', 2, TAtlasItemKind.Class_), Expecting('mListe', 3, TAtlasItemKind.Variable)];
  mItems[0].Form := 'frmMain';
  mItems[1].Form := 'frmMain';
  mItems[1].ContainsVia := 'Lines';
  mItems[2].Fits := True;
  mItems[3].Narrowed := 'TStringList';
  mItems[3].NarrowedName := 'mListe';
  mItems[3].NarrowedLine := 7;
  Assert.IsFalse(TAtlasRanking.InFormGroup(mItems[1]));
  Assert.IsTrue(TAtlasRanking.InFormGroup(mItems[0]));
  // Edit1 passt nicht: Formularblock hinter „Enthält“.
  Assert.AreEqual('#,mListe,#,TStringList,#,Memo1.Lines,#,Edit1', Ordered(mItems, ''));
  // Auch als Nachfahre markiert bleibt der Enthält-Eintrag in seiner Gruppe.
  mItems[1].Form := '';
  mItems[1].DescendantOf := 'TPersistent';
  Assert.IsFalse(TAtlasRanking.InGuardGroup(mItems[1]));
  Assert.AreEqual('#,mListe,#,TStringList,#,Memo1.Lines,#,Edit1', Ordered(mItems, ''));
end;

procedure TAtlasExpectedTypeRankingTests.UnfitFormFieldsAfterFits;
var
  mItems: TAtlasCompletionItems;
begin
  mItems := [Expecting('Panel1', 0, TAtlasItemKind.Field), Fitting('mList', 1),
    Expecting('Memo1.Lines', 2, TAtlasItemKind.Property_), Expecting('TStream', 3, TAtlasItemKind.Class_),
    Expecting('Memo2', 4, TAtlasItemKind.Field), Expecting('Panel2', 5, TAtlasItemKind.Field)];
  mItems[0].Form := 'fDlgLogin';
  mItems[2].ContainsVia := 'Lines';
  mItems[4].Form := 'fDlgLogin';
  mItems[4].Fits := True;
  mItems[5].Form := 'fDlgLogin';
  // Passendes Formularfeld bleibt oben, die unpassenden folgen als ein Block hinter „Passt zu“ und „Enthält“.
  Assert.AreEqual('#,Memo2,#,mList,#,Memo1.Lines,#,Panel1,Panel2,#,TStream', Ordered(mItems, ''));
  // Ohne erwarteten Typ steht das Formular weiter vorn.
  mItems := [Expecting('mList', 1, TAtlasItemKind.Variable), Expecting('Panel1', 0, TAtlasItemKind.Field)];
  mItems[0].ExpectedType := '';
  mItems[1].ExpectedType := '';
  mItems[1].Form := 'fDlgLogin';
  Assert.AreEqual('#,Panel1,#,mList', Ordered(mItems, ''));
end;

procedure TAtlasExpectedTypeRankingTests.LateTypeAfterFittingValues;
var
  mItems: TAtlasCompletionItems;
begin
  mItems := [Expecting('TStringList', 0, TAtlasItemKind.Class_), Fitting('mList', 1),
    Expecting('TStrings', 2, TAtlasItemKind.Class_)];
  mItems[0].Fits := True;
  mItems[2].Fits := True;
  mItems[2].AbstractType := True;
  Assert.AreEqual('#,TStringList,mList,TStrings', Ordered(mItems, ''));
  // Ziel schon belegt: Typen mit .Create hinter die passenden Werte, auch hinter abstrakte.
  mItems[0].FitsLate := True;
  Assert.AreEqual('#,mList,TStrings,TStringList', Ordered(mItems, ''));
end;

procedure TAtlasExpectedTypeRankingTests.ReleasedAfterOtherFits;
var
  mItems: TAtlasCompletionItems;
  mTags: TAtlasTags;
  mTag: TAtlasTag;
  mFound: Boolean;
begin
  mItems := [Fitting('mAlt', 0), Fitting('mNeu', 1), Expecting('mAnders', 2, TAtlasItemKind.Variable)];
  Assert.AreEqual('#,mAlt,mNeu,#,mAnders', Ordered(mItems, ''));
  mItems[0].Released := True;
  Assert.AreEqual('#,mNeu,mAlt,#,mAnders', Ordered(mItems, ''));
  // Auch mit Präfix steht der freigegebene Wert hinten.
  Assert.AreEqual('#,mNeu,mAlt,#,mAnders', Ordered(mItems, 'm'));
  mFound := False;
  mTags := TAtlasItemPresentation.Tags(mItems[0]);
  for mTag in mTags do
  begin
    mFound := mFound or (mTag.Kind = TAtlasTagKind.Warn);
  end;
  Assert.IsTrue(mFound, 'Marke „freigegeben“');
  Assert.AreEqual(Integer(0), Integer(Length(TAtlasItemPresentation.Tags(mItems[1]))));
end;

procedure TAtlasExpectedTypeRankingTests.CreatedHereFirst;
var
  mItems: TAtlasCompletionItems;
begin
  mItems := [Fitting('mVorhanden', 0), Fitting('mListe', 1)];
  Assert.AreEqual('#,mVorhanden,mListe', Ordered(mItems, ''));
  mItems[1].CreatedHere := True;
  Assert.AreEqual('#,mListe,mVorhanden', Ordered(mItems, ''));
end;

procedure TAtlasExpectedTypeRankingTests.PreferredOwnerFirst;
var
  mItems: TAtlasCompletionItems;
begin
  mItems := [Fitting('Application', 0), Fitting('nil', 1), Fitting('Self', 2)];
  mItems[2].PreferredOwner := True;
  Assert.AreEqual('#,Self,Application,nil', Ordered(mItems, ''));
end;

procedure TAtlasExpectedTypeRankingTests.RecentUseOrdersFits;
var
  mItems: TAtlasCompletionItems;
begin
  mItems := [Fitting('mA', 0), Fitting('mB', 1), Fitting('mC', 2), Fitting('mD', 3)];
  mItems[0].RecentUse := 3;
  mItems[1].RecentUse := 1;
  mItems[2].RecentUse := 2;
  Assert.AreEqual('#,mB,mC,mA,mD', Ordered(mItems, ''));
  // Mit Präfix: gleiche Güte, also nach der letzten Verwendung.
  Assert.AreEqual('#,mB,mC,mA,mD', Ordered(mItems, 'm'));
  // Ein besserer Treffer bleibt vorn.
  Assert.AreEqual('#,mD', Ordered(mItems, 'mD'));
end;

procedure TAtlasExpectedTypeRankingTests.SwitchOffKeepsFormerOrder;
var
  mItems: TAtlasCompletionItems;
  mOptions: TAtlasRankOptions;
begin
  mOptions := TAtlasRankOptions.Defaults;
  Assert.IsTrue(mOptions.ExpectedTypeGroups);
  mOptions.ExpectedTypeGroups := False;
  mItems := [Expecting('Panel1', 0, TAtlasItemKind.Field), Fitting('mList', 1),
    Expecting('Memo1.Lines', 2, TAtlasItemKind.Property_), Expecting('TStream', 3, TAtlasItemKind.Class_),
    Fitting('mNeu', 4)];
  mItems[0].Form := 'fDlgLogin';
  mItems[2].ContainsVia := 'Lines';
  mItems[4].CreatedHere := True;
  // Formular oben, kein Enthält-Eintrag, CreatedHere ohne Wirkung.
  Assert.AreEqual('#,Panel1,#,mList,mNeu,#,TStream', OrderText(mItems, TAtlasRanking.Order(mItems, '', mOptions)));
  // Nur ein Enthält-Eintrag: ohne Gruppen.
  mItems := [Expecting('Memo1.Lines', 0, TAtlasItemKind.Property_), Expecting('Memo1', 1, TAtlasItemKind.Field)];
  mItems[0].ContainsVia := 'Lines';
  Assert.AreEqual('Memo1', OrderText(mItems, TAtlasRanking.Order(mItems, '', mOptions)));
end;

end.
