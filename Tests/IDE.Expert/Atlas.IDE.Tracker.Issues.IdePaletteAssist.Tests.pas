/// <summary>Tests der Abfrage-Hilfe in der Issue-Suche der Befehlspalette (#2438) mit festen Antworten.</summary>
unit Atlas.IDE.Tracker.Issues.IdePaletteAssist.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Commands.Palette,
  Atlas.Plugin.Settings.Access,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.QueryAssist,
  Atlas.IDE.Tracker.Issues.IdePaletteAssist,
  Atlas.IDE.Tracker.Issues.Hosting.QueryEdit.TestSupport;

type
  /// <summary>Fragen, Verwerfen und Ergänzen der Gruppe.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Tracker')]
  TAtlasIdePaletteAssistTests = class
  private
    /// <summary>Einstellungen vor dem Test.</summary>
    FPrevious: TAtlasSettingsSource;
    /// <summary>Feste Antworten.</summary>
    FFake: TFakeQueryAssist;
    /// <summary>Hält die Antworten.</summary>
    FFakeRef: IAtlasQueryAssist;
    /// <summary>Prüfling.</summary>
    FAssist: TAtlasIdePaletteAssist;
    /// <summary>Gemeldete Antworten.</summary>
    FAnswers: Integer;
    /// <summary>Schaltet issues.queryAssist.</summary>
    procedure UseSetting(AOn: Boolean);
    /// <summary>Tracker der Tests.</summary>
    function Target: TAtlasTrackerTarget;
    /// <summary>Tippt APattern in die Palette.</summary>
    procedure Enter(const APattern: string);
    /// <summary>Suchtext des ersten Eintrags der ergänzten Gruppe; '' ohne Einträge.</summary>
    function FirstRow: string;
  public
    /// <summary>Einstellung an, Prüfling anlegen.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Prüfling und Einstellungen zurück.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Die Antwort wird gemeldet und ergänzt die Gruppe.</summary>
    [Test]
    procedure AnswerExtendsTheGroup;
    /// <summary>Die nächste Eingabe verwirft Antwort und laufende Frage.</summary>
    [Test]
    procedure NextInputForgetsTheAnswer;
    /// <summary>Eine Antwort zu einer älteren Eingabe zählt nicht.</summary>
    [Test]
    procedure LateAnswerIsIgnored;
    /// <summary>Text ohne Doppelpunkt und eine ausgeschaltete Hilfe fragen nicht.</summary>
    [Test]
    procedure PlainTextAndSettingAskNothing;
  end;

implementation

uses
  Atlas.Plugin.Settings.StoreIo,
  Atlas.Tests.FixedSettings,
  Atlas.IDE.Tracker.Issues.PaletteSearch;

{ TAtlasIdePaletteAssistTests }

procedure TAtlasIdePaletteAssistTests.Setup;
begin
  FPrevious := TAtlasSettings.Source;
  UseSetting(True);
  FAnswers := 0;
  FFake := TFakeQueryAssist.Create;
  FFakeRef := FFake;
  FFake.Options := ['Offen', 'Offline'];
  FAssist := TAtlasIdePaletteAssist.Create(FFakeRef,
    procedure
    begin
      Inc(FAnswers);
    end);
end;

procedure TAtlasIdePaletteAssistTests.TearDown;
begin
  FAssist.Free;
  FAssist := nil;
  FFake := nil;
  FFakeRef := nil;
  TAtlasSettings.Use(FPrevious);
  FPrevious := Default(TAtlasSettingsSource);
end;

procedure TAtlasIdePaletteAssistTests.UseSetting(AOn: Boolean);
var
  mSettings: TAtlasPluginSettings;
begin
  mSettings := TAtlasPluginSettings.Defaults;
  mSettings.IssuesQueryAssist := AOn;
  TAtlasSettings.Use(TTestSettings.Fixed(mSettings));
end;

function TAtlasIdePaletteAssistTests.Target: TAtlasTrackerTarget;
begin
  Result := Default(TAtlasTrackerTarget);
  Result.Provider := TAtlasTrackerTarget.cYouTrack;
  Result.Project := 'ATL';
end;

procedure TAtlasIdePaletteAssistTests.Enter(const APattern: string);
begin
  FAssist.Changed(APattern, TAtlasIssuePaletteSearch.Parse(Target, APattern));
end;

function TAtlasIdePaletteAssistTests.FirstRow: string;
var
  mGroup: TAtlasPaletteGroup;
begin
  Result := '';
  mGroup := FAssist.Extend(TAtlasPaletteGroup.Create('Issues', '', '', nil));
  if Length(mGroup.Items) > 0 then
  begin
    Result := mGroup.Items[0].Rewrite;
  end;
end;

procedure TAtlasIdePaletteAssistTests.AnswerExtendsTheGroup;
begin
  Enter('#State: Of');
  Assert.AreEqual('', FFake.Questions, 'gefragt wird erst mit der Suche');
  FAssist.Ask(Target);
  Assert.AreEqual('State: Of^9;', FFake.Questions, 'ohne Auslöser, Einfügemarke am Ende');
  Assert.AreEqual('ATL;', FFake.Projects);
  Assert.AreEqual(1, FAnswers);
  Assert.AreEqual('#State: Offen', FirstRow);
end;

procedure TAtlasIdePaletteAssistTests.NextInputForgetsTheAnswer;
begin
  Enter('#State: Of');
  FAssist.Ask(Target);
  FFake.Cancels := 0;
  Enter('#State: Off');
  Assert.AreEqual(1, FFake.Cancels);
  Assert.AreEqual('', FirstRow);
  FAssist.Ask(Target);
  Assert.AreEqual('#State: Offen', FirstRow);
  FAssist.Clear;
  Assert.AreEqual('', FirstRow, 'Palette zu');
end;

procedure TAtlasIdePaletteAssistTests.LateAnswerIsIgnored;
begin
  FFake.Held := True;
  Enter('#State: Of');
  FAssist.Ask(Target);
  Enter('#Fehler');
  FFake.Release;
  Assert.AreEqual(0, FAnswers);
  Assert.AreEqual('', FirstRow);
end;

procedure TAtlasIdePaletteAssistTests.PlainTextAndSettingAskNothing;
begin
  Enter('#Speicherleck');
  FAssist.Ask(Target);
  UseSetting(False);
  Enter('#State: Of');
  FAssist.Ask(Target);
  Assert.AreEqual('', FFake.Questions);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasIdePaletteAssistTests);

end.
