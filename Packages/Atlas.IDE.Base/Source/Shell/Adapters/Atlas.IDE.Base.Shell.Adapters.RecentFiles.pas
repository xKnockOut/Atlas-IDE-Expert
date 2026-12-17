/// <summary>Zuletzt geöffnete Dateien aus dem Verlauf von „Schnell öffnen“.</summary>
/// <remarks>
/// IAtlasRecentFiles (#2288) über den Verlauf von „Schnell öffnen“ (TAtlasIdeQuickOpen): So liest „Units suchen“
/// zuletzt geöffnete Dateien und entfernt Einträge, ohne Atlas.IDE.Base.Commands.Hosting.QuickOpen einzubinden.
/// Erzeugt nur die Kompositionswurzel (Atlas.IDE.Base.Shell.Composition.BaseContracts).</remarks>
unit Atlas.IDE.Base.Shell.Adapters.RecentFiles;

interface

uses
  Atlas.IDE.Base.Foundation.RecentFiles;

type
  TAtlasIdeRecentFiles = class(TInterfacedObject, IAtlasRecentFiles)
  public
    /// <inheritdoc/>
    function Entries(AMax: Integer): TArray<TAtlasRecentFile>;
    /// <inheritdoc/>
    procedure Remove(const AFileName: string);
  end;

implementation

uses
  Atlas.Plugin.Commands.Palette,
  Atlas.IDE.Base.Commands.Hosting.QuickOpen;

{ TAtlasIdeRecentFiles }

function TAtlasIdeRecentFiles.Entries(AMax: Integer): TArray<TAtlasRecentFile>;
var
  mItems: TArray<TAtlasHistoryItem>;
  mIndex: Integer;
begin
  Result := nil;
  mItems := TAtlasIdeQuickOpen.RecentFiles(AMax);
  SetLength(Result, Length(mItems));
  for mIndex := 0 to High(mItems) do
  begin
    Result[mIndex].FileName := mItems[mIndex].Id;
    Result[mIndex].Opened := mItems[mIndex].Time;
  end;
end;

procedure TAtlasIdeRecentFiles.Remove(const AFileName: string);
begin
  TAtlasIdeQuickOpen.ForgetRecent(AFileName);
end;

end.
