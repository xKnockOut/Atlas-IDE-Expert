/// <summary>Zustand des Reiters „Stabilität“ im Diagnosefenster (#4016), ohne VCL: Filter, Balken, Tabellen und
/// gewählter Tag.</summary>
/// <remarks>
/// Hält den gelesenen Stand des Stabilitätsbuchs und leitet daraus ab, was der Reiter zeigt: Ereignisse nach Zeitraum,
/// Version und Art, Tage, Kennzahlen je Version und die Ereignisse des gewählten Tages. Zeitraum heißt volle Tage in
/// Ortszeit bis einschließlich heute, damit Balken, Tabelle und Statuszeile dieselben Ereignisse zählen.</remarks>
unit Atlas.Plugin.Diagnostics.StabilityModel;

interface

uses
  Atlas.Plugin.Diagnostics.StabilityView,
  Atlas.Plugin.Style.Signal,
  Atlas.Text.Stability.Contract;

type
{$SCOPEDENUMS ON}
  /// <summary>Loading = noch kein Stand; Empty = Buch ohne Ereignisse; Filled = mit Ereignissen, auch wenn der Filter
  /// keines durchlässt.</summary>
  TAtlasStabilityState = (Loading, Empty, Filled);
{$SCOPEDENUMS OFF}

  /// <summary>Meldungszeile des Reiters.</summary>
  TAtlasStabilityNote = record
    /// <summary>'' = keine Meldung.</summary>
    Text: string;
    /// <summary>Gewicht der Meldung; bestimmt die Farbe.</summary>
    Kind: TAtlasSignalKind;
  end;

  /// <summary>Stand des Reiters ohne Steuerelemente.</summary>
  TAtlasStabilityModel = class
  private
    FContent: TAtlasStabilityContent;
    FFilter: TStabilityFilter;
    FState: TAtlasStabilityState;
    FShown: TArray<TStabilityEvent>;
    FDays: TArray<TStabilityDay>;
    FVersions: TArray<TStabilityVersion>;
    FVersionNames: TArray<string>;
    FDayEvents: TArray<TStabilityEvent>;
    FDayIndex: Integer;
    /// <summary>Wendet den Filter an und behält den gewählten Tag, wenn er im Zeitraum liegt.</summary>
    procedure Rebuild;
    /// <summary>Index des Tages ADay in den Tagen; -1 außerhalb des Zeitraums.</summary>
    function IndexOfDay(ADay: TDateTime): Integer;
    /// <summary>Letzter Tag mit Ereignissen, ohne einen der letzte.</summary>
    function LastBusyDay: Integer;
  public
    /// <summary>Leerer Stand im Zustand Loading mit dem Filter der Vorgabe.</summary>
    constructor Create;
    /// <summary>Neuer Stand; der Filter bleibt, außer die gewählte Version kommt nicht mehr vor. War das Buch nicht
    /// zu lesen oder nicht zu leeren, bleiben die gezeigten Ereignisse stehen und nur der Grund kommt dazu.</summary>
    procedure Load(const AContent: TAtlasStabilityContent);
    /// <summary>Zeigt die letzten ADays Tage.</summary>
    procedure SetPeriod(ADays: Integer);
    /// <summary>Zeigt nur AVersion; '' = alle.</summary>
    procedure SetVersion(const AVersion: string);
    /// <summary>Zeigt nur AKinds; leer = alle.</summary>
    procedure SetKinds(AKinds: TStabilityKinds);
    /// <summary>Wählt den Tag AIndex aus Days; ungültig ändert nichts.</summary>
    procedure SelectDay(AIndex: Integer);
    /// <summary>Gewählter Tag in Ortszeit; 0 ohne Tage.</summary>
    function SelectedDay: TDateTime;
    /// <summary>Kennzahlen der gezeigten Ereignisse als Markdown, Tage wie im Reiter in Ortszeit, darunter der
    /// Filter (Bericht kopieren).</summary>
    function Report: string;
    /// <summary>Text anstelle von Balken und Tabellen, solange es keine Ereignisse zu zeigen gibt. '' mit Ereignissen
    /// und nach einem Lesefehler: Den Grund nennt dann die Meldungszeile.</summary>
    function EmptyText: string;
    /// <summary>Meldungszeile: der Hinweis ANotice zur letzten Aktion, sonst was beim Lesen nicht ging, sonst dass die
    /// Aufzeichnung aus ist (not ARecording).</summary>
    function Note(const ANotice: string; ARecording: Boolean): TAtlasStabilityNote;
    /// <summary>Was der Reiter gerade zeigen kann.</summary>
    property State: TAtlasStabilityState read FState;
    /// <summary>Zuletzt gelesener Stand.</summary>
    property Content: TAtlasStabilityContent read FContent;
    /// <summary>Eingestellter Filter: Zeitraum, Version und Arten.</summary>
    property Filter: TStabilityFilter read FFilter;
    /// <summary>Ereignisse, die der Filter durchlässt.</summary>
    property Shown: TArray<TStabilityEvent> read FShown;
    /// <summary>Alle Tage des Zeitraums, ältester zuerst.</summary>
    property Days: TArray<TStabilityDay> read FDays;
    /// <summary>Kennzahlen je Version, älteste zuerst.</summary>
    property Versions: TArray<TStabilityVersion> read FVersions;
    /// <summary>Alle Versionen des Buchs für den Filter, neueste zuerst.</summary>
    property VersionNames: TArray<string> read FVersionNames;
    /// <summary>Index des gewählten Tages in Days; -1 ohne Tage.</summary>
    property DayIndex: Integer read FDayIndex;
    /// <summary>Ereignisse des gewählten Tages, neuestes zuerst.</summary>
    property DayEvents: TArray<TStabilityEvent> read FDayEvents;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  Atlas.Plugin.Diagnostics.Strings,
  Atlas.Plugin.Localization.Strings,
  Atlas.Text.Stability.Render,
  Atlas.Text.Stability.Summary;

{ TAtlasStabilityModel }

constructor TAtlasStabilityModel.Create;
begin
  inherited Create;
  FFilter.Days := TAtlasStabilityView.cPeriods[TAtlasStabilityView.cDefaultPeriod];
  FDayIndex := -1;
end;

procedure TAtlasStabilityModel.Rebuild;
var
  mToday, mSelected: TDateTime;
begin
  if FState = TAtlasStabilityState.Loading then
  begin
    Exit;
  end;
  mSelected := SelectedDay;
  mToday := Trunc(FContent.ReadAt);
  // Bis zum Ende des heutigen Tages gerechnet beginnt der Zeitraum um Mitternacht des ersten Balkens.
  FShown := TStabilitySummary.Filter(FContent.Read.Events, FFilter, mToday + 1 - FContent.UtcOffset);
  FDays := TStabilitySummary.Days(FShown, mToday + 1 - FFilter.Days, mToday, FContent.UtcOffset);
  FVersions := TStabilitySummary.Versions(FShown, FContent.UtcOffset);
  FDayIndex := IndexOfDay(mSelected);
  if FDayIndex < 0 then
  begin
    FDayIndex := LastBusyDay;
  end;
  FDayEvents := TStabilitySummary.OfDay(FShown, SelectedDay, FContent.UtcOffset);
end;

function TAtlasStabilityModel.IndexOfDay(ADay: TDateTime): Integer;
begin
  Result := -1;
  if Length(FDays) > 0 then
  begin
    Result := Trunc(ADay) - Trunc(FDays[0].Day);
  end;
  if (Result < 0) or (Result > High(FDays)) then
  begin
    Result := -1;
  end;
end;

function TAtlasStabilityModel.LastBusyDay: Integer;
begin
  Result := High(FDays);
  while (Result >= 0) and (FDays[Result].Total = 0) do
  begin
    Dec(Result);
  end;
  if Result < 0 then
  begin
    Result := High(FDays);
  end;
end;

procedure TAtlasStabilityModel.Load(const AContent: TAtlasStabilityContent);
begin
  if (AContent.Error <> '') and (FState = TAtlasStabilityState.Filled) then
  begin
    FContent.Error := AContent.Error;
    FContent.ClearFailed := AContent.ClearFailed;
    Exit;
  end;
  FContent := AContent;
  FVersionNames := TAtlasStabilityView.VersionNames(AContent.Read.Events);
  if IndexStr(FFilter.Version, FVersionNames) < 0 then
  begin
    FFilter.Version := '';
  end;
  FState := TAtlasStabilityState.Empty;
  if Length(AContent.Read.Events) > 0 then
  begin
    FState := TAtlasStabilityState.Filled;
  end;
  Rebuild;
end;

procedure TAtlasStabilityModel.SetPeriod(ADays: Integer);
begin
  FFilter.Days := ADays;
  Rebuild;
end;

procedure TAtlasStabilityModel.SetVersion(const AVersion: string);
begin
  FFilter.Version := AVersion;
  Rebuild;
end;

procedure TAtlasStabilityModel.SetKinds(AKinds: TStabilityKinds);
begin
  FFilter.Kinds := AKinds;
  Rebuild;
end;

procedure TAtlasStabilityModel.SelectDay(AIndex: Integer);
begin
  if (AIndex < 0) or (AIndex > High(FDays)) then
  begin
    Exit;
  end;
  FDayIndex := AIndex;
  FDayEvents := TStabilitySummary.OfDay(FShown, SelectedDay, FContent.UtcOffset);
end;

function TAtlasStabilityModel.SelectedDay: TDateTime;
begin
  Result := 0;
  if (FDayIndex >= 0) and (FDayIndex <= High(FDays)) then
  begin
    Result := FDays[FDayIndex].Day;
  end;
end;

function TAtlasStabilityModel.EmptyText: string;
begin
  Result := '';
  if FState = TAtlasStabilityState.Loading then
  begin
    Result := TAtlasDiagnosticsStrings.Text(TAtlasDiagnosticsTextId.StabilityLoading);
  end
  else if (FState = TAtlasStabilityState.Empty) and (FContent.Error = '') then
  begin
    Result := TAtlasDiagnosticsStrings.Text(TAtlasDiagnosticsTextId.StabilityEmpty);
  end;
end;

function TAtlasStabilityModel.Note(const ANotice: string; ARecording: Boolean): TAtlasStabilityNote;
begin
  Result := Default(TAtlasStabilityNote);
  Result.Kind := TAtlasSignalKind.Info;
  Result.Text := ANotice;
  if Result.Text = '' then
  begin
    Result.Text := TAtlasStabilityView.Problem(FContent);
    if FContent.Error <> '' then
    begin
      Result.Kind := TAtlasSignalKind.Error;
    end
    else if Result.Text <> '' then
    begin
      Result.Kind := TAtlasSignalKind.Warn;
    end;
  end;
  if (Result.Text = '') and not ARecording then
  begin
    Result.Text := TAtlasDiagnosticsStrings.Text(TAtlasDiagnosticsTextId.StabilityOff);
  end;
end;

function TAtlasStabilityModel.Report: string;
var
  mRead: TStabilityRead;
begin
  mRead.Events := FShown;
  mRead.Skipped := FContent.Read.Skipped;
  Result := TStabilityRender.Section(mRead, TAtlasStrings.Language = TAtlasLanguage.English, FContent.UtcOffset) +
    sLineBreak + sLineBreak + TAtlasStabilityView.Selection(FFilter);
end;

end.
