/// <summary>Zuletzt geöffnete Dateien aus dem Verlauf von „Schnell öffnen“.</summary>
/// <remarks>
/// IAtlasRecentFiles (#2288) über den Verlauf von „Schnell öffnen“: So liest „Units suchen“ zuletzt geöffnete
/// Dateien und entfernt Einträge. Den Verlauf führt das Hosting der Befehle; die Shell reicht seine Aufrufe herein.
/// Erzeugt nur die Kompositionswurzel (Atlas.IDE.Base.Shell.Composition.NavigationContracts).</remarks>
unit Atlas.IDE.Base.Adapters.RecentFiles;

interface

uses
  Atlas.Plugin.Commands.Palette,
  Atlas.IDE.Base.Foundation.RecentFiles;

type
  /// <summary>Die letzten AMax Dateien des Verlaufs.</summary>
  TAtlasRecentItemsFunc = reference to function(AMax: Integer): TArray<TAtlasHistoryItem>;
  /// <summary>Datei AFileName aus dem Verlauf nehmen.</summary>
  TAtlasForgetRecentProc = reference to procedure(const AFileName: string);

  TAtlasIdeRecentFiles = class(TInterfacedObject, IAtlasRecentFiles)
  private
    FItems: TAtlasRecentItemsFunc;
    FForget: TAtlasForgetRecentProc;
  public
    /// <summary>Verlauf aus AItems; AForget entfernt einen Eintrag.</summary>
    constructor Create(const AItems: TAtlasRecentItemsFunc; const AForget: TAtlasForgetRecentProc);
    /// <inheritdoc/>
    function Entries(AMax: Integer): TArray<TAtlasRecentFile>;
    /// <inheritdoc/>
    procedure Remove(const AFileName: string);
  end;

implementation

{ TAtlasIdeRecentFiles }

constructor TAtlasIdeRecentFiles.Create(const AItems: TAtlasRecentItemsFunc; const AForget: TAtlasForgetRecentProc);
begin
  inherited Create;
  FItems := AItems;
  FForget := AForget;
end;

function TAtlasIdeRecentFiles.Entries(AMax: Integer): TArray<TAtlasRecentFile>;
var
  mItems: TArray<TAtlasHistoryItem>;
  mIndex: Integer;
begin
  Result := nil;
  mItems := FItems(AMax);
  SetLength(Result, Length(mItems));
  for mIndex := 0 to High(mItems) do
  begin
    Result[mIndex].FileName := mItems[mIndex].Id;
    Result[mIndex].Opened := mItems[mIndex].Time;
  end;
end;

procedure TAtlasIdeRecentFiles.Remove(const AFileName: string);
begin
  FForget(AFileName);
end;

end.
