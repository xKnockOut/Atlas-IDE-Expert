/// <summary>Compilermeldungen des letzten Builds je Projekt, gemerkt von Base.</summary>
/// <remarks>
/// Compilermeldungen des letzten Builds je Projekt (#530, #1455): Base merkt sie sich nach jedem Build des Benutzers
/// mit lesbaren Meldungen, auch ohne das Modul Build-Pipeline, und stellt sie als IAtlasLastBuildMessages über die
/// Registry bereit. Nur im Hauptthread.
/// </remarks>
unit Atlas.IDE.Base.Core.Compile.LastMessages;

interface

uses
  System.Generics.Collections,
  Atlas.Plugin.Build.Contract,
  Atlas.Plugin.Registration.Contract,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Base.Foundation.BuildMessages;

type
  /// <summary>Speicher der Compilermeldungen; Base erzeugt genau einen.</summary>
  TAtlasIdeLastBuildMessages = class(TInterfacedObject, IAtlasLastBuildMessages)
  private
    /// <summary>Meldungen des letzten Builds je Projekt (Schlüssel aus TPathKeys).</summary>
    FLast: TDictionary<string, TArray<TAtlasCompilerMessage>>;
  public
    /// <summary>Ohne gemerkte Meldungen.</summary>
    constructor Create;
    /// <summary>Verwirft die gemerkten Meldungen.</summary>
    destructor Destroy; override;
    /// <summary>Stellt den Speicher als IAtlasLastBuildMessages über ARegistry bereit; die Anmeldung hält ihn bis zu
    /// ihrem Widerruf.</summary>
    function ProvideIn(const ARegistry: IAtlasModuleRegistry): IAtlasRegistration;
    /// <summary>Meldungen des letzten Builds von AProject merken; ersetzt die des vorigen.</summary>
    procedure Remember(const AProject: string; const AMessages: TArray<TAtlasCompilerMessage>);
    /// <summary>Siehe IAtlasLastBuildMessages.</summary>
    function Baselinable(const AProject: string): TArray<TAtlasCompilerMessage>;
  end;

implementation

uses
  Atlas.Text.PathKeys,
  Atlas.Plugin.Build.Verdict;

{ TAtlasIdeLastBuildMessages }

constructor TAtlasIdeLastBuildMessages.Create;
begin
  inherited Create;
  FLast := TDictionary<string, TArray<TAtlasCompilerMessage>>.Create;
end;

destructor TAtlasIdeLastBuildMessages.Destroy;
begin
  FLast.Free;
  inherited;
end;

function TAtlasIdeLastBuildMessages.ProvideIn(const ARegistry: IAtlasModuleRegistry): IAtlasRegistration;
begin
  Result := ARegistry.Provide(IAtlasLastBuildMessages, Self as IAtlasLastBuildMessages);
end;

procedure TAtlasIdeLastBuildMessages.Remember(const AProject: string; const AMessages: TArray<TAtlasCompilerMessage>);
begin
  FLast.AddOrSetValue(TPathKeys.KeyOf(AProject), AMessages);
end;

function TAtlasIdeLastBuildMessages.Baselinable(const AProject: string): TArray<TAtlasCompilerMessage>;
var
  mMessages: TArray<TAtlasCompilerMessage>;
  mMessage: TAtlasCompilerMessage;
begin
  Result := nil;
  if not FLast.TryGetValue(TPathKeys.KeyOf(AProject), mMessages) then
  begin
    Exit;
  end;
  for mMessage in mMessages do
  begin
    if TAtlasBuildVerdicts.Baselinable(mMessage) then
    begin
      Result := Result + [mMessage];
    end;
  end;
end;

end.
