unit Atlas.IDE.Build.Components.Hosting.View.Tests;

// Fenster „Atlas Components“ (#3618), Kern (Atlas.IDE.Build.Components.Contract und .Hosting.View): Antworten des Servers
// lesen (Stückliste, Angaben ergänzen, Stückliste schreiben), Argumente der Befehle, Filter und Reihenfolge der Liste,
// Zähler und Aufteilung der Höhe.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasComponentsViewTests = class
  public
    [Test]
    procedure ReadsTargetAndRows;
    [Test]
    procedure ReadsMissingFlagsAndUsedBy;
    [Test]
    procedure ErrorAnswerIsNoSet;
    [Test]
    procedure BrokenAnswerIsNoSet;
    [Test]
    procedure UnknownOriginCountsAsLibrary;
    [Test]
    procedure ShownIsGroupedByOriginThenName;
    [Test]
    procedure FilterByOriginMissingAndSearch;
    [Test]
    procedure CountsPerOriginAndMissing;
    [Test]
    procedure OnlyLibrariesWithFolderCanBeCompleted;
    [Test]
    procedure ComponentsArgumentsLeaveOutEmptyTarget;
    [Test]
    procedure SbomArgumentsAskToWrite;
    [Test]
    procedure DetailsArgumentsCarryMatchAndText;
    [Test]
    procedure ReadsDetailsAnswers;
    [Test]
    procedure ReadsSbomAnswer;
    [Test]
    procedure DetailsGiveWayFirst;
    [Test]
    procedure ShortNameKeepsFileOnly;
    [Test]
    procedure FailureCarriesFieldMessageAndSuggestion;
    /// <summary>"pending" heißt: Der Server ermittelt noch; eine fertige Antwort und Unlesbares nicht.</summary>
    [Test]
    procedure PendingAnswerIsRecognized;
    /// <summary>Eine leere Antwort nach langer Wartezeit ist eine Zeitüberschreitung, sonst ein Fehler (#3618).
    /// </summary>
    [Test]
    procedure LateEmptyAnswerIsTimeout;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Build.Components.Contract,
  Atlas.IDE.Build.Components.Hosting.View,
  Atlas.IDE.Build.Components.Hosting.Texts;

const
  cAnswer =
    '{"project":"C:\\P\\Kasse.dproj","config":"Release","platform":"Win64","root":"Kasse","mapState":"reconciled",' +
    '"mapFile":"C:\\P\\Win64\\Release\\Kasse.map","mapStamp":"2026-12-09T20:40:00Z","components":[' +
    '{"name":"Spring4D","version":"2.0","license":"Apache-2.0","supplier":"Spring4D Team","purl":"pkg:github/x/y",' +
    '"folder":"C:\\Lib\\Spring4D","origin":"library","usedBy":["Kasse.Main","Kasse.Data"],"missing":[]},' +
    '{"name":"Zeos","version":"","license":"","folder":"C:\\Lib\\Zeos","origin":"library","usedBy":[],' +
    '"missing":["version","license"]},' +
    '{"name":"Vcl","version":"13.0","license":"Embarcadero","origin":"installation","usedBy":["Kasse.Main"],' +
    '"missing":[]},' +
    '{"name":"libeay32.dll","version":"1.0","license":"","file":"C:\\P\\libeay32.dll","origin":"runtimeFile",' +
    '"missing":["license"]}]}';

function Sample: TAtlasComponentsSet;
begin
  Assert.IsTrue(TAtlasComponentsView.ParseSetText(cAnswer, Result), 'Antwort lesbar');
end;

function NoFilter: TAtlasComponentFilter;
begin
  Result := Default(TAtlasComponentFilter);
end;

{ TAtlasComponentsViewTests }

procedure TAtlasComponentsViewTests.ReadsTargetAndRows;
var
  mSet: TAtlasComponentsSet;
begin
  mSet := Sample;
  Assert.AreEqual('Kasse', mSet.Root);
  Assert.AreEqual('Release', mSet.Configuration);
  Assert.AreEqual('Win64', mSet.Platform);
  Assert.AreEqual(Ord(TAtlasComponentMapState.Reconciled), Ord(mSet.MapState));
  Assert.IsTrue(mSet.MapStamp > 0);
  Assert.AreEqual(4, Integer(Length(mSet.Rows)));
  Assert.AreEqual('Spring4D', mSet.Rows[0].Name);
  Assert.AreEqual('Apache-2.0', mSet.Rows[0].License);
  Assert.AreEqual('C:\Lib\Spring4D', mSet.Rows[0].Folder);
  Assert.AreEqual('C:\P\libeay32.dll', mSet.Rows[3].FileName);
end;

procedure TAtlasComponentsViewTests.ReadsMissingFlagsAndUsedBy;
var
  mSet: TAtlasComponentsSet;
begin
  mSet := Sample;
  Assert.AreEqual(2, mSet.Rows[0].UsedBy);
  Assert.IsFalse(mSet.Rows[0].MissingVersion);
  Assert.IsTrue(mSet.Rows[1].MissingVersion);
  Assert.IsTrue(mSet.Rows[1].MissingLicense);
  Assert.IsFalse(mSet.Rows[3].MissingVersion);
  Assert.IsTrue(mSet.Rows[3].MissingLicense);
end;

procedure TAtlasComponentsViewTests.ErrorAnswerIsNoSet;
var
  mSet: TAtlasComponentsSet;
begin
  Assert.IsFalse(TAtlasComponentsView.ParseSetText('{"error":"Projekt unbekannt"}', mSet));
  Assert.AreEqual(0, Integer(Length(mSet.Rows)));
end;

procedure TAtlasComponentsViewTests.BrokenAnswerIsNoSet;
var
  mSet: TAtlasComponentsSet;
begin
  Assert.IsFalse(TAtlasComponentsView.ParseSetText('', mSet));
  Assert.IsFalse(TAtlasComponentsView.ParseSetText('kein json', mSet));
  Assert.IsFalse(TAtlasComponentsView.ParseSetText('[1,2]', mSet));
end;

procedure TAtlasComponentsViewTests.UnknownOriginCountsAsLibrary;
begin
  Assert.AreEqual(Ord(TAtlasComponentOrigin.ThirdParty), Ord(TAtlasComponentsView.OriginOf('library')));
  Assert.AreEqual(Ord(TAtlasComponentOrigin.ProjectGroup), Ord(TAtlasComponentsView.OriginOf('PROJECTGROUP')));
  Assert.AreEqual(Ord(TAtlasComponentOrigin.RuntimeFile), Ord(TAtlasComponentsView.OriginOf('runtimeFile')));
  Assert.AreEqual(Ord(TAtlasComponentOrigin.ThirdParty), Ord(TAtlasComponentsView.OriginOf('etwas Neues')));
end;

procedure TAtlasComponentsViewTests.ShownIsGroupedByOriginThenName;
var
  mSet: TAtlasComponentsSet;
  mShown: TArray<Integer>;
begin
  mSet := Sample;
  mShown := TAtlasComponentsView.Shown(mSet.Rows, NoFilter);
  Assert.AreEqual(4, Integer(Length(mShown)));
  // Installation (Vcl), Bibliotheken (Spring4D, Zeos), Laufzeitdateien (libeay32.dll).
  Assert.AreEqual('Vcl', mSet.Rows[mShown[0]].Name);
  Assert.AreEqual('Spring4D', mSet.Rows[mShown[1]].Name);
  Assert.AreEqual('Zeos', mSet.Rows[mShown[2]].Name);
  Assert.AreEqual('libeay32.dll', mSet.Rows[mShown[3]].Name);
end;

procedure TAtlasComponentsViewTests.FilterByOriginMissingAndSearch;
var
  mSet: TAtlasComponentsSet;
  mFilter: TAtlasComponentFilter;
begin
  mSet := Sample;
  mFilter := NoFilter;
  mFilter.HasOrigin := True;
  mFilter.Origin := TAtlasComponentOrigin.ThirdParty;
  Assert.AreEqual(2, Integer(Length(TAtlasComponentsView.Shown(mSet.Rows, mFilter))));
  mFilter.OnlyMissing := True;
  Assert.AreEqual(1, Integer(Length(TAtlasComponentsView.Shown(mSet.Rows, mFilter))));
  mFilter := NoFilter;
  mFilter.Search := ' apache ';
  Assert.AreEqual(1, Integer(Length(TAtlasComponentsView.Shown(mSet.Rows, mFilter))));
  mFilter.Search := 'spring4d team';
  Assert.AreEqual(1, Integer(Length(TAtlasComponentsView.Shown(mSet.Rows, mFilter))));
  mFilter.Search := 'gibt es nicht';
  Assert.AreEqual(0, Integer(Length(TAtlasComponentsView.Shown(mSet.Rows, mFilter))));
end;

procedure TAtlasComponentsViewTests.CountsPerOriginAndMissing;
var
  mSet: TAtlasComponentsSet;
  mShown: TArray<Integer>;
begin
  mSet := Sample;
  mShown := TAtlasComponentsView.Shown(mSet.Rows, NoFilter);
  Assert.AreEqual(2, TAtlasComponentsView.CountIn(mSet.Rows, mShown, TAtlasComponentOrigin.ThirdParty));
  Assert.AreEqual(1, TAtlasComponentsView.CountIn(mSet.Rows, mShown, TAtlasComponentOrigin.Installation));
  Assert.AreEqual(0, TAtlasComponentsView.CountIn(mSet.Rows, mShown, TAtlasComponentOrigin.ProjectGroup));
  Assert.AreEqual(2, TAtlasComponentsView.MissingCount(mSet.Rows));
end;

procedure TAtlasComponentsViewTests.OnlyLibrariesWithFolderCanBeCompleted;
var
  mSet: TAtlasComponentsSet;
begin
  mSet := Sample;
  Assert.IsTrue(TAtlasComponentsView.CanComplete(mSet.Rows[1]));
  Assert.IsFalse(TAtlasComponentsView.CanComplete(mSet.Rows[2]));
  Assert.IsFalse(TAtlasComponentsView.CanComplete(mSet.Rows[3]));
end;

procedure TAtlasComponentsViewTests.ComponentsArgumentsLeaveOutEmptyTarget;
var
  mText: string;
begin
  mText := TAtlasComponentsView.ComponentsArguments('C:\P\Kasse.dproj', '', '');
  Assert.IsTrue(Pos('"project"', mText) > 0);
  Assert.AreEqual(0, Pos('"config"', mText));
  Assert.AreEqual(0, Pos('"platform"', mText));
  mText := TAtlasComponentsView.ComponentsArguments('C:\P\Kasse.dproj', 'Release', 'Win64');
  Assert.IsTrue(Pos('"config":"Release"', mText) > 0);
  Assert.IsTrue(Pos('"platform":"Win64"', mText) > 0);
end;

procedure TAtlasComponentsViewTests.SbomArgumentsAskToWrite;
var
  mText: string;
begin
  mText := TAtlasComponentsView.SbomArguments('C:\P\Kasse.dproj', 'Release', 'Win64', 'spdx');
  Assert.IsTrue(Pos('"write":true', mText) > 0);
  Assert.IsTrue(Pos('"background":true', mText) > 0, 'im Hintergrund des Servers (#3618)');
  Assert.IsTrue(Pos('"format":"spdx"', mText) > 0);
  Assert.AreEqual(0, Pos('"format"', TAtlasComponentsView.SbomArguments('C:\P\Kasse.dproj', '', '', '')));
end;

procedure TAtlasComponentsViewTests.DetailsArgumentsCarryMatchAndText;
var
  mDetails: TAtlasComponentDetails;
  mText: string;
begin
  mDetails := Default(TAtlasComponentDetails);
  mDetails.Folder := 'C:\Lib\Zeos';
  mDetails.Name := 'Zeos';
  mDetails.Version := '8.0';
  mDetails.License := 'MPL-2.0';
  mText := TAtlasComponentsView.DetailsArguments(mDetails, '{}');
  Assert.IsTrue(Pos('"match":"C:\\Lib\\Zeos"', mText) > 0);
  Assert.IsTrue(Pos('"license":"MPL-2.0"', mText) > 0);
  Assert.IsTrue(Pos('"text":"{}"', mText) > 0);
end;

procedure TAtlasComponentsViewTests.ReadsDetailsAnswers;
var
  mAnswer: TAtlasDetailsAnswer;
begin
  Assert.IsTrue(TAtlasComponentsView.ParseDetails('{"ok":true,"text":"{\"a\":1}","license":"MIT"}', mAnswer));
  Assert.IsTrue(mAnswer.Ok);
  Assert.AreEqual('MIT', mAnswer.License);
  Assert.IsTrue(TAtlasComponentsView.ParseDetails(
    '{"ok":false,"field":"license","message":"unbekannt","suggestion":"MIT"}', mAnswer));
  Assert.IsFalse(mAnswer.Ok);
  Assert.AreEqual('license', mAnswer.Field);
  Assert.AreEqual('MIT', mAnswer.Suggestion);
  Assert.IsFalse(TAtlasComponentsView.ParseDetails('', mAnswer));
  Assert.IsFalse(TAtlasComponentsView.ParseDetails('{"x":1}', mAnswer));
end;

procedure TAtlasComponentsViewTests.ReadsSbomAnswer;
var
  mFile: string;
  mCount: Integer;
begin
  Assert.IsTrue(TAtlasComponentsView.ParseSbom('{"written":true,"file":"C:\\P\\Kasse.cdx.json","components":11}',
    mFile, mCount));
  Assert.AreEqual('C:\P\Kasse.cdx.json', mFile);
  Assert.AreEqual(11, mCount);
  Assert.IsFalse(TAtlasComponentsView.ParseSbom('{"written":false}', mFile, mCount));
  Assert.IsFalse(TAtlasComponentsView.ParseSbom('', mFile, mCount));
end;

procedure TAtlasComponentsViewTests.DetailsGiveWayFirst;
begin
  Assert.AreEqual(TAtlasComponentsView.cDetailsHeight, TAtlasComponentsView.DetailsHeight(600));
  Assert.AreEqual(TAtlasComponentsView.cDetailsHeight, TAtlasComponentsView.DetailsHeight(
    TAtlasComponentsView.cMinListHeight + TAtlasComponentsView.cDetailsHeight));
  // Etwas weniger Platz: Der Detailbereich schrumpft, die Liste behält ihre 100.
  Assert.AreEqual(62, TAtlasComponentsView.DetailsHeight(TAtlasComponentsView.cMinListHeight + 62));
  // Sehr wenig Platz: nie unter 60.
  Assert.AreEqual(TAtlasComponentsView.cMinDetailsHeight, TAtlasComponentsView.DetailsHeight(120));
end;

procedure TAtlasComponentsViewTests.ShortNameKeepsFileOnly;
begin
  Assert.AreEqual('Kasse.map', TAtlasComponentsView.ShortName('C:\P\Win64\Kasse.map'));
  Assert.AreEqual('Kasse.map', TAtlasComponentsView.ShortName('C:/P/Win64/Kasse.map'));
  Assert.AreEqual('', TAtlasComponentsView.ShortName(''));
end;

procedure TAtlasComponentsViewTests.FailureCarriesFieldMessageAndSuggestion;
var
  mOutcome: TAtlasComponentsSaveOutcome;
begin
  mOutcome := TAtlasComponentsSaveOutcome.Failure('license', 'Unknown.', 'MIT');
  Assert.IsFalse(mOutcome.Ok);
  Assert.AreEqual('license', mOutcome.Field);
  Assert.AreEqual('Unknown.', mOutcome.Message);
  Assert.AreEqual('MIT', mOutcome.Suggestion);
end;

procedure TAtlasComponentsViewTests.PendingAnswerIsRecognized;
begin
  Assert.IsTrue(TAtlasComponentsView.IsPending('{"project":"C:\\P\\Kasse.dproj","pending":true}'));
  Assert.IsFalse(TAtlasComponentsView.IsPending('{"project":"C:\\P\\Kasse.dproj","components":[]}'));
  Assert.IsFalse(TAtlasComponentsView.IsPending(''));
  Assert.IsFalse(TAtlasComponentsView.IsPending('[true]'));
end;

procedure TAtlasComponentsViewTests.LateEmptyAnswerIsTimeout;
begin
  Assert.IsTrue(TAtlasComponentsView.FailureText(200) = TAtlasComponentsTextId.Failed, 'schnell: Fehler');
  Assert.IsTrue(
    TAtlasComponentsView.FailureText(TAtlasComponentsView.cTimeoutAfterMs) = TAtlasComponentsTextId.Timeout,
    'nach dem Zeitlimit: Zeitüberschreitung');
  Assert.AreNotEqual(TAtlasComponentsStrings.Text(TAtlasComponentsTextId.Failed),
    TAtlasComponentsStrings.Text(TAtlasComponentsTextId.Timeout));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasComponentsViewTests);

end.
