/// <summary>Kästchen der Filter im Fenster „Atlas-Tests“, verteilt auf Filterzeile und Kopfzeile des
/// Vergleichs.</summary>
/// <remarks>
/// Kästchen der Filter im Fenster „Atlas-Tests“ (#1773, #2404): ein Kästchen je TAtlasTestFilter, verteilt auf die
/// Filterzeile (Gescheitert, Nicht gelaufen …) und die Kopfzeile des Vergleichs zum letzten Lauf (Neu rot, Wieder
/// grün …). Die Kopfzeile zeigt das Fenster nur, solange es einen Vergleich gibt (SetCounts); die Leiste anpassen
/// (TAtlasBarCustomizer) blendet sie darüber ein und aus (SetAvailable), ein ausgeblendeter Filter filtert nicht.
/// Reine VCL: Die Zeilen und Zahlen kommen vom Fenster.</remarks>
unit Atlas.IDE.Tests.Testing.Hosting.FilterChecks;

interface

uses
  System.Classes,
  System.SysUtils,
  Vcl.Controls,
  Vcl.Forms,
  Vcl.StdCtrls,
  Atlas.Vcl.Controls.BarCustomizer,
  Atlas.IDE.Tests.Testing.Contract.Changes,
  Atlas.IDE.Tests.Testing.Contract.Explorer;

type
  /// <summary>Lage der Kästchen in ihrer Zeile, schon in Pixeln der DPI des Fensters.</summary>
  TAtlasTestsCheckLayout = record
    Top: Integer;
    Height: Integer;
  end;

  /// <summary>Die Kästchen der Filter; sie gehören dem Fenster und liegen auf seinen Zeilen.</summary>
  TAtlasTestsFilterChecks = class(TComponent)
  private
    FFrame: TCustomFrame;
    FLayout: TAtlasTestsCheckLayout;
    FOnChange: TNotifyEvent;
    FChecks: array[TAtlasTestFilter] of TCheckBox;
    /// <summary>Die Kopfzeile des Vergleichs ist sichtbar (es gibt einen Vergleich).</summary>
    FChangesShown: Boolean;
    /// <summary>AValue (bei 96 dpi) auf die aktuelle Auflösung des Frames umrechnen.</summary>
    function Pixels(AValue: Integer): Integer;
    /// <summary>Breite von AText in der Schrift des Frames.</summary>
    function TextWidth(const AText: string): Integer;
    /// <summary>Kästchen für AFilter bei ALeft in AParent anlegen; liefert die linke Kante für das nächste.</summary>
    function Add(AParent: TWinControl; AFilter: TAtlasTestFilter; ALeft: Integer): Integer;
    /// <summary>AFilter ankreuzen oder nicht, ohne OnChange zu melden.</summary>
    procedure Mark(AFilter: TAtlasTestFilter; AChecked: Boolean);
  public
    /// <summary>Kästchen auf AFrame; AOnChange meldet jede Änderung eines Kästchens.</summary>
    constructor Create(AFrame: TCustomFrame; const ALayout: TAtlasTestsCheckLayout; const AOnChange: TNotifyEvent);
      reintroduce;
    /// <summary>Kästchen der Filter in AParent ab ALeft anlegen: die des Vergleichs (AChanges) oder die übrigen.
    /// Liefert das Ende des letzten.</summary>
    function AddTo(AParent: TWinControl; AChanges: Boolean; ALeft: Integer): Integer;
    /// <summary>Die Kästchen bei ABars anmelden (Ausblenden, Verfügbarkeit des Vergleichs).</summary>
    procedure Join(ABars: TAtlasBarCustomizer);
    /// <summary>Angekreuzte Filter.</summary>
    function Filters: TAtlasTestFilters;
    /// <summary>Genau die Filter AFilters ankreuzen; meldet OnChange einmal.</summary>
    procedure SetFilters(AFilters: TAtlasTestFilters);
    /// <summary>Zahlen auf die Filter des Vergleichs; AShown False nimmt ihre Haken zurück. Danach Apply der Leiste
    /// anpassen rufen.</summary>
    procedure SetCounts(const ACounts: TAtlasTestChangeCounts; AShown: Boolean);
  end;

implementation

uses
  Winapi.Windows,
  Vcl.Graphics,
  Atlas.IDE.Tests.Testing.Hosting.Texts;

type
  /// <summary>Zugriff auf die geschützte Schrift des Fensters (E2362).</summary>
  TControlAccess = class(TControl);

const
  /// <summary>Schrittweite eines Kästchens, logische Pixel.</summary>
  cCheckStep = 110;
  /// <summary>Kästchen eines Häkchens samt Abstand zum Text, logische Pixel.</summary>
  cCheckBox = 24;
  cBasePpi = 96;
  /// <summary>Kennungen der Filter für „Leiste anpassen“ (#3546).</summary>
  cFilterIds: array[TAtlasTestFilter] of string = ('failed', 'notRun', 'stale', 'slow', 'flaky', 'newRed', 'fixed',
    'stillRed', 'stillGreen', 'changed');
  cFilterTexts: array[TAtlasTestFilter] of TAtlasTestsHostingTextId = (TAtlasTestsHostingTextId.ExplorerFilterFailed,
    TAtlasTestsHostingTextId.ExplorerFilterNotRun, TAtlasTestsHostingTextId.ExplorerFilterStale,
    TAtlasTestsHostingTextId.ExplorerFilterSlow, TAtlasTestsHostingTextId.ExplorerFilterFlaky,
    TAtlasTestsHostingTextId.ExplorerChangeNewRed, TAtlasTestsHostingTextId.ExplorerChangeFixed,
    TAtlasTestsHostingTextId.ExplorerChangeStillRed, TAtlasTestsHostingTextId.ExplorerChangeStillGreen,
    TAtlasTestsHostingTextId.ExplorerChangeChanged);

/// <summary>Ausgeblendeter Filter: nicht angekreuzt, filtert also nicht.</summary>
function UncheckProc(ACheck: TCheckBox): TProc;
begin
  Result :=
    procedure
    begin
      ACheck.Checked := False;
    end;
end;

{ TAtlasTestsFilterChecks }

constructor TAtlasTestsFilterChecks.Create(AFrame: TCustomFrame; const ALayout: TAtlasTestsCheckLayout;
  const AOnChange: TNotifyEvent);
begin
  inherited Create(AFrame);
  FFrame := AFrame;
  FLayout := ALayout;
  FOnChange := AOnChange;
end;

function TAtlasTestsFilterChecks.Pixels(AValue: Integer): Integer;
begin
  Result := MulDiv(AValue, FFrame.CurrentPPI, cBasePpi);
end;

/// <summary>Breite von AText in der Schrift des Fensters.</summary>
function TAtlasTestsFilterChecks.TextWidth(const AText: string): Integer;
var
  mBitmap: TBitmap;
begin
  mBitmap := TBitmap.Create;
  try
    mBitmap.Canvas.Font := TControlAccess(FFrame).Font;
    Result := mBitmap.Canvas.TextWidth(AText);
  finally
    mBitmap.Free;
  end;
end;

function TAtlasTestsFilterChecks.Add(AParent: TWinControl; AFilter: TAtlasTestFilter; ALeft: Integer): Integer;
begin
  FChecks[AFilter] := TCheckBox.Create(FFrame);
  FChecks[AFilter].Caption := TAtlasTestsHostingTexts.Text(cFilterTexts[AFilter]);
  // Breite nach dem Text, sonst läuft „Nicht gelaufen“ in den nächsten Filter.
  FChecks[AFilter].AlignWithMargins := True;
  FChecks[AFilter].SetBounds(ALeft, FLayout.Top, TextWidth(FChecks[AFilter].Caption) + Pixels(cCheckBox),
    FLayout.Height);
  FChecks[AFilter].OnClick := FOnChange;
  FChecks[AFilter].Parent := AParent;
  Result := ALeft + Pixels(cCheckStep);
end;

function TAtlasTestsFilterChecks.AddTo(AParent: TWinControl; AChanges: Boolean; ALeft: Integer): Integer;
var
  mFilter: TAtlasTestFilter;
  mChange: TAtlasTestChange;
begin
  Result := ALeft;
  for mFilter := Low(TAtlasTestFilter) to High(TAtlasTestFilter) do
  begin
    if TAtlasTestFilterChange.Change(mFilter, mChange) = AChanges then
    begin
      Result := Add(AParent, mFilter, Result);
    end;
  end;
end;

procedure TAtlasTestsFilterChecks.Join(ABars: TAtlasBarCustomizer);
var
  mFilter: TAtlasTestFilter;
  mChange: TAtlasTestChange;
begin
  for mFilter := Low(TAtlasTestFilter) to High(TAtlasTestFilter) do
  begin
    ABars.AddControl(cFilterIds[mFilter], FChecks[mFilter]);
    ABars.SetOnHide(cFilterIds[mFilter], UncheckProc(FChecks[mFilter]));
    // Der Vergleich nur, solange es einen gibt.
    if TAtlasTestFilterChange.Change(mFilter, mChange) then
    begin
      ABars.SetAvailable(cFilterIds[mFilter],
        function: Boolean
        begin
          Result := FChangesShown;
        end);
    end;
  end;
end;

function TAtlasTestsFilterChecks.Filters: TAtlasTestFilters;
var
  mFilter: TAtlasTestFilter;
begin
  Result := [];
  for mFilter := Low(TAtlasTestFilter) to High(TAtlasTestFilter) do
  begin
    if FChecks[mFilter].Checked then
    begin
      Include(Result, mFilter);
    end;
  end;
end;

procedure TAtlasTestsFilterChecks.Mark(AFilter: TAtlasTestFilter; AChecked: Boolean);
begin
  // Ohne OnClick: Jedes Kästchen meldete sonst einzeln.
  FChecks[AFilter].OnClick := nil;
  try
    FChecks[AFilter].Checked := AChecked;
  finally
    FChecks[AFilter].OnClick := FOnChange;
  end;
end;

procedure TAtlasTestsFilterChecks.SetFilters(AFilters: TAtlasTestFilters);
var
  mFilter: TAtlasTestFilter;
begin
  for mFilter := Low(TAtlasTestFilter) to High(TAtlasTestFilter) do
  begin
    Mark(mFilter, mFilter in AFilters);
  end;
  if Assigned(FOnChange) then
  begin
    FOnChange(Self);
  end;
end;

procedure TAtlasTestsFilterChecks.SetCounts(const ACounts: TAtlasTestChangeCounts; AShown: Boolean);
var
  mFilter: TAtlasTestFilter;
  mChange: TAtlasTestChange;
begin
  FChangesShown := AShown;
  for mFilter := Low(TAtlasTestFilter) to High(TAtlasTestFilter) do
  begin
    if TAtlasTestFilterChange.Change(mFilter, mChange) then
    begin
      FChecks[mFilter].Caption := TAtlasTestsHostingTexts.Fmt(cFilterTexts[mFilter], [IntToStr(ACounts[mChange])]);
      FChecks[mFilter].Width := TextWidth(FChecks[mFilter].Caption) + Pixels(cCheckBox);
      // Ohne Vergleich filtert nichts: nicht angekreuzt lassen (die Zeilen folgen mit dem nächsten Bericht).
      if not AShown then
      begin
        Mark(mFilter, False);
      end;
    end;
  end;
end;

end.
