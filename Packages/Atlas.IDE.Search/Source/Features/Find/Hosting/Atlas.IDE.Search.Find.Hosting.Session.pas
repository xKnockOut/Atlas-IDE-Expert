/// <summary>Geteilter Zustand der Atlas-Suche im Editor: letzte Suche, Leiste, Verlauf und Suche über
/// Dateien.</summary>
/// <remarks>
/// Zustand der Atlas-Suche im Editor (#877, #878, #893), geteilt von Leiste, Zeichner, Zähler, Suche über Dateien,
/// Schritten und Ersetzen: letzte Suche, offene Leiste, Stand beim Öffnen, Verlauf und die Suche über Dateien.
/// TAtlasIdeSearch (Commands) legt ihn an, reicht ihn den Teilen im Konstruktor und gibt ihn zuletzt frei. Nur im
/// Hauptthread.</remarks>
unit Atlas.IDE.Search.Find.Hosting.Session;

interface

uses
  System.SysUtils,
  Atlas.IDE.Search.Find.Hosting.Bar,
  Atlas.IDE.Search.Find.Hosting.Texts,
  Atlas.IDE.Search.Find.Hosting.HistoryFile,
  Atlas.IDE.Search.Find.Contract;

type
  /// <summary>Suche über Dateien (#893): Ergebnisse, Schlüssel der Suche, Stand und was danach kommt. Gehört der
  /// Sitzung.</summary>
  TAtlasIdeSearchFilesState = class
  private
    FList: IAtlasReplaceList;
    FKey: string;
    FDone: Boolean;
    FListed: Boolean;
    FAfter: TProc;
  public
    /// <summary>Ergebnisse; nil ohne Suche.</summary>
    property List: IAtlasReplaceList read FList write FList;
    /// <summary>Schlüssel der Suche (TAtlasIdeSearchSession.FilesKey); '' ohne.</summary>
    property Key: string read FKey write FKey;
    /// <summary>Ist die Suche fertig?</summary>
    property Done: Boolean read FDone write FDone;
    /// <summary>Stehen die Treffer im Reiter „Atlas-Suche“?</summary>
    property Listed: Boolean read FListed write FListed;
    /// <summary>Was nach der Suche kommt; nil ohne.</summary>
    property After: TProc read FAfter write FAfter;
  end;

  /// <summary>Zustand der laufenden Suche; gehört TAtlasIdeSearch.</summary>
  TAtlasIdeSearchSession = class
  private
    FLast: TAtlasSearchQuery;
    FVersion: Integer;
    FBar: TAtlasSearchBar;
    FOrigin: TAtlasSearchPos;
    FSelection: TAtlasSearchArea;
    FFileName: string;
    FHighlight: Boolean;
    FListedKey: string;
    FHistoryCounter: string;
    FHistories: TAtlasIdeSearchHistories;
    FFiles: TAtlasIdeSearchFilesState;
  public
    /// <summary>Leere Suche mit den Verläufen AHistories (nil = keine); gibt sie mit frei.</summary>
    constructor Create(AHistories: TAtlasIdeSearchHistories);
    /// <summary>Gibt die Verläufe und den Stand der Suche über Dateien frei.</summary>
    destructor Destroy; override;
    /// <summary>Schreibt AText in die Meldungsansicht (TAtlasFindServices.Message).</summary>
    class procedure Say(const AText: string); static;
    /// <summary>Meldung in der Leiste bis zur nächsten Suche.</summary>
    procedure Notice(const AText: string);
    /// <summary>Hinweis in der offenen Leiste (Notice), sonst in den Meldungen (Say).</summary>
    procedure Tell(const AText: string);
    /// <summary>Neue Suche für den Zeichner; der oberste Editor zeichnet neu.</summary>
    procedure Repaint;
    /// <summary>Ist eine Leiste offen und sichtbar?</summary>
    function BarOpen: Boolean;
    /// <summary>Text im Ersetzen-Feld der aktuellen Leiste; leer ohne Leiste.</summary>
    function ReplaceText: string;
    /// <summary>Speichert die Verläufe, falls es sie gibt.</summary>
    procedure SaveHistories;
    /// <summary>Schlüssel der Suche AQuery über Dateien.</summary>
    class function FilesKey(const AQuery: TAtlasSearchQuery): string; static;
    /// <summary>Gehört die Suche über Dateien (laufend oder fertig) zur letzten Suche?</summary>
    function FilesCurrent: Boolean;
    /// <summary>„1 Datei“, „3 Dateien“.</summary>
    class function Plural(ACount: Integer; AOne, AMany: TAtlasFindTextId): string; static;
    /// <summary>Zusatz „Bezeichner“ für Titel, wenn die letzte Suche nur Bezeichner findet.</summary>
    function IdentifierMode: string;
    /// <summary>Zusatz „Bezeichner“ für Titel einer Suche mit AQuery.</summary>
    class function IdentifierModeOf(const AQuery: TAtlasSearchQuery): string; static;
    /// <summary>„n Treffer in m Dateien“ der Suche über Dateien im Format AId.</summary>
    function FilesCounter(AId: TAtlasFindTextId): string;
    /// <summary>Abfrage einer festgehaltenen Liste (#2292) für den Editor mit AFileName: Eine Auswahl gilt nur in
    /// ihrer Datei, sonst die ganze Unit.</summary>
    class function PresetFor(const APreset: TAtlasSearchQuery; const AFileName: string): TAtlasSearchQuery; static;
    /// <summary>Die Auswahl der letzten Suche gilt nur in ihrer Datei; im Editor mit AFileName sonst die ganze Unit.
    /// </summary>
    procedure LimitSelectionTo(const AFileName: string);
    /// <summary>Letzte Suche.</summary>
    property Last: TAtlasSearchQuery read FLast write FLast;
    /// <summary>Steigt bei jeder neuen Suche; Teil des Schlüssels des Zeichners.</summary>
    property Version: Integer read FVersion;
    /// <summary>Leiste der laufenden Suche; nil ohne.</summary>
    property Bar: TAtlasSearchBar read FBar write FBar;
    /// <summary>Ursprung der Suche: Cursor bzw. Anfang der Markierung beim Öffnen der Leiste.</summary>
    property Origin: TAtlasSearchPos read FOrigin write FOrigin;
    /// <summary>Markierung beim Öffnen der Leiste.</summary>
    property Selection: TAtlasSearchArea read FSelection write FSelection;
    /// <summary>Datei des Editors beim Öffnen der Leiste.</summary>
    property FileName: string read FFileName write FFileName;
    /// <summary>Werden die Treffer im Editor hervorgehoben?</summary>
    property Highlight: Boolean read FHighlight write FHighlight;
    /// <summary>Schlüssel der zuletzt im Reiter „Atlas-Suche“ gelisteten Suche in einer Datei.</summary>
    property ListedKey: string read FListedKey write FListedKey;
    /// <summary>Zähler der Suche im Verlauf (#2289) zur letzten Suche; '' ohne begonnene Suche. Setzt
    /// TAtlasIdeSearchVcsHistory.</summary>
    property HistoryCounter: string read FHistoryCounter write FHistoryCounter;
    /// <summary>Such-, Ersetzen- und Maskenverlauf; nil ohne.</summary>
    property Histories: TAtlasIdeSearchHistories read FHistories;
    /// <summary>Stand der Suche über Dateien; nie nil.</summary>
    property Files: TAtlasIdeSearchFilesState read FFiles;
  end;

implementation

uses
  ToolsAPI,
  Atlas.Text.PathKeys,
  Atlas.IDE.Search.Find.Hosting.Editor,
  Atlas.IDE.Search.Find.Hosting.Services;

{ TAtlasIdeSearchSession }

constructor TAtlasIdeSearchSession.Create(AHistories: TAtlasIdeSearchHistories);
begin
  inherited Create;
  FHistories := AHistories;
  FFiles := TAtlasIdeSearchFilesState.Create;
end;

destructor TAtlasIdeSearchSession.Destroy;
begin
  FreeAndNil(FFiles);
  FreeAndNil(FHistories);
  inherited Destroy;
end;

class procedure TAtlasIdeSearchSession.Say(const AText: string);
var
  mWriter: TProc<string>;
begin
  mWriter := FindMessageWriter();
  if Assigned(mWriter) then
  begin
    mWriter(AText);
  end;
end;

procedure TAtlasIdeSearchSession.Notice(const AText: string);
begin
  if Bar <> nil then
  begin
    Bar.SetNotice(AText);
  end;
end;

procedure TAtlasIdeSearchSession.Tell(const AText: string);
begin
  if BarOpen then
  begin
    Notice(AText);
  end
  else
  begin
    Say(AText);
  end;
end;

procedure TAtlasIdeSearchSession.Repaint;
var
  mView: IOTAEditView;
begin
  Inc(FVersion);
  if TAtlasIdeSearchEditor.TopView(mView) then
  begin
    mView.Paint;
  end;
end;

function TAtlasIdeSearchSession.BarOpen: Boolean;
begin
  Result := (Bar <> nil) and Bar.Visible;
end;

function TAtlasIdeSearchSession.ReplaceText: string;
begin
  Result := '';
  if Bar <> nil then
  begin
    Result := Bar.ReplaceText;
  end;
end;

procedure TAtlasIdeSearchSession.SaveHistories;
begin
  if Histories <> nil then
  begin
    Histories.Save;
  end;
end;

class function TAtlasIdeSearchSession.FilesKey(const AQuery: TAtlasSearchQuery): string;
begin
  Result := AQuery.FilesKey;
end;

function TAtlasIdeSearchSession.FilesCurrent: Boolean;
begin
  Result := (Files.List <> nil) and FindLogic.SpansFiles(Last.Scope) and (Files.Key = FilesKey(Last));
end;

class function TAtlasIdeSearchSession.Plural(ACount: Integer; AOne, AMany: TAtlasFindTextId): string;
begin
  if ACount = 1 then
  begin
    Result := TAtlasFindStrings.Text(AOne);
  end
  else
  begin
    Result := TAtlasFindStrings.Text(AMany);
  end;
end;

function TAtlasIdeSearchSession.IdentifierMode: string;
begin
  Result := IdentifierModeOf(Last);
end;

class function TAtlasIdeSearchSession.IdentifierModeOf(const AQuery: TAtlasSearchQuery): string;
begin
  Result := '';
  if AQuery.Options.Value then
  begin
    // Wert (#2607): „(Wert 15790320 ($F0F0F0))“, damit man sieht, wie die Eingabe gelesen wurde.
    if FindValues <> nil then
    begin
      Result := TAtlasFindStrings.Fmt(TAtlasFindTextId.SearchListValue, [FindValues.Display(AQuery.Text)]);
    end;
  end
  else if AQuery.Options.Identifier then
  begin
    Result := TAtlasFindStrings.Text(TAtlasFindTextId.SearchListIdentifier);
  end;
end;

function TAtlasIdeSearchSession.FilesCounter(AId: TAtlasFindTextId): string;
var
  mFiles: Integer;
begin
  mFiles := Length(Files.List.Results);
  Result := TAtlasFindStrings.Fmt(AId, [Files.List.HitCount, mFiles,
    Plural(mFiles, TAtlasFindTextId.SearchFileOne, TAtlasFindTextId.SearchFileMany)]);
end;

class function TAtlasIdeSearchSession.PresetFor(const APreset: TAtlasSearchQuery;
  const AFileName: string): TAtlasSearchQuery;
begin
  Result := APreset;
  if (Result.Scope = TAtlasSearchScope.Selection) and not TPathKeys.Same(Result.FileName, AFileName) then
  begin
    Result.Scope := TAtlasSearchScope.UnitFile;
  end;
  Result.FileName := AFileName;
end;

procedure TAtlasIdeSearchSession.LimitSelectionTo(const AFileName: string);
begin
  if (FLast.Scope = TAtlasSearchScope.Selection) and not TPathKeys.Same(FLast.FileName, AFileName) then
  begin
    FLast.Scope := TAtlasSearchScope.UnitFile;
  end;
end;

end.
