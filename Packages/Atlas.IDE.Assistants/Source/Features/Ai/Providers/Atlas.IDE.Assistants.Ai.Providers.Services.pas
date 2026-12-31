/// <summary>Dienste des Features Ai, einmal je Anmeldung des Moduls.</summary>
/// <remarks>Erfüllt IAtlasAiServices mit den Units aus Atlas.IDE.Assistants.Ai.Internals. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Assistants.Ai.Providers.Services;

interface

uses
  Atlas.IDE.Base.Foundation.AiText,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Assistants.Ai.Contract,
  Atlas.IDE.Assistants.Ai.Contract.IdeAi,
  Atlas.IDE.Assistants.Ai.Contract.Services,
  Atlas.IDE.Assistants.Ai.Contract.Settings;

type
  /// <summary>Einstellungen, Tageszähler, Probe und Brücke.</summary>
  TAtlasAiServices = class(TInterfacedObject, IAtlasAiServices)
  public
    /// <inheritdoc/>
    function Settings: TAtlasAiValues;
    /// <inheritdoc/>
    procedure OwnSettings(const AScope: IAtlasModuleScope);
    /// <inheritdoc/>
    function TakeRequest(ALimit: Integer): Boolean;
    /// <inheritdoc/>
    function RequestsToday: Integer;
    /// <inheritdoc/>
    function NewProbe(const AHttp: IAtlasAiHttp; const AKeys: TAtlasAiKeyReader): IAtlasAiProbe;
    /// <inheritdoc/>
    function NewBridge(const AText: IAtlasAiText; const ATake: TAtlasIdeAiTake; const AModels: TAtlasIdeAiModelLister;
      const APost: TAtlasIdeAiPost; const ATexts: TAtlasIdeAiBridgeTexts): IAtlasIdeAiBridge;
  end;

implementation

uses
  Atlas.IDE.Assistants.Ai.Internals.DailyCount,
  Atlas.IDE.Assistants.Ai.Internals.IdeBridge,
  Atlas.IDE.Assistants.Ai.Internals.Probe,
  Atlas.IDE.Assistants.Ai.Internals.Settings;

{ TAtlasAiServices }

function TAtlasAiServices.Settings: TAtlasAiValues;
begin
  Result := TAtlasAiSettings.Current;
end;

procedure TAtlasAiServices.OwnSettings(const AScope: IAtlasModuleScope);
begin
  AScope.Own(TAtlasAiSettings.AddRule);
end;

function TAtlasAiServices.TakeRequest(ALimit: Integer): Boolean;
begin
  Result := TAtlasIdeAiDailyCount.TryTake(ALimit);
end;

function TAtlasAiServices.RequestsToday: Integer;
begin
  Result := TAtlasIdeAiDailyCount.Today;
end;

function TAtlasAiServices.NewProbe(const AHttp: IAtlasAiHttp; const AKeys: TAtlasAiKeyReader): IAtlasAiProbe;
begin
  Result := TAtlasIdeAiProbe.Create(AHttp, AKeys);
end;

function TAtlasAiServices.NewBridge(const AText: IAtlasAiText; const ATake: TAtlasIdeAiTake;
  const AModels: TAtlasIdeAiModelLister; const APost: TAtlasIdeAiPost;
  const ATexts: TAtlasIdeAiBridgeTexts): IAtlasIdeAiBridge;
begin
  Result := TAtlasIdeAiBridge.Create(AText, ATake, AModels, APost, ATexts, nil);
end;

end.
