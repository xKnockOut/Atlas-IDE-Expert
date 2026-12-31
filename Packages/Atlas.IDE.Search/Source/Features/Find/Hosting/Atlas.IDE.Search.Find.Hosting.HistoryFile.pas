/// <summary>Verläufe der Atlas-Suche in einer Datei über Neustarts.</summary>
/// <remarks>
/// Such-, Ersetzen- und Dateimasken-Verlauf der Atlas-Suche (#893, #2287) in
/// %APPDATA%\Atlas\search-history.json über Neustarts (TAtlasDataFile). Ist die Datei nicht
/// lesbar, beginnt der Verlauf leer und die Datei wird nicht überschrieben.</remarks>
unit Atlas.IDE.Search.Find.Hosting.HistoryFile;

interface

uses
  Atlas.IDE.Search.Find.Hosting.History;

type
  TAtlasIdeSearchHistories = class
  private
    FSearch: TAtlasSearchHistory;
    FReplace: TAtlasSearchHistory;
    FMasks: TAtlasSearchHistory;
    // Datei nicht lesbar: nicht überschreiben.
    FKept: Boolean;
  public
    /// <summary>Legt Such-, Ersetzen- und Maskenverlauf mit höchstens ACapacity Einträgen an.</summary>
    constructor Create(ACapacity: Integer);
    destructor Destroy; override;
    /// <summary>Lädt die Verläufe aus der Datei; ist sie gesperrt, beginnen sie leer und die Datei bleibt.</summary>
    procedure Load;
    /// <summary>Schreibt die Verläufe in die Datei, außer sie war beim Laden gesperrt.</summary>
    procedure Save;
    /// <summary>Verlauf kürzen; 0 = aus.</summary>
    procedure SetCapacity(ACapacity: Integer);
    /// <summary>Verlauf des Suchfelds.</summary>
    property Search: TAtlasSearchHistory read FSearch;
    /// <summary>Verlauf des Ersetzen-Felds.</summary>
    property Replace: TAtlasSearchHistory read FReplace;
    /// <summary>Dateimasken der Suche über Dateien (#2287).</summary>
    property Masks: TAtlasSearchHistory read FMasks;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Atlas.Plugin.Files.DataFile,
  Atlas.Text.AppData;

const
  cHistoryKind = 'Suchverlauf';

function HistoryFile: string;
begin
  Result := TPath.Combine(TPath.Combine(TAppData.Roaming, 'Atlas'), 'search-history.json');
end;

{ TAtlasIdeSearchHistories }

constructor TAtlasIdeSearchHistories.Create(ACapacity: Integer);
begin
  inherited Create;
  FSearch := TAtlasSearchHistory.Create(ACapacity);
  FReplace := TAtlasSearchHistory.Create(ACapacity);
  FMasks := TAtlasSearchHistory.Create(ACapacity);
end;

destructor TAtlasIdeSearchHistories.Destroy;
begin
  FreeAndNil(FSearch);
  FreeAndNil(FReplace);
  FreeAndNil(FMasks);
  inherited Destroy;
end;

procedure TAtlasIdeSearchHistories.Load;
var
  mSearch, mReplace, mMasks: TAtlasSearchHistory;
begin
  mSearch := FSearch;
  mReplace := FReplace;
  mMasks := FMasks;
  // Gesperrt: leer beginnen und die Datei nicht überschreiben; TAtlasDataFile protokolliert das ohne Pfad.
  FKept := not TAtlasDataFile.Writable(TAtlasDataFile.Load(HistoryFile, cHistoryKind,
    function(const AText: string): Boolean
    begin
      Result := TAtlasSearchHistories.FromText(AText, mSearch, mReplace, mMasks);
    end));
  if FKept then
  begin
    FSearch.Clear;
    FReplace.Clear;
    FMasks.Clear;
  end;
end;

procedure TAtlasIdeSearchHistories.Save;
begin
  if FKept then
  begin
    Exit;
  end;
  try
    TAtlasDataFile.Write(HistoryFile, TAtlasSearchHistories.ToText(FSearch, FReplace, FMasks));
  except
    on E: Exception do
      TAtlasDataFile.ReportNotWritten(cHistoryKind, E);
  end;
end;

procedure TAtlasIdeSearchHistories.SetCapacity(ACapacity: Integer);
begin
  FSearch.Capacity := ACapacity;
  FReplace.Capacity := ACapacity;
  FMasks.Capacity := ACapacity;
end;

end.
