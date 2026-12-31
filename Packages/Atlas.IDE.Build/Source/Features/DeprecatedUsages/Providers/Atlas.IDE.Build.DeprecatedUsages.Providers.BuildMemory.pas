/// <summary>Gedächtnis der Builds für das Fenster „Veraltete Aufrufe“: Meldungen zu veralteten Symbolen je
/// Projekt.</summary>
/// <remarks>
/// Fenster „Veraltete Aufrufe“ (#568): TAtlasDeprecatedBuildMemory merkt je Projektdatei die Meldungen des letzten
/// Builds, die nach IAtlasDeprecatedLogic.IsDeprecatedCode zu veralteten Symbolen gehören. Nur im Hauptthread.
/// </remarks>
unit Atlas.IDE.Build.DeprecatedUsages.Providers.BuildMemory;

interface

uses
  System.Generics.Collections,
  Atlas.Plugin.Build.Contract,
  Atlas.IDE.Build.DeprecatedUsages.Contract;

type
  TAtlasDeprecatedBuildMemory = class(TInterfacedObject, IAtlasDeprecatedBuildMemory)
  private
    FLogic: IAtlasDeprecatedLogic;
    /// <summary>Meldungen je Projektdatei; Schlüssel nach TPathKeys.KeyOf.</summary>
    FBuilds: TDictionary<string, TArray<TAtlasCompilerMessage>>;
  public
    /// <summary>Leeres Gedächtnis; ALogic entscheidet, welche Meldungen zählen.</summary>
    constructor Create(const ALogic: IAtlasDeprecatedLogic);
    destructor Destroy; override;
    /// <inheritdoc/>
    procedure Remember(const AMessages: TArray<TAtlasCompilerMessage>; const AProject: TAtlasCompileProject);
    /// <inheritdoc/>
    function MessagesOf(const AProjectFile: string): TArray<TAtlasCompilerMessage>;
  end;

implementation

uses
  Atlas.Text.PathKeys;

{ TAtlasDeprecatedBuildMemory }

constructor TAtlasDeprecatedBuildMemory.Create(const ALogic: IAtlasDeprecatedLogic);
begin
  inherited Create;
  FLogic := ALogic;
  FBuilds := TDictionary<string, TArray<TAtlasCompilerMessage>>.Create;
end;

destructor TAtlasDeprecatedBuildMemory.Destroy;
begin
  FBuilds.Free;
  inherited Destroy;
end;

procedure TAtlasDeprecatedBuildMemory.Remember(const AMessages: TArray<TAtlasCompilerMessage>;
  const AProject: TAtlasCompileProject);
var
  mKept: TArray<TAtlasCompilerMessage>;
  mItem: TAtlasCompilerMessage;
begin
  if AProject.Background then
  begin
    Exit;
  end;
  mKept := nil;
  for mItem in AMessages do
  begin
    if FLogic.IsDeprecatedCode(mItem.Code) then
    begin
      mKept := mKept + [mItem];
    end;
  end;
  FBuilds.AddOrSetValue(TPathKeys.KeyOf(AProject.FileName), mKept);
end;

function TAtlasDeprecatedBuildMemory.MessagesOf(const AProjectFile: string): TArray<TAtlasCompilerMessage>;
begin
  if not FBuilds.TryGetValue(TPathKeys.KeyOf(AProjectFile), Result) then
  begin
    Result := nil;
  end;
end;

end.
