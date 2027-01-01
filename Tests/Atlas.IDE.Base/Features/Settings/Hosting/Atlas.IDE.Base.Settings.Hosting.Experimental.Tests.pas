unit Atlas.IDE.Base.Settings.Hosting.Experimental.Tests;

// Tests zu TAtlasIdeExperimental (#834, #3990): Solange experimentelle Schalter wirken, steht genau eine neutrale
// Zeile mit ihren Schlüsseln im Atlas-Statusfeld, in der Sprache von Base; ohne wirksame Schalter und nach der
// Freigabe ist sie weg.

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Base.Settings.Hosting.Services,
  Atlas.IDE.Base.Settings.Hosting.Experimental,
  Atlas.Plugin.Localization.Strings;

type
  [TestFixture]
  TIdeExperimentalTests = class
  private
    FBefore: TAtlasSettingsServices;
    FLanguage: TAtlasLanguage;
    FActive: TArray<string>;
    FExperimental: TAtlasIdeExperimental;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Wirksame Schalter: eine neutrale Zeile mit Text und Tooltip "Experimental on: a, b".</summary>
    [Test]
    procedure ActiveSwitchesShowNeutralLine;
    /// <summary>Die Zeile folgt der Sprache von Base und der Liste; es bleibt eine Zeile.</summary>
    [Test]
    procedure LineFollowsLanguageAndList;
    /// <summary>Wirkt kein Schalter mehr, ist die Zeile weg; ApplySettings ohne Zeile tut nichts.</summary>
    [Test]
    procedure NoActiveSwitchRemovesLine;
    /// <summary>Die Freigabe nimmt die Zeile heraus; ein neues Objekt zeigt sie wieder.</summary>
    [Test]
    procedure FreeRemovesLine;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Status.Contract,
  Atlas.Plugin.Status.Registry;

/// <summary>Die Zeile der experimentellen Funktionen im Statusfeld; nil ohne.</summary>
function ExperimentalLine: IAtlasStatusItem;
begin
  Result := TAtlasStatusRegistry.Default.Find(TAtlasIdeExperimental.cStatusId);
end;

{ TIdeExperimentalTests }

procedure TIdeExperimentalTests.Setup;
var
  mServices: TAtlasSettingsServices;
begin
  FBefore := TAtlasSettingsHost.Services;
  FLanguage := TAtlasStrings.Language;
  TAtlasStrings.Language := TAtlasLanguage.English;
  FActive := nil;
  FExperimental := TAtlasIdeExperimental.Create;
  mServices := Default(TAtlasSettingsServices);
  mServices.ActiveExperimental :=
    function: TArray<string>
    begin
      Result := FActive;
    end;
  TAtlasSettingsHost.Use(mServices);
end;

procedure TIdeExperimentalTests.TearDown;
begin
  FreeAndNil(FExperimental);
  FActive := nil;
  TAtlasSettingsHost.Use(FBefore);
  FBefore := Default(TAtlasSettingsServices);
  TAtlasStrings.Language := FLanguage;
end;

procedure TIdeExperimentalTests.ActiveSwitchesShowNeutralLine;
var
  mLine: IAtlasStatusItem;
begin
  Assert.IsNull(ExperimentalLine);
  FActive := ['experimental.a', 'experimental.b'];
  FExperimental.ApplySettings;
  mLine := ExperimentalLine;
  Assert.IsNotNull(mLine);
  Assert.AreEqual('Experimental on: experimental.a, experimental.b', mLine.Text);
  Assert.AreEqual('Experimental on: experimental.a, experimental.b', mLine.Summary);
  Assert.AreEqual(Ord(TAtlasStatusState.Neutral), Ord(mLine.State));
  Assert.AreEqual(TAtlasIdeExperimental.cStatusOrder, mLine.Order);
end;

procedure TIdeExperimentalTests.LineFollowsLanguageAndList;
var
  mCount: Integer;
  mItem: IAtlasStatusItem;
begin
  FActive := ['experimental.a'];
  FExperimental.ApplySettings;
  FActive := ['experimental.b'];
  TAtlasStrings.Language := TAtlasLanguage.German;
  FExperimental.ApplySettings;
  Assert.AreEqual('Experimentell an: experimental.b', ExperimentalLine.Text);
  mCount := 0;
  for mItem in TAtlasStatusRegistry.Default.Items do
  begin
    if mItem.Id = TAtlasIdeExperimental.cStatusId then
    begin
      Inc(mCount);
    end;
  end;
  Assert.AreEqual(1, mCount, 'eine Zeile, nicht eine je Aufruf');
end;

procedure TIdeExperimentalTests.NoActiveSwitchRemovesLine;
begin
  FActive := ['experimental.a'];
  FExperimental.ApplySettings;
  FActive := nil;
  FExperimental.ApplySettings;
  Assert.IsNull(ExperimentalLine);
  FExperimental.ApplySettings;
  Assert.IsNull(ExperimentalLine);
end;

procedure TIdeExperimentalTests.FreeRemovesLine;
begin
  FActive := ['experimental.a'];
  FExperimental.ApplySettings;
  FreeAndNil(FExperimental);
  Assert.IsNull(ExperimentalLine);
  // Ein neues Objekt legt die Zeile wieder an.
  FExperimental := TAtlasIdeExperimental.Create;
  Assert.IsNull(ExperimentalLine, 'erst mit ApplySettings');
  FExperimental.ApplySettings;
  Assert.IsNotNull(ExperimentalLine);
end;

initialization
  TDUnitX.RegisterTestFixture(TIdeExperimentalTests);

end.
