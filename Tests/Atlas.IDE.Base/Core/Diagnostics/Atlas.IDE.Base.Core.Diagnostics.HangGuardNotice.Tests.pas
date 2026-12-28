/// <summary>Benachrichtigung der Hänger-Sicherung (#4009): Eintrag und Knöpfe je Stufe an einer echten Zentrale.
/// </summary>
unit Atlas.IDE.Base.Core.Diagnostics.HangGuardNotice.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Diagnostics.Contract,
  Atlas.Plugin.Localization.Language,
  Atlas.Plugin.Notifications.Contract,
  Atlas.IDE.Base.Core.Diagnostics.HangVerdict,
  Atlas.IDE.Base.Core.Diagnostics.HangGuardNotice;

type
  [TestFixture]
  TAtlasHangGuardNoticeTests = class
  private
    FLanguage: TAtlasLanguage;
    FCenter: IAtlasNotificationCenter;
    FCopied: string;
    FReleased: TArray<TAtlasFeature>;
    FSwitchedOn: TArray<TAtlasFeature>;
    FThresholdShown: Integer;
    /// <summary>Knöpfe, die ihre Aufrufe in den Feldern festhalten.</summary>
    function Steps: TAtlasHangGuardSteps;
    /// <summary>Urteil über die Atlas-Struktur mit AStage, zeigt es an der Zentrale.</summary>
    procedure Show(AStage: TAtlasHangStage);
    /// <summary>Einziger Eintrag der Zentrale.</summary>
    function Entry: IAtlasNotification;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure CountedHangStaysSilent;
    [Test]
    procedure BrakeOffersStackAndNormalPace;
    [Test]
    procedure SwitchOffOffersStackThresholdAndSwitchOn;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Notifications.Center,
  Atlas.Plugin.Notifications.Sources;

{ TAtlasHangGuardNoticeTests }

procedure TAtlasHangGuardNoticeTests.Setup;
begin
  FLanguage := TAtlasTextLanguage.Current;
  TAtlasTextLanguage.Current := TAtlasLanguage.German;
  FCenter := TAtlasNotificationCenter.Create;
  FCopied := '';
  FReleased := nil;
  FSwitchedOn := nil;
  FThresholdShown := 0;
end;

procedure TAtlasHangGuardNoticeTests.TearDown;
begin
  FCenter := nil;
  FCopied := '';
  FReleased := nil;
  FSwitchedOn := nil;
  TAtlasTextLanguage.Current := FLanguage;
end;

function TAtlasHangGuardNoticeTests.Steps: TAtlasHangGuardSteps;
begin
  Result.CopyText :=
    procedure(AText: string)
    begin
      FCopied := AText;
    end;
  Result.NormalPace :=
    procedure(AFeature: TAtlasFeature)
    begin
      FReleased := FReleased + [AFeature];
    end;
  Result.SwitchOn :=
    procedure(AFeature: TAtlasFeature)
    begin
      FSwitchedOn := FSwitchedOn + [AFeature];
    end;
  Result.ShowThreshold :=
    procedure
    begin
      Inc(FThresholdShown);
    end;
end;

procedure TAtlasHangGuardNoticeTests.Show(AStage: TAtlasHangStage);
var
  mVerdict: TAtlasHangVerdict;
begin
  mVerdict := Default(TAtlasHangVerdict);
  mVerdict.Feature := TAtlasFeature.FormStructure;
  mVerdict.Stage := AStage;
  mVerdict.Durations := TArray<Int64>.Create(1400);
  mVerdict.NormalMs := 300;
  mVerdict.SlowMs := 600;
  mVerdict.Stacks := 'Bericht des Wächters';
  TAtlasHangGuardNotice.Show(FCenter, mVerdict, 1000, Steps);
end;

function TAtlasHangGuardNoticeTests.Entry: IAtlasNotification;
var
  mItems: TArray<IAtlasNotification>;
begin
  mItems := FCenter.Items(TAtlasNotificationSources.cFuse);
  Assert.AreEqual(1, Integer(Length(mItems)), 'ein Eintrag der Sicherung');
  Result := mItems[0];
end;

procedure TAtlasHangGuardNoticeTests.CountedHangStaysSilent;
begin
  Show(TAtlasHangStage.Counted);
  Assert.AreEqual(0, Integer(Length(FCenter.Items)));
end;

procedure TAtlasHangGuardNoticeTests.BrakeOffersStackAndNormalPace;
var
  mEntry: IAtlasNotification;
begin
  Show(TAtlasHangStage.Braked);
  mEntry := Entry;
  Assert.AreEqual('Atlas-Struktur gebremst', mEntry.Title);
  Assert.AreEqual(Ord(TAtlasNotificationSeverity.Warning), Ord(mEntry.Severity));
  Assert.AreEqual(2, Integer(Length(mEntry.Actions)));
  Assert.AreEqual('Stapel kopieren', mEntry.Actions[0].Caption);
  Assert.AreEqual('Normaler Takt', mEntry.Actions[1].Caption);
  FCenter.RunAction(mEntry.Id, 0);
  Assert.AreEqual('Bericht des Wächters', FCopied);
  FCenter.RunAction(mEntry.Id, 1);
  Assert.AreEqual(1, Integer(Length(FReleased)));
  Assert.AreEqual(Ord(TAtlasFeature.FormStructure), Ord(FReleased[0]));
end;

procedure TAtlasHangGuardNoticeTests.SwitchOffOffersStackThresholdAndSwitchOn;
var
  mEntry: IAtlasNotification;
begin
  Show(TAtlasHangStage.SwitchedOff);
  mEntry := Entry;
  Assert.AreEqual('Atlas-Struktur nach 1 Hängern abgeschaltet', mEntry.Title);
  Assert.AreEqual(Ord(TAtlasNotificationSeverity.Error), Ord(mEntry.Severity));
  Assert.AreEqual(3, Integer(Length(mEntry.Actions)));
  Assert.AreEqual('Stapel kopieren', mEntry.Actions[0].Caption);
  Assert.AreEqual('Schwelle …', mEntry.Actions[1].Caption);
  Assert.AreEqual('Wieder einschalten', mEntry.Actions[2].Caption);
  FCenter.RunAction(mEntry.Id, 1);
  Assert.AreEqual(1, FThresholdShown);
  FCenter.RunAction(mEntry.Id, 2);
  Assert.AreEqual(1, Integer(Length(FSwitchedOn)));
  Assert.AreEqual(Ord(TAtlasFeature.FormStructure), Ord(FSwitchedOn[0]));
  Assert.AreEqual(0, Integer(Length(FReleased)), 'nur der gewählte Knopf wirkt');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasHangGuardNoticeTests);

end.
