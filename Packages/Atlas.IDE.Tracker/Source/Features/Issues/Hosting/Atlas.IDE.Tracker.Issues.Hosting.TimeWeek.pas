/// <summary>Reiter „Diese Woche“ im Dialog „Offene Zeitbuchungen“: im Tracker gebuchte Zeit als Tabelle.</summary>
/// <remarks>
/// Oben die Summe der Woche, darunter je Issue und Arbeitstyp eine Zeile mit den sieben Tagen, ganz unten die Summen.
/// Die Liste lässt sich nicht sortieren: Die Summenzeile muss unten bleiben.
/// Geladen wird erst, wenn der Reiter zum ersten Mal erscheint (Open). Die Antwort kommt später im Hauptthread und
/// womöglich erst, wenn der Dialog schon zu ist; darum bekommt der Lader nicht den Reiter selbst, sondern ein eigenes
/// Objekt, das der Reiter beim Freigeben von sich löst.</remarks>
unit Atlas.IDE.Tracker.Issues.Hosting.TimeWeek;

interface

uses
  System.Classes,
  Vcl.ExtCtrls,
  Atlas.Vcl.Controls.ListView,
  Atlas.Vcl.Controls.WrapLabel,
  Atlas.IDE.Tracker.Issues.Contract.TimeWeek;

type
  /// <summary>Inhalt des Reiters „Diese Woche“.</summary>
  TAtlasTimeWeekPanel = class(TPanel)
  private
    FSummary: TAtlasWrapLabel;
    FList: TAtlasListView;
    /// <summary>Empfänger der Antwort; nil, solange nicht geladen wurde.</summary>
    FView: IAtlasTimeWeekView;
    /// <summary>Spalten Issue, Arbeitstyp, Montag bis Sonntag und Summe.</summary>
    procedure AddColumns;
    /// <summary>Zeile mit den Zellen ACells anfügen.</summary>
    procedure AddRow(const ACells: TArray<string>);
    /// <summary>Woche AWeek zeigen.</summary>
    procedure ShowWeek(const AWeek: TAtlasTimeWeek);
    /// <summary>Statt der Woche den Grund AText zeigen.</summary>
    procedure ShowFailed(const AText: string);
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    /// <summary>Zeigt „Lade …“ und lädt die Woche über AOpen; nur beim ersten Mal.</summary>
    procedure Open(const AOpen: TAtlasTimeWeekOpen);
    /// <summary>Zeile über der Tabelle: „32 h 15 min gebucht, 21.12. bis 27.12.“, mit Hinweis, wenn Buchungen
    /// fehlen.</summary>
    class function SummaryText(const AWeek: TAtlasTimeWeek): string; static;
    /// <summary>Zellen einer Zeile: Issue mit Titel, Arbeitstyp, sieben Tage, Summe; ohne Zeit leer.</summary>
    class function Cells(const ARow: TAtlasTimeWeekRow): TArray<string>; static;
    /// <summary>Zeile über der Tabelle, auch für „Lade …“ und Fehler.</summary>
    property Summary: TAtlasWrapLabel read FSummary;
    /// <summary>Tabelle.</summary>
    property List: TAtlasListView read FList;
  end;

implementation

uses
  System.SysUtils,
  Vcl.Controls,
  Vcl.ComCtrls,
  Atlas.Vcl.Theme.Scaling,
  Atlas.IDE.Tracker.Issues.Contract.Time,
  Atlas.IDE.Tracker.Issues.Hosting.Texts;

const
  cGap = 8;
  // Spaltenbreiten in logischen Pixeln; das Issue nimmt den Rest.
  cIssueMinWidth = 110;
  cWorkTypeWidth = 100;
  cDayWidth = 44;
  cSumWidth = 56;
  cDaysPerWeek = 7;
  /// <summary>Ein Montag (1.1.1900), für die Namen der Wochentage.</summary>
  cAnyMonday = 2;
  /// <summary>Tag ohne Jahr, wie in der Sprint-Kachel.</summary>
  cDayFormat = 'dd.mm.';
  cSecondsPerMinute = 60;

type
  /// <summary>Nimmt die Antwort des Laders für den Reiter an; nach Detach wirkungslos.</summary>
  TAtlasTimeWeekReply = class(TInterfacedObject, IAtlasTimeWeekView)
  private
    FPanel: TAtlasTimeWeekPanel;
  public
    constructor Create(APanel: TAtlasTimeWeekPanel);
    /// <inheritdoc/>
    procedure ShowWeek(const AWeek: TAtlasTimeWeek);
    /// <inheritdoc/>
    procedure ShowFailed(const AText: string);
    /// <summary>Den Reiter gibt es nicht mehr.</summary>
    procedure Detach;
  end;

/// <summary>Tag ADay als „21.12.“.</summary>
function DayText(ADay: Integer): string;
begin
  Result := FormatDateTime(cDayFormat, ADay, FormatSettings);
end;

/// <summary>AMinutes als „1:25“; '' ohne Zeit.</summary>
function TimeText(AMinutes: Integer): string;
begin
  Result := '';
  if AMinutes > 0 then
  begin
    Result := TAtlasTimeRounding.ClockText(Int64(AMinutes) * cSecondsPerMinute);
  end;
end;

/// <summary>Zellen AFirst, ASecond, danach die Zeiten der sieben Tage und die Summe.</summary>
function RowCells(const AFirst, ASecond: string; const AMinutes: TAtlasTimeWeekMinutes;
  ATotal: Integer): TArray<string>;
var
  mDay: Integer;
begin
  Result := TArray<string>.Create(AFirst, ASecond);
  for mDay := Low(AMinutes) to High(AMinutes) do
  begin
    Result := Result + [TimeText(AMinutes[mDay])];
  end;
  Result := Result + [TimeText(ATotal)];
end;

{ TAtlasTimeWeekReply }

constructor TAtlasTimeWeekReply.Create(APanel: TAtlasTimeWeekPanel);
begin
  inherited Create;
  FPanel := APanel;
end;

procedure TAtlasTimeWeekReply.ShowWeek(const AWeek: TAtlasTimeWeek);
begin
  if FPanel <> nil then
  begin
    FPanel.ShowWeek(AWeek);
  end;
end;

procedure TAtlasTimeWeekReply.ShowFailed(const AText: string);
begin
  if FPanel <> nil then
  begin
    FPanel.ShowFailed(AText);
  end;
end;

procedure TAtlasTimeWeekReply.Detach;
begin
  FPanel := nil;
end;

{ TAtlasTimeWeekPanel }

constructor TAtlasTimeWeekPanel.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  BevelOuter := bvNone;
  Caption := '';

  FSummary := TAtlasWrapLabel.Create(Self);
  FSummary.Parent := Self;
  FSummary.Align := alTop;
  FSummary.AlignWithMargins := True;
  TAtlasControlScaling.SetMargins(FSummary, cGap, cGap, cGap, 0);

  FList := TAtlasListView.Create(Self);
  FList.Parent := Self;
  FList.Align := alClient;
  FList.AlignWithMargins := True;
  TAtlasControlScaling.SetMarginsAll(FList, cGap);
  FList.ReadOnly := True;
  FList.RowSelect := True;
  AddColumns;
end;

destructor TAtlasTimeWeekPanel.Destroy;
begin
  if FView <> nil then
  begin
    (FView as TAtlasTimeWeekReply).Detach;
  end;
  inherited;
end;

procedure TAtlasTimeWeekPanel.AddColumns;
var
  mDay: Integer;
begin
  FList.AddColumn(TAtlasTimeStrings.Text(TAtlasTimeTextId.TimeWeekIssue), cIssueMinWidth);
  FList.AddColumn(TAtlasTimeStrings.Text(TAtlasTimeTextId.TimeWeekWorkType), cWorkTypeWidth);
  for mDay := 0 to cDaysPerWeek - 1 do
  begin
    FList.AddColumn(FormatDateTime('ddd', cAnyMonday + mDay, FormatSettings), cDayWidth, taRightJustify);
  end;
  FList.AddColumn(TAtlasTimeStrings.Text(TAtlasTimeTextId.TimeWeekSum), cSumWidth, taRightJustify);
  FList.FillColumn(0, cIssueMinWidth);
end;

procedure TAtlasTimeWeekPanel.AddRow(const ACells: TArray<string>);
var
  mItem: TListItem;
  mCell: Integer;
begin
  mItem := FList.Items.Add;
  mItem.Caption := ACells[0];
  for mCell := 1 to High(ACells) do
  begin
    mItem.SubItems.Add(ACells[mCell]);
  end;
end;

procedure TAtlasTimeWeekPanel.ShowWeek(const AWeek: TAtlasTimeWeek);
var
  mRow: TAtlasTimeWeekRow;
begin
  FSummary.Caption := SummaryText(AWeek);
  // Die Antwort kann kommen, solange der andere Reiter vorn steht: Dann hat die Liste noch kein Fenster.
  FList.HandleNeeded;
  FList.Items.BeginUpdate;
  try
    FList.Items.Clear;
    for mRow in AWeek.Rows do
    begin
      AddRow(Cells(mRow));
    end;
    if Length(AWeek.Rows) > 0 then
    begin
      AddRow(RowCells(TAtlasTimeStrings.Text(TAtlasTimeTextId.TimeWeekSum), '', AWeek.Sums, AWeek.Total));
    end;
  finally
    FList.Items.EndUpdate;
  end;
  // Eine Bildlaufleiste nimmt der ersten Spalte Breite.
  FList.FitColumns;
end;

procedure TAtlasTimeWeekPanel.ShowFailed(const AText: string);
begin
  FSummary.Caption := AText;
end;

procedure TAtlasTimeWeekPanel.Open(const AOpen: TAtlasTimeWeekOpen);
begin
  if FView <> nil then
  begin
    Exit;
  end;
  FSummary.Caption := TAtlasTimeStrings.Text(TAtlasTimeTextId.TimeWeekLoading);
  FView := TAtlasTimeWeekReply.Create(Self);
  AOpen(FView);
end;

class function TAtlasTimeWeekPanel.SummaryText(const AWeek: TAtlasTimeWeek): string;
begin
  if Length(AWeek.Rows) = 0 then
  begin
    Exit(TAtlasTimeStrings.Text(TAtlasTimeTextId.TimeWeekEmpty));
  end;
  Result := TAtlasTimeStrings.Fmt(TAtlasTimeTextId.TimeWeekSummary, [TAtlasTimeRounding.DurationText(AWeek.Total),
    DayText(AWeek.Monday), DayText(AWeek.Monday + cDaysPerWeek - 1)]);
  if AWeek.Truncated then
  begin
    Result := Result + ' ' + TAtlasTimeStrings.Fmt(TAtlasTimeTextId.TimeWeekTruncated, [AWeek.Entries]);
  end;
end;

class function TAtlasTimeWeekPanel.Cells(const ARow: TAtlasTimeWeekRow): TArray<string>;
var
  mWorkType: string;
begin
  mWorkType := ARow.WorkType;
  if mWorkType = '' then
  begin
    mWorkType := TAtlasTimeStrings.Text(TAtlasTimeTextId.TimeWeekNoType);
  end;
  Result := RowCells(Trim(ARow.Key + ' ' + ARow.Summary), mWorkType, ARow.Minutes, ARow.Total);
end;

end.
