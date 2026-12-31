unit Atlas.IDE.Build.Components.Providers.View.Tests;

// Fenster „Atlas Components“ (#3618), Kern (Atlas.IDE.Build.Components.Contract und .Providers.View): Antworten des
// Servers lesen (Stückliste, Angaben ergänzen, Stückliste schreiben), Argumente der Befehle, Filter und Reihenfolge der
// Liste und Zähler.

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Build.Components.Contract;

type
  [TestFixture]
  [Category('Atlas.IDE.Build')]
  TAtlasComponentsReaderTests = class
  private
    FLogic: IAtlasComponentsLogic;
  public
    [Setup]
    procedure SetUp;
    [TearDown]
    procedure TearDown;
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
    procedure FailureCarriesFieldMessageAndSuggestion;
    /// <summary>"pending" heißt: Der Server ermittelt noch; eine fertige Antwort und Unlesbares nicht.</summary>
    [Test]
    procedure PendingAnswerIsRecognized;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Build.Components.Providers.View,
  Atlas.Tests.ComponentsAnswer;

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

function NoFilter: TAtlasComponentFilter;
begin
  Result := Default(TAtlasComponentFilter);
end;

{ TAtlasComponentsReaderTests }

procedure TAtlasComponentsReaderTests.SetUp;
begin
  FLogic := TAtlasComponentsReader.Create;
end;

procedure TAtlasComponentsReaderTests.TearDown;
begin
  FLogic := nil;
end;

procedure TAtlasComponentsReaderTests.ReadsTargetAndRows;
var
  mSet: TAtlasComponentsSet;
begin
  mSet := TTestComponentsAnswer.Parse(cAnswer);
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

procedure TAtlasComponentsReaderTests.ReadsMissingFlagsAndUsedBy;
var
  mSet: TAtlasComponentsSet;
begin
  mSet := TTestComponentsAnswer.Parse(cAnswer);
  Assert.AreEqual(2, mSet.Rows[0].UsedBy);
  Assert.IsFalse(mSet.Rows[0].MissingVersion);
  Assert.IsTrue(mSet.Rows[1].MissingVersion);
  Assert.IsTrue(mSet.Rows[1].MissingLicense);
  Assert.IsFalse(mSet.Rows[3].MissingVersion);
  Assert.IsTrue(mSet.Rows[3].MissingLicense);
end;

procedure TAtlasComponentsReaderTests.ErrorAnswerIsNoSet;
var
  mSet: TAtlasComponentsSet;
begin
  Assert.IsFalse(FLogic.ParseSetText('{"error":"Projekt unbekannt"}', mSet));
  Assert.AreEqual(0, Integer(Length(mSet.Rows)));
end;

procedure TAtlasComponentsReaderTests.BrokenAnswerIsNoSet;
var
  mSet: TAtlasComponentsSet;
begin
  Assert.IsFalse(FLogic.ParseSetText('', mSet));
  Assert.IsFalse(FLogic.ParseSetText('kein json', mSet));
  Assert.IsFalse(FLogic.ParseSetText('[1,2]', mSet));
end;

procedure TAtlasComponentsReaderTests.UnknownOriginCountsAsLibrary;
begin
  Assert.AreEqual(Ord(TAtlasComponentOrigin.ThirdParty), Ord(TAtlasComponentsReader.OriginOf('library')));
  Assert.AreEqual(Ord(TAtlasComponentOrigin.ProjectGroup), Ord(TAtlasComponentsReader.OriginOf('PROJECTGROUP')));
  Assert.AreEqual(Ord(TAtlasComponentOrigin.RuntimeFile), Ord(TAtlasComponentsReader.OriginOf('runtimeFile')));
  Assert.AreEqual(Ord(TAtlasComponentOrigin.ThirdParty), Ord(TAtlasComponentsReader.OriginOf('etwas Neues')));
end;

procedure TAtlasComponentsReaderTests.ShownIsGroupedByOriginThenName;
var
  mSet: TAtlasComponentsSet;
  mShown: TArray<Integer>;
begin
  mSet := TTestComponentsAnswer.Parse(cAnswer);
  mShown := FLogic.Shown(mSet.Rows, NoFilter);
  Assert.AreEqual(4, Integer(Length(mShown)));
  // Installation (Vcl), Bibliotheken (Spring4D, Zeos), Laufzeitdateien (libeay32.dll).
  Assert.AreEqual('Vcl', mSet.Rows[mShown[0]].Name);
  Assert.AreEqual('Spring4D', mSet.Rows[mShown[1]].Name);
  Assert.AreEqual('Zeos', mSet.Rows[mShown[2]].Name);
  Assert.AreEqual('libeay32.dll', mSet.Rows[mShown[3]].Name);
end;

procedure TAtlasComponentsReaderTests.FilterByOriginMissingAndSearch;
var
  mSet: TAtlasComponentsSet;
  mFilter: TAtlasComponentFilter;
begin
  mSet := TTestComponentsAnswer.Parse(cAnswer);
  mFilter := NoFilter;
  mFilter.HasOrigin := True;
  mFilter.Origin := TAtlasComponentOrigin.ThirdParty;
  Assert.AreEqual(2, Integer(Length(FLogic.Shown(mSet.Rows, mFilter))));
  mFilter.OnlyMissing := True;
  Assert.AreEqual(1, Integer(Length(FLogic.Shown(mSet.Rows, mFilter))));
  mFilter := NoFilter;
  mFilter.Search := ' apache ';
  Assert.AreEqual(1, Integer(Length(FLogic.Shown(mSet.Rows, mFilter))));
  mFilter.Search := 'spring4d team';
  Assert.AreEqual(1, Integer(Length(FLogic.Shown(mSet.Rows, mFilter))));
  mFilter.Search := 'gibt es nicht';
  Assert.AreEqual(0, Integer(Length(FLogic.Shown(mSet.Rows, mFilter))));
end;

procedure TAtlasComponentsReaderTests.CountsPerOriginAndMissing;
var
  mSet: TAtlasComponentsSet;
  mShown: TArray<Integer>;
begin
  mSet := TTestComponentsAnswer.Parse(cAnswer);
  mShown := FLogic.Shown(mSet.Rows, NoFilter);
  Assert.AreEqual(2, FLogic.CountIn(mSet.Rows, mShown, TAtlasComponentOrigin.ThirdParty));
  Assert.AreEqual(1, FLogic.CountIn(mSet.Rows, mShown, TAtlasComponentOrigin.Installation));
  Assert.AreEqual(0, FLogic.CountIn(mSet.Rows, mShown, TAtlasComponentOrigin.ProjectGroup));
  Assert.AreEqual(2, mSet.MissingCount);
end;

procedure TAtlasComponentsReaderTests.OnlyLibrariesWithFolderCanBeCompleted;
var
  mSet: TAtlasComponentsSet;
begin
  mSet := TTestComponentsAnswer.Parse(cAnswer);
  Assert.IsTrue(mSet.Rows[1].CanComplete);
  Assert.IsFalse(mSet.Rows[2].CanComplete);
  Assert.IsFalse(mSet.Rows[3].CanComplete);
end;

procedure TAtlasComponentsReaderTests.ComponentsArgumentsLeaveOutEmptyTarget;
var
  mText: string;
begin
  mText := FLogic.ComponentsArguments('C:\P\Kasse.dproj', '', '');
  Assert.IsTrue(Pos('"project"', mText) > 0);
  Assert.AreEqual(0, Pos('"config"', mText));
  Assert.AreEqual(0, Pos('"platform"', mText));
  mText := FLogic.ComponentsArguments('C:\P\Kasse.dproj', 'Release', 'Win64');
  Assert.IsTrue(Pos('"config":"Release"', mText) > 0);
  Assert.IsTrue(Pos('"platform":"Win64"', mText) > 0);
end;

procedure TAtlasComponentsReaderTests.SbomArgumentsAskToWrite;
var
  mText: string;
begin
  mText := FLogic.SbomArguments('C:\P\Kasse.dproj', 'Release', 'Win64', 'spdx');
  Assert.IsTrue(Pos('"write":true', mText) > 0);
  Assert.IsTrue(Pos('"background":true', mText) > 0, 'im Hintergrund des Servers (#3618)');
  Assert.IsTrue(Pos('"format":"spdx"', mText) > 0);
  Assert.AreEqual(0, Pos('"format"', FLogic.SbomArguments('C:\P\Kasse.dproj', '', '', '')));
end;

procedure TAtlasComponentsReaderTests.DetailsArgumentsCarryMatchAndText;
var
  mDetails: TAtlasComponentDetails;
  mText: string;
begin
  mDetails := Default(TAtlasComponentDetails);
  mDetails.Folder := 'C:\Lib\Zeos';
  mDetails.Name := 'Zeos';
  mDetails.Version := '8.0';
  mDetails.License := 'MPL-2.0';
  mText := FLogic.DetailsArguments(mDetails, '{}');
  Assert.IsTrue(Pos('"match":"C:\\Lib\\Zeos"', mText) > 0);
  Assert.IsTrue(Pos('"license":"MPL-2.0"', mText) > 0);
  Assert.IsTrue(Pos('"text":"{}"', mText) > 0);
end;

procedure TAtlasComponentsReaderTests.ReadsDetailsAnswers;
var
  mAnswer: TAtlasDetailsAnswer;
begin
  Assert.IsTrue(FLogic.ParseDetails('{"ok":true,"text":"{\"a\":1}","license":"MIT"}', mAnswer));
  Assert.IsTrue(mAnswer.Ok);
  Assert.AreEqual('MIT', mAnswer.License);
  Assert.IsTrue(FLogic.ParseDetails(
    '{"ok":false,"field":"license","message":"unbekannt","suggestion":"MIT"}', mAnswer));
  Assert.IsFalse(mAnswer.Ok);
  Assert.AreEqual('license', mAnswer.Field);
  Assert.AreEqual('MIT', mAnswer.Suggestion);
  Assert.IsFalse(FLogic.ParseDetails('', mAnswer));
  Assert.IsFalse(FLogic.ParseDetails('{"x":1}', mAnswer));
end;

procedure TAtlasComponentsReaderTests.ReadsSbomAnswer;
var
  mFile: string;
  mCount: Integer;
begin
  Assert.IsTrue(FLogic.ParseSbom('{"written":true,"file":"C:\\P\\Kasse.cdx.json","components":11}',
    mFile, mCount));
  Assert.AreEqual('C:\P\Kasse.cdx.json', mFile);
  Assert.AreEqual(11, mCount);
  Assert.IsFalse(FLogic.ParseSbom('{"written":false}', mFile, mCount));
  Assert.IsFalse(FLogic.ParseSbom('', mFile, mCount));
end;

procedure TAtlasComponentsReaderTests.FailureCarriesFieldMessageAndSuggestion;
var
  mOutcome: TAtlasComponentsSaveOutcome;
begin
  mOutcome := TAtlasComponentsSaveOutcome.Failure('license', 'Unknown.', 'MIT');
  Assert.IsFalse(mOutcome.Ok);
  Assert.AreEqual('license', mOutcome.Field);
  Assert.AreEqual('Unknown.', mOutcome.Message);
  Assert.AreEqual('MIT', mOutcome.Suggestion);
end;

procedure TAtlasComponentsReaderTests.PendingAnswerIsRecognized;
begin
  Assert.IsTrue(FLogic.IsPending('{"project":"C:\\P\\Kasse.dproj","pending":true}'));
  Assert.IsFalse(FLogic.IsPending('{"project":"C:\\P\\Kasse.dproj","components":[]}'));
  Assert.IsFalse(FLogic.IsPending(''));
  Assert.IsFalse(FLogic.IsPending('[true]'));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasComponentsReaderTests);

end.
