unit Atlas.IDE.Assistants.Ai.Providers.Services.Tests;

// Dienste des Features Ai über den Vertrag, den die Shell hält: Einstellungen, Probe ohne Anbieter, Brücke zur IDE.
// Den Tageszähler prüft Atlas.IDE.Assistants.Ai.Internals.DailyCount.Tests (er schreibt unter %LOCALAPPDATA%).

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Assistants.Ai.Contract.Services;

type
  [TestFixture]
  [Category('Atlas.IDE.Assistants')]
  TAtlasAiServicesTests = class
  private
    FServices: IAtlasAiServices;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure SettingsAreTheCurrentOnes;
    [Test]
    procedure ProbeWithoutProviderAnswersAtOnce;
    [Test]
    procedure ModelsWithoutListAnswerAtOnce;
    [Test]
    procedure BridgeNamesTheOwnProvider;
  end;

implementation

uses
  System.Classes,
  Atlas.IDE.Base.Foundation.AiText,
  Atlas.Tests.AiTextFake,
  Atlas.IDE.Assistants.Ai.Contract,
  Atlas.IDE.Assistants.Ai.Contract.IdeAi,
  Atlas.IDE.Assistants.Ai.Contract.Settings,
  Atlas.IDE.Assistants.Ai.Internals.Settings,
  Atlas.IDE.Assistants.Ai.Providers.Services;

{ TAtlasAiServicesTests }

procedure TAtlasAiServicesTests.Setup;
begin
  FServices := TAtlasAiServices.Create;
end;

procedure TAtlasAiServicesTests.TearDown;
begin
  FServices := nil;
end;

procedure TAtlasAiServicesTests.SettingsAreTheCurrentOnes;
begin
  Assert.AreEqual(TAtlasAiSettings.Current.AssistantsProvider, FServices.Settings.AssistantsProvider);
  Assert.AreEqual(TAtlasAiSettings.Current.AssistantsDailyLimit, FServices.Settings.AssistantsDailyLimit);
end;

procedure TAtlasAiServicesTests.ProbeWithoutProviderAnswersAtOnce;
var
  mInput: TAtlasAssistantsProbeInput;
  mProbe: IAtlasAiProbe;
  mText: string;
begin
  mInput := Default(TAtlasAssistantsProbeInput);
  mInput.ProviderId := cAssistantsProviderNames[0];
  mText := '';
  mProbe := FServices.NewProbe(nil, nil);
  mProbe.Probe(mInput,
    procedure(const AText: string)
    begin
      mText := AText;
    end);
  Assert.AreNotEqual('', mText);
end;

procedure TAtlasAiServicesTests.ModelsWithoutListAnswerAtOnce;
var
  mInput: TAtlasAssistantsProbeInput;
  mProbe: IAtlasAiProbe;
  mText: string;
  mCount: Integer;
begin
  mInput := Default(TAtlasAssistantsProbeInput);
  mInput.ProviderId := cAssistantsProviderNames[1];
  mText := '';
  mCount := -1;
  mProbe := FServices.NewProbe(nil, nil);
  mProbe.Models(mInput,
    procedure(const AModels: TArray<string>; const AText: string)
    begin
      mCount := Length(AModels);
      mText := AText;
    end);
  Assert.AreEqual(0, mCount);
  Assert.AreNotEqual('', mText);
end;

procedure TAtlasAiServicesTests.BridgeNamesTheOwnProvider;
var
  mText: IAtlasAiText;
  mTake: TAtlasIdeAiTake;
  mPost: TAtlasIdeAiPost;
  mBridge: IAtlasIdeAiBridge;
begin
  mText := TAtlasFakeAiText.Create(False, '');
  mTake :=
    function: string
    begin
      Result := '';
    end;
  mPost :=
    procedure(const AWork: TThreadProcedure)
    begin
      AWork();
    end;
  mBridge := FServices.NewBridge(mText, mTake, nil, mPost, Default(TAtlasIdeAiBridgeTexts));
  Assert.IsTrue(TAtlasIdeAiProvider.Make(mBridge.Name, True, []).IsOwn);
  mBridge.Stop;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasAiServicesTests);

end.
