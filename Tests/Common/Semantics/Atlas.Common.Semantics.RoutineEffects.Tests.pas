unit Atlas.Common.Semantics.RoutineEffects.Tests;

// Wirkungen einer Routine (#3928): Zusammenfassung „Wirkungen: …“, erste Stelle, Grenzen, JSON und die Tabelle
// der bekannten Aufrufe.

interface

uses
  DUnitX.TestFramework,
  Atlas.Common.Semantics.RoutineEffects;

type
  [TestFixture]
  TRoutineEffectsTests = class
  private
    function Sample: TRoutineEffects;
    function English(const AEffects: TRoutineEffects): string;
  public
    [Test]
    procedure SummaryNamesBlockingPathVclAndRaises;
    [Test]
    procedure DirectCallHasNoPath;
    [Test]
    procedure PossibleSitesSaySo;
    [Test]
    procedure NoVclOnlyWhenComplete;
    /// <summary>Unter der Tiefe blieb etwas ungelesen: kein „kein VCL“, aber auch nicht „unvollständig“.</summary>
    [Test]
    procedure DepthReachedDropsNoVclOnly;
    [Test]
    procedure MarkdownLinksFirstSite;
    [Test]
    procedure PlainTextHasPlaceWithoutLink;
    [Test]
    procedure JsonCarriesSitesAndSummary;
    [Test]
    procedure JsonNamesLeadAndPossibleSites;
    [Test]
    procedure EmptyGivesNothing;
    [Test]
    procedure KnownCallsByTypeAndName;
    [Test]
    procedure UnknownCallsAreNotClassified;
    [Test]
    procedure CommonBasesAreObjectAndComponent;
    [Test]
    procedure ClassEntriesNameTypeAndMember;
    [Test]
    procedure UiUnitsAreVclAndFmx;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  Atlas.Text.Json,
  Atlas.Common.Localization.Texts;

const
  cDepth = 4;
  /// <summary>Zeile (ab 0) der Stelle in Cache.pas; angezeigt als 144.</summary>
  cLine = 143;
  cVclLine = 150;
  cThreadLine = 151;

function Site(AKind: TEffectKind; const ACall: string; const APath: TArray<string>; const AFileName: string;
  ALine: Integer): TEffectSite;
begin
  Result := Default(TEffectSite);
  Result.Kind := AKind;
  Result.Call := ACall;
  Result.Path := APath;
  Result.FileName := AFileName;
  Result.Line := ALine;
end;

function TRoutineEffectsTests.Sample: TRoutineEffects;
begin
  Result := Default(TRoutineEffects);
  Result.Target := 'Reload';
  Result.Depth := cDepth;
  Result.Sites := [Site(TEffectKind.FileIo, 'TFile.ReadAllBytes', ['LoadIndex'], 'C:\P\Cache.pas', cLine)];
  Result.Raises := ['EFOpenError'];
end;

function TRoutineEffectsTests.English(const AEffects: TRoutineEffects): string;
var
  mLanguage: TTextLanguage;
begin
  mLanguage := TAtlasLocale.Language;
  TAtlasLocale.Use(TTextLanguage.English);
  try
    Result := AEffects.Summary;
  finally
    TAtlasLocale.Use(mLanguage);
  end;
end;

procedure TRoutineEffectsTests.SummaryNamesBlockingPathVclAndRaises;
var
  mEffects: TRoutineEffects;
begin
  mEffects := Sample;
  Assert.AreEqual('blocks (file I/O via LoadIndex → TFile.ReadAllBytes) · no VCL · raises EFOpenError',
    English(mEffects));
  mEffects.Sites := mEffects.Sites + [Site(TEffectKind.Vcl, 'TLabel.Caption', nil, 'C:\P\Cache.pas', cVclLine),
    Site(TEffectKind.Thread, 'TTask.Run', nil, 'C:\P\Cache.pas', cThreadLine)];
  mEffects.Raises := ['EFOpenError', 'EReadError', 'EConvertError', 'EAbort'];
  Assert.AreEqual('blocks (file I/O via LoadIndex → TFile.ReadAllBytes) · VCL access (TLabel.Caption) · ' +
    'starts threads (TTask.Run) · raises EFOpenError, EReadError, EConvertError …', English(mEffects));
end;

procedure TRoutineEffectsTests.DirectCallHasNoPath;
var
  mEffects: TRoutineEffects;
begin
  mEffects := Sample;
  mEffects.Sites := [Site(TEffectKind.Wait, 'Sleep', nil, 'C:\P\Cache.pas', 10)];
  mEffects.Raises := nil;
  Assert.AreEqual('blocks (waiting: Sleep) · no VCL', English(mEffects));
end;

procedure TRoutineEffectsTests.PossibleSitesSaySo;
var
  mEffects: TRoutineEffects;
begin
  mEffects := Sample;
  mEffects.Sites[0].Path := TArray<string>.Create('IStore.Load', 'TFileStore.Load');
  mEffects.Sites[0].Possible := True;
  mEffects.Sites := mEffects.Sites + [Site(TEffectKind.Vcl, 'TLabel.Caption', nil, 'C:\P\Cache.pas', cVclLine)];
  mEffects.Raises := nil;
  Assert.AreEqual('possibly blocks (file I/O via IStore.Load → TFileStore.Load → TFile.ReadAllBytes) · ' +
    'VCL access (TLabel.Caption)', English(mEffects));
end;

procedure TRoutineEffectsTests.NoVclOnlyWhenComplete;
var
  mEffects: TRoutineEffects;
begin
  mEffects := Sample;
  mEffects.Raises := nil;
  mEffects.Virtuals := 2;
  Assert.IsFalse(mEffects.IsComplete);
  Assert.AreEqual('blocks (file I/O via LoadIndex → TFile.ReadAllBytes) · incomplete', English(mEffects));
  mEffects.Virtuals := 0;
  mEffects.Unresolved := 1;
  Assert.IsTrue(mEffects.IsComplete);
  Assert.AreEqual('blocks (file I/O via LoadIndex → TFile.ReadAllBytes)', English(mEffects));
end;

procedure TRoutineEffectsTests.DepthReachedDropsNoVclOnly;
var
  mEffects: TRoutineEffects;
  mJson: TJSONObject;
begin
  mEffects := Sample;
  mEffects.Raises := nil;
  mEffects.DepthReached := True;
  Assert.AreEqual('blockiert (Datei-IO über LoadIndex → TFile.ReadAllBytes)', mEffects.Summary);
  Assert.IsTrue(mEffects.IsComplete);
  mJson := mEffects.ToJson;
  try
    Assert.IsTrue(TJsonRead.Flag(mJson, 'depthReached'));
  finally
    mJson.Free;
  end;
end;

procedure TRoutineEffectsTests.MarkdownLinksFirstSite;
var
  mLanguage: TTextLanguage;
  mText: string;
begin
  mLanguage := TAtlasLocale.Language;
  TAtlasLocale.Use(TTextLanguage.English);
  try
    mText := Sample.ToMarkdown;
  finally
    TAtlasLocale.Use(mLanguage);
  end;
  Assert.IsTrue(mText.StartsWith('**Effects:** blocks (file I/O via LoadIndex → TFile.ReadAllBytes)'), mText);
  Assert.IsTrue(mText.Contains(#10#10 + 'First site: [Cache.pas:144]('), mText);
  Assert.IsTrue(mText.EndsWith('#L144)'), mText);
end;

procedure TRoutineEffectsTests.PlainTextHasPlaceWithoutLink;
var
  mLanguage: TTextLanguage;
  mText: string;
begin
  mLanguage := TAtlasLocale.Language;
  TAtlasLocale.Use(TTextLanguage.English);
  try
    mText := Sample.ToPlainText;
  finally
    TAtlasLocale.Use(mLanguage);
  end;
  Assert.AreEqual('Effects: blocks (file I/O via LoadIndex → TFile.ReadAllBytes) · no VCL · raises EFOpenError' +
    #10 + 'First site: Cache.pas:144', mText);
end;

procedure TRoutineEffectsTests.JsonCarriesSitesAndSummary;
var
  mJson: TJSONObject;
  mSites: TArray<TJSONObject>;
begin
  mJson := Sample.ToJson;
  try
    Assert.IsNotNull(mJson);
    Assert.AreNotEqual('', TJsonRead.Text(mJson, 'summary'));
    Assert.AreEqual(cDepth, TJsonRead.Int(mJson, 'depth'));
    mSites := TJsonRead.Objects(mJson, 'sites');
    Assert.AreEqual(1, Integer(Length(mSites)));
    Assert.AreEqual('fileIo', TJsonRead.Text(mSites[0], 'kind'));
    Assert.AreEqual('TFile.ReadAllBytes', TJsonRead.Text(mSites[0], 'call'));
    Assert.AreEqual('LoadIndex', string.Join(',', TJsonRead.Strings(mSites[0], 'path')));
    Assert.AreEqual(cLine, TJsonRead.Int(mSites[0], 'line'));
    Assert.AreEqual('EFOpenError', string.Join(',', TJsonRead.Strings(mJson, 'raises')));
    Assert.IsFalse(TJsonRead.Flag(mJson, 'truncated'));
  finally
    mJson.Free;
  end;
end;

procedure TRoutineEffectsTests.JsonNamesLeadAndPossibleSites;
var
  mEffects: TRoutineEffects;
  mJson: TJSONObject;
  mSites: TArray<TJSONObject>;
begin
  // Die erste blockierende Stelle führt, auch wenn der VCL-Zugriff vorher gefunden wurde.
  mEffects := Sample;
  mEffects.Sites := [Site(TEffectKind.Vcl, 'TLabel.Caption', nil, 'C:\P\Cache.pas', cVclLine), mEffects.Sites[0]];
  mEffects.Sites[1].Possible := True;
  mJson := mEffects.ToJson;
  try
    Assert.AreEqual(1, TJsonRead.Int(mJson, 'lead'));
    mSites := TJsonRead.Objects(mJson, 'sites');
    Assert.IsFalse(TJsonRead.Flag(mSites[0], 'possible'));
    Assert.IsTrue(TJsonRead.Flag(mSites[1], 'possible'));
  finally
    mJson.Free;
  end;
end;

procedure TRoutineEffectsTests.EmptyGivesNothing;
var
  mEffects: TRoutineEffects;
begin
  mEffects := Sample;
  mEffects.Sites := nil;
  Assert.IsTrue(mEffects.IsEmpty);
  Assert.AreEqual('', mEffects.Summary);
  Assert.AreEqual('', mEffects.ToMarkdown);
  Assert.AreEqual('', mEffects.ToPlainText);
  Assert.IsNull(mEffects.ToJson);
end;

procedure TRoutineEffectsTests.KnownCallsByTypeAndName;
var
  mKind: TEffectKind;
begin
  Assert.IsTrue(TKnownEffects.Classify('', 'Sleep', mKind));
  Assert.AreEqual<TEffectKind>(TEffectKind.Wait, mKind);
  Assert.IsTrue(TKnownEffects.Classify('TFile', 'ReadAllText', mKind));
  Assert.AreEqual<TEffectKind>(TEffectKind.FileIo, mKind);
  Assert.IsTrue(TKnownEffects.Classify('tstrings', 'loadfromfile', mKind));
  Assert.AreEqual<TEffectKind>(TEffectKind.FileIo, mKind);
  Assert.IsTrue(TKnownEffects.Classify('THTTPClient', 'Get', mKind));
  Assert.AreEqual<TEffectKind>(TEffectKind.Network, mKind);
  Assert.IsTrue(TKnownEffects.Classify('', 'CreateProcess', mKind));
  Assert.AreEqual<TEffectKind>(TEffectKind.Process, mKind);
  Assert.IsTrue(TKnownEffects.Classify('TTask', 'Run', mKind));
  Assert.AreEqual<TEffectKind>(TEffectKind.Thread, mKind);
  Assert.IsTrue(TKnownEffects.Classify('TThread', 'WaitFor', mKind));
  Assert.AreEqual<TEffectKind>(TEffectKind.Wait, mKind);
  Assert.IsTrue(TKnownEffects.Classify('', 'ShowMessage', mKind));
  Assert.AreEqual<TEffectKind>(TEffectKind.Vcl, mKind);
end;

procedure TRoutineEffectsTests.UnknownCallsAreNotClassified;
var
  mKind: TEffectKind;
begin
  Assert.IsFalse(TKnownEffects.Classify('', 'ReadAllText', mKind));
  Assert.IsFalse(TKnownEffects.Classify('TMyFile', 'ReadAllText', mKind));
  Assert.IsFalse(TKnownEffects.Classify('TTask', 'CurrentTask', mKind));
  Assert.IsFalse(TKnownEffects.Classify('TDienst', 'Sleep', mKind));
  Assert.IsFalse(TKnownEffects.Classify('', '', mKind));
  // Einen HTTP-Client anzulegen oder freizugeben überträgt noch nichts.
  Assert.IsFalse(TKnownEffects.Classify('THTTPClient', 'Create', mKind));
  Assert.IsFalse(TKnownEffects.Classify('TIdHTTP', 'Free', mKind));
end;

procedure TRoutineEffectsTests.CommonBasesAreObjectAndComponent;
begin
  Assert.IsTrue(TKnownEffects.IsCommonBase('TObject'));
  Assert.IsTrue(TKnownEffects.IsCommonBase('tcomponent'));
  Assert.IsFalse(TKnownEffects.IsCommonBase('THandleObject'));
  Assert.IsFalse(TKnownEffects.IsCommonBase(''));
end;

procedure TRoutineEffectsTests.ClassEntriesNameTypeAndMember;
var
  mEntries: string;
begin
  mEntries := ',' + string.Join(',', TKnownEffects.ClassEntries) + ',';
  Assert.IsTrue(mEntries.Contains(',TEvent.WaitFor,'), mEntries);
  Assert.IsTrue(mEntries.Contains(',TIdHTTP.*,'), mEntries);
  // Freie Routinen wie Sleep haben keine Klasse.
  Assert.IsFalse(mEntries.Contains(',.'), mEntries);
end;

procedure TRoutineEffectsTests.UiUnitsAreVclAndFmx;
begin
  Assert.IsTrue(TKnownEffects.IsUiUnit('Vcl.StdCtrls'));
  Assert.IsTrue(TKnownEffects.IsUiUnit('FMX.Controls'));
  Assert.IsTrue(TKnownEffects.IsUiUnit('vcl.forms'));
  Assert.IsFalse(TKnownEffects.IsUiUnit('System.Classes'));
  Assert.IsFalse(TKnownEffects.IsUiUnit('Vclx'));
  Assert.IsFalse(TKnownEffects.IsUiUnit(''));
end;

end.
