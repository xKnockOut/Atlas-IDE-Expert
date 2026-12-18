/// <summary>Zusatzquellen der Befehlspalette aus mehreren Modulen; verteilt die Eingabe nach Präfix an eine
/// Quelle.</summary>
/// <remarks>
/// Zusatzquellen der Befehlspalette aus mehreren Modulen (#2294), ohne VCL und Open Tools API. Die Palette kennt
/// nur eine Zusatzquelle; TAtlasModulePaletteSources verteilt die Eingabe:
/// - Beginnt sie mit dem Präfix einer Quelle (IAtlasPalettePrefix, etwa „?“ für die Suche nach Bedeutung oder
///   „option:“ für die Optionssuche, ohne Rücksicht auf Groß- und Kleinschreibung), bekommt nur diese Quelle die
///   Eingabe, und die Palette zeigt ihre Gruppe.
/// - Sonst gilt die erste Quelle ohne Präfix (etwa „Meine Issues“, #1270); Quellen mit Präfix fragen dann nicht.
/// Ausgeführt wird bei der Quelle, deren Gruppe gerade steht. Alle Aufrufe im Hauptthread.</remarks>
unit Atlas.IDE.Base.Commands.Adapters.PaletteSources;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Commands.Contract;

type
  TAtlasModulePaletteSources = class(TInterfacedObject, IAtlasPaletteSource)
  private
    FSources: TArray<IAtlasPaletteSource>;
    FPrefixes: TArray<string>;
    FGroups: TArray<TAtlasPaletteGroup>;
    /// <summary>Quelle der aktuellen Eingabe; -1 = keine.</summary>
    FActive: Integer;
    FShow: TProc<TAtlasPaletteGroup>;
    /// <summary>Rückruf für die Quelle AIndex: merkt ihre Gruppe und zeigt sie, wenn diese Quelle gerade aktiv
    /// ist.</summary>
    function ShowOf(AIndex: Integer): TProc<TAtlasPaletteGroup>;
    /// <summary>Zeigt die Gruppe der aktiven Quelle in der Palette; ohne aktive Quelle keine.</summary>
    procedure Refresh;
  public
    /// <summary>ASources in der Reihenfolge der Module; nil-Einträge fallen weg.</summary>
    constructor Create(const ASources: TArray<IAtlasPaletteSource>);
    /// <summary>Eine Quelle für die Palette: nil ohne Quellen, die einzige ohne Präfix unverändert, sonst die
    /// Verteilung.</summary>
    class function Combine(const ASources: TArray<IAtlasPaletteSource>): IAtlasPaletteSource; static;
    /// <summary>Index der Quelle für APattern: die mit passendem Präfix, sonst die erste ohne; -1 ohne.</summary>
    function SourceFor(const APattern: string): Integer;
    /// <inheritdoc/>
    procedure Opened(const AShow: TProc<TAtlasPaletteGroup>);
    /// <inheritdoc/>
    procedure Changed(const APattern: string);
    /// <inheritdoc/>
    procedure Execute(const AItem: TAtlasCommand; AAction: TAtlasPaletteAction);
    /// <inheritdoc/>
    procedure Closed;
  end;

implementation

function PrefixOf(const ASource: IAtlasPaletteSource): string;
var
  mPrefix: IAtlasPalettePrefix;
begin
  Result := '';
  if Supports(ASource, IAtlasPalettePrefix, mPrefix) then
  begin
    Result := mPrefix.Prefix;
  end;
end;

{ TAtlasModulePaletteSources }

constructor TAtlasModulePaletteSources.Create(const ASources: TArray<IAtlasPaletteSource>);
var
  mSource: IAtlasPaletteSource;
begin
  inherited Create;
  FActive := -1;
  for mSource in ASources do
  begin
    if mSource <> nil then
    begin
      FSources := FSources + [mSource];
      FPrefixes := FPrefixes + [PrefixOf(mSource)];
    end;
  end;
  SetLength(FGroups, Length(FSources));
end;

class function TAtlasModulePaletteSources.Combine(const ASources: TArray<IAtlasPaletteSource>): IAtlasPaletteSource;
var
  mSource: IAtlasPaletteSource;
  mCount: Integer;
begin
  Result := nil;
  mCount := 0;
  for mSource in ASources do
  begin
    if mSource <> nil then
    begin
      Inc(mCount);
      Result := mSource;
    end;
  end;
  if (mCount > 1) or ((mCount = 1) and (PrefixOf(Result) <> '')) then
  begin
    Result := TAtlasModulePaletteSources.Create(ASources);
  end;
end;

function TAtlasModulePaletteSources.SourceFor(const APattern: string): Integer;
var
  mIndex: Integer;
begin
  for mIndex := 0 to High(FSources) do
  begin
    if (FPrefixes[mIndex] <> '') and APattern.StartsWith(FPrefixes[mIndex], True) then
    begin
      Exit(mIndex);
    end;
  end;
  for mIndex := 0 to High(FSources) do
  begin
    if FPrefixes[mIndex] = '' then
    begin
      Exit(mIndex);
    end;
  end;
  Result := -1;
end;

function TAtlasModulePaletteSources.ShowOf(AIndex: Integer): TProc<TAtlasPaletteGroup>;
begin
  Result :=
    procedure(AGroup: TAtlasPaletteGroup)
    begin
      FGroups[AIndex] := AGroup;
      if AIndex = FActive then
      begin
        Refresh;
      end;
    end;
end;

procedure TAtlasModulePaletteSources.Refresh;
begin
  if not Assigned(FShow) then
  begin
    Exit;
  end;
  if FActive < 0 then
  begin
    FShow(TAtlasPaletteGroup.None);
  end
  else
  begin
    FShow(FGroups[FActive]);
  end;
end;

procedure TAtlasModulePaletteSources.Opened(const AShow: TProc<TAtlasPaletteGroup>);
var
  mIndex: Integer;
begin
  FShow := AShow;
  FActive := SourceFor('');
  for mIndex := 0 to High(FSources) do
  begin
    FSources[mIndex].Opened(ShowOf(mIndex));
  end;
end;

procedure TAtlasModulePaletteSources.Changed(const APattern: string);
begin
  FActive := SourceFor(APattern);
  if FActive >= 0 then
  begin
    FSources[FActive].Changed(APattern);
  end;
  Refresh;
end;

procedure TAtlasModulePaletteSources.Execute(const AItem: TAtlasCommand; AAction: TAtlasPaletteAction);
begin
  if FActive >= 0 then
  begin
    FSources[FActive].Execute(AItem, AAction);
  end;
end;

procedure TAtlasModulePaletteSources.Closed;
var
  mSource: IAtlasPaletteSource;
begin
  FShow := nil;
  for mSource in FSources do
  begin
    mSource.Closed;
  end;
  FSources := nil;
  FGroups := nil;
  FPrefixes := nil;
  FActive := -1;
end;

end.
