unit Atlas.IDE.Editor.Hover.Hosting.View.Tests;

// Inhalt des Hover-Tooltips (Atlas.IDE.Editor.Hover.Hosting.View): Vorgaben, Schalter der published-Mitglieder (#110),
// Texte zum Inhalt, Sprechtext und Breite.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Editor')]
  THoverViewTests = class
  public
    [TearDown]
    procedure TearDown;
    [Test]
    procedure CreateKeepsDataAndUnknownUsages;
    [Test]
    procedure ToggleFlipsOnlyItsSwitch;
    /// <summary>Jeder Schalter kippt genau seinen Wert hin und zurück.</summary>
    [Test]
    procedure ToggleFlipsEverySwitch;
    /// <summary>„Fehlalarm melden …“ nur mit Quelle, und nur wenn die Quelle zustimmt.</summary>
    [Test]
    procedure FalseAlarmOfferedOnlyWhenSourceAgrees;
    /// <summary>Art und Konfidenzen folgen dem Inhalt; hohe Konfidenz (Normalfall, #909) bleibt leer.</summary>
    [Test]
    procedure TextsFollowContent;
    /// <summary>„Fehlalarm melden …“ und „Pfad zeigen“ (#2574) haben nur einen Text, wenn sie angeboten werden.
    /// </summary>
    [Test]
    procedure TextsOnlyForOfferedLinks;
    /// <summary>Vorgelesen (#447) wird der Wert im Debugger vor Deklaration und Anfang der Doku.</summary>
    [Test]
    procedure SpokenTextStartsWithDebugValue;
    /// <summary>Doku, Kette, Fundort, Pfad und published-Mitglieder brauchen die volle Breite.</summary>
    [Test]
    procedure NeedsFullWidthForWideContent;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Hover.Contract.DebugValue,
  Atlas.Plugin.Settings.Access,
  Atlas.Plugin.Editor.Settings,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Editor.Hover.Contract,
  Atlas.IDE.Editor.Hover.Hosting.Texts,
  Atlas.IDE.Editor.Hover.Hosting.View;

{ THoverViewTests }

procedure THoverViewTests.TearDown;
begin
  // Die Kopie der Einstellungen (Standardwerte mit ihren Zeichenketten) verwerfen, die ein Test beim Lesen anlegt.
  TAtlasSettings.Use(TAtlasSettings.Source);
end;

procedure THoverViewTests.CreateKeepsDataAndUnknownUsages;
var
  mData: TAtlasHoverData;
  mView: TAtlasHoverView;
begin
  mData := Default(TAtlasHoverData);
  mData.UnitName := 'Vcl.Forms';
  mView := TAtlasHoverView.Create(mData);
  Assert.AreEqual('Vcl.Forms', mView.Data.UnitName);
  Assert.AreEqual(-1, mView.UsagesCount);
  Assert.AreEqual(0, Integer(Length(mView.Problems)));
  Assert.AreEqual(0, Integer(Length(mView.Explanations)));
end;

procedure THoverViewTests.ToggleFlipsOnlyItsSwitch;
var
  mView: TAtlasHoverView;
begin
  mView := TAtlasHoverView.Create(Default(TAtlasHoverData));
  mView.Toggle(TAtlasHoverPublishedToggle.ShowInherited);
  Assert.IsTrue(mView.HideInherited);
  Assert.IsFalse(mView.OnlyDefaults);
  mView.Toggle(TAtlasHoverPublishedToggle.MoreEvents);
  Assert.IsTrue(mView.AllEvents);
  Assert.IsFalse(mView.AllProperties);
  mView.Toggle(TAtlasHoverPublishedToggle.ShowInherited);
  Assert.IsFalse(mView.HideInherited);
end;

function Switches(const AView: TAtlasHoverView): string;
const
  cMark: array[Boolean] of Char = ('0', '1');
begin
  Result := cMark[AView.HideInherited] + cMark[AView.OnlyDefaults] + cMark[AView.PropertiesCollapsed] +
    cMark[AView.EventsCollapsed] + cMark[AView.AllProperties] + cMark[AView.AllEvents] +
    cMark[AView.AllMembersView] + cMark[AView.TypeMethodsOpen] + cMark[AView.AllTypeMembers];
end;

procedure THoverViewTests.ToggleFlipsEverySwitch;
const
  cAfter: array[TAtlasHoverPublishedToggle] of string = ('100000000', '010000000', '001000000', '000100000',
    '000010000', '000001000', '000000100', '000000010', '000000001');
var
  mToggle: TAtlasHoverPublishedToggle;
  mView: TAtlasHoverView;
begin
  for mToggle := Low(TAtlasHoverPublishedToggle) to High(TAtlasHoverPublishedToggle) do
  begin
    mView := TAtlasHoverView.Create(Default(TAtlasHoverData));
    Assert.AreEqual('000000000', Switches(mView), 'Vorgabe');
    mView.Toggle(mToggle);
    Assert.AreEqual(cAfter[mToggle], Switches(mView), 'Schalter ' + IntToStr(Ord(mToggle)));
    mView.Toggle(mToggle);
    Assert.AreEqual('000000000', Switches(mView), 'zurück, Schalter ' + IntToStr(Ord(mToggle)));
  end;
end;

procedure THoverViewTests.FalseAlarmOfferedOnlyWhenSourceAgrees;
var
  mSaved: TFunc<Boolean>;
begin
  mSaved := TAtlasHoverFalseAlarm.Source;
  try
    TAtlasHoverFalseAlarm.Source := nil;
    Assert.IsFalse(TAtlasHoverFalseAlarm.Offered, 'ohne Quelle');
    TAtlasHoverFalseAlarm.Source :=
      function: Boolean
      begin
        Result := False;
      end;
    Assert.IsFalse(TAtlasHoverFalseAlarm.Offered, 'Quelle lehnt ab');
    TAtlasHoverFalseAlarm.Source :=
      function: Boolean
      begin
        Result := True;
      end;
    Assert.IsTrue(TAtlasHoverFalseAlarm.Offered, 'Quelle stimmt zu');
  finally
    TAtlasHoverFalseAlarm.Source := mSaved;
  end;
end;

procedure THoverViewTests.TextsFollowContent;
var
  mView: TAtlasHoverView;
  mTexts: TAtlasHoverTexts;
begin
  mView := TAtlasHoverView.Create(Default(TAtlasHoverData));
  mView.Data.Kind := 'method';
  SetLength(mView.Problems, 3);
  mView.Problems[0].Confidence := 'High';
  mView.Problems[1].Confidence := 'low';
  mTexts := mView.Texts;
  Assert.AreEqual(TAtlasStrings.Text(TAtlasTextId.KindMethod), mTexts.KindCaption);
  Assert.AreEqual(3, Integer(Length(mTexts.Confidences)));
  Assert.AreEqual('', mTexts.Confidences[0], 'hoch');
  Assert.AreEqual(TAtlasStrings.Confidence('low'), mTexts.Confidences[1]);
  Assert.IsTrue(mTexts.Confidences[1] <> '', 'niedrig');
  Assert.AreEqual(TAtlasStrings.Confidence(''), mTexts.Confidences[2], 'ohne Angabe');
  Assert.AreEqual(TAtlasHoverTexts.Current.Navigate, mTexts.Navigate, 'übrige Texte aus der Tabelle');
end;

procedure THoverViewTests.TextsOnlyForOfferedLinks;
var
  mSaved: TFunc<Boolean>;
  mSavedPath: Boolean;
  mView: TAtlasHoverView;
begin
  mSaved := TAtlasHoverFalseAlarm.Source;
  mSavedPath := TAtlasEditorSettings.CurrentRef.ProblemsFindingPath;
  try
    mView := TAtlasHoverView.Create(Default(TAtlasHoverData));
    TAtlasHoverFalseAlarm.Source := nil;
    TAtlasEditorSettings.CurrentRef.ProblemsFindingPath := False;
    Assert.AreEqual('', mView.Texts.ReportFalseAlarm);
    Assert.AreEqual('', mView.Texts.ShowPath);
    TAtlasHoverFalseAlarm.Source :=
      function: Boolean
      begin
        Result := True;
      end;
    TAtlasEditorSettings.CurrentRef.ProblemsFindingPath := True;
    Assert.AreEqual(TAtlasHoverStrings.Text(TAtlasHoverTextId.HoverReportFalseAlarm), mView.Texts.ReportFalseAlarm);
    Assert.AreEqual(TAtlasHoverStrings.Text(TAtlasHoverTextId.HoverShowPath), mView.Texts.ShowPath);
  finally
    TAtlasEditorSettings.CurrentRef.ProblemsFindingPath := mSavedPath;
    TAtlasHoverFalseAlarm.Source := mSaved;
  end;
end;

procedure THoverViewTests.SpokenTextStartsWithDebugValue;
var
  mView: TAtlasHoverView;
begin
  mView := TAtlasHoverView.Create(Default(TAtlasHoverData));
  mView.Data.Declaration := 'var Zahl: Integer';
  Assert.AreEqual('var Zahl: Integer.', mView.SpokenText);
  mView.Data.Documentation := StringOfChar('x', 400);
  Assert.AreEqual('var Zahl: Integer. ' + StringOfChar('x', 300), mView.SpokenText, 'Doku gekürzt');
  mView.Data.Documentation := '';
  mView.DebugValue := TAtlasDebugValue.Evaluated('Zahl', '7');
  Assert.AreEqual('Zahl = 7. var Zahl: Integer.', mView.SpokenText);
end;

procedure THoverViewTests.NeedsFullWidthForWideContent;
var
  mView: TAtlasHoverView;
begin
  mView := TAtlasHoverView.Create(Default(TAtlasHoverData));
  mView.Data.Declaration := 'var Zahl: Integer';
  Assert.IsFalse(mView.NeedsFullWidth, 'nur Deklaration');
  mView.Pinned := True;
  Assert.IsTrue(mView.NeedsFullWidth, 'Pfadzeile');
  mView.Pinned := False;
  mView.Data.Documentation := 'Zählt.';
  Assert.IsTrue(mView.NeedsFullWidth, 'Doku');
  mView.Data.Documentation := '';
  mView.Data.Location.FileName := 'C:\P\Haupt.pas';
  Assert.IsTrue(mView.NeedsFullWidth, 'Fundort');
  mView.Data.Location.FileName := '';
  SetLength(mView.Data.Ancestors, 1);
  Assert.IsTrue(mView.NeedsFullWidth, 'Kette');
  mView.Data.Ancestors := nil;
  SetLength(mView.Data.Members, 1);
  Assert.IsTrue(mView.NeedsFullWidth, 'published-Mitglieder');
end;

initialization
  TDUnitX.RegisterTestFixture(THoverViewTests);

end.
