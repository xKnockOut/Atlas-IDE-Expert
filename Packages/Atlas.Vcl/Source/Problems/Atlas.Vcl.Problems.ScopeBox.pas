/// <summary>Füllt die Bereichsliste im Fenster „Atlas-Prüfung“ mit Datei, Projekt, Gruppe und einzelnen Projekten
/// (#1843).</summary>
/// <remarks>
/// Bereichsliste im Fenster „Atlas-Prüfung“ mit einzelnen Projekten (#1843),
/// reine VCL. Füllt die Auswahlliste aus TAtlasScopeList: „Aktuelle Datei“,
/// „Aktuelles Projekt“, „Projektgruppe“, darunter bei offener Gruppe mit
/// mehreren Projekten ein Trennstrich und je Projekt ein Eintrag („Name“,
/// beim aktiven „Name (aktiv)“). Die Liste ist selbst gezeichnet, damit der
/// Trennstrich eine Linie ist; wer ihn wählt, bleibt auf der vorigen Wahl.
/// Zeilenhöhe nach der Schrift, die Klappliste so breit wie der längste
/// Eintrag. Texte deutsch und englisch in eigener Tabelle (Atlas.Plugin.Localization.Strings
/// liegt über der Unitlänge).</remarks>
unit Atlas.Vcl.Problems.ScopeBox;

interface

uses
  System.Types,
  Vcl.Controls,
  Vcl.StdCtrls,
  Atlas.Plugin.Localization.Language,
  Atlas.Plugin.Problems.ScopeProjects;

type
{$SCOPEDENUMS ON}
  /// <summary>ActiveMark: Eintrag des aktiven Projekts („Name (aktiv)“); Setting: Kontrollkästchen der
  /// Optionsseite (problems.window.scopeProjects).</summary>
  TAtlasScopeBoxText = (ActiveMark, Setting);
{$SCOPEDENUMS OFF}

  /// <summary>Bereichsauswahl des Fensters über einer TComboBox (csOwnerDrawFixed).</summary>
  TAtlasProblemsScopeBox = class
  private
    FCombo: TComboBox;
    /// <summary>Fenster, mit dem die Liste ein Fenster bekommt (der Frame); ohne dessen Fenster wird nicht gefüllt.
    /// </summary>
    FHost: TWinControl;
    FFixedTexts: TArray<string>;
    FProjects: TArray<TAtlasScopeProject>;
    FShowProjects: Boolean;
    FList: TAtlasScopeList;
    FChoice: TAtlasScopeChoice;
    /// <summary>Kennung der gefüllten Einträge; '' = noch nicht gefüllt.</summary>
    FFilledKey: string;
    /// <summary>Zuletzt in die Liste geschriebener Eintrag (cNothingShown = noch keiner). Fill schreibt nur,
    /// wenn sich das Ziel geändert hat: Der Prüf-Timer ruft Fill bei jedem Tick, und die aufgeklappte Liste meldet
    /// den Eintrag unter der Maus als gewählt; ein erneutes ItemIndex setzte die Markierung ständig zurück.
    /// </summary>
    FShownIndex: Integer;
    /// <summary>Zeichnet Eintrag AIndex der selbst gezeichneten Auswahlliste; Trennstriche nie hervorgehoben, als graue
    /// Linie auf der Fläche der Liste.</summary>
    procedure DrawItem(AControl: TWinControl; AIndex: Integer; ARect: TRect; AState: TOwnerDrawState);
    /// <summary>Text des Eintrags AIndex der Liste.</summary>
    function ItemText(AIndex: Integer): string;
    /// <summary>Zeilenhöhe nach der Schrift (selbst gezeichnete Liste) und Breite der Klappliste nach dem längsten
    /// Eintrag.</summary>
    procedure FitSizes;
  public
    /// <summary>ACombo gehört dem Aufrufer und liegt in AHost; AFixedTexts in der Reihenfolge von
    /// TAtlasFindingScope.</summary>
    constructor Create(AHost: TWinControl; ACombo: TComboBox; const AFixedTexts: TArray<string>);
    destructor Destroy; override;
    /// <summary>Text AId der Bereichsliste in der aktuellen Sprache der Oberfläche.</summary>
    class function Text(AId: TAtlasScopeBoxText): string; static;
    /// <summary>Einträge neu, wenn sich Projekte oder Schalter geändert haben (braucht ein Fenster); True, wenn
    /// dabei die Wahl auf das aktive Projekt zurückfiel (Einzelprojekt nicht mehr in der Gruppe).</summary>
    function Fill: Boolean;
    /// <summary>Projekte der offenen Gruppe; True wie bei Fill.</summary>
    function SetProjects(const AProjects: TArray<TAtlasScopeProject>): Boolean;
    /// <summary>problems.window.scopeProjects; True wie bei Fill.</summary>
    function SetShowProjects(AValue: Boolean): Boolean;
    /// <summary>Wahl setzen und anzeigen.</summary>
    procedure Select(const AChoice: TAtlasScopeChoice);
    /// <summary>Nach OnChange: Wahl aus dem gewählten Eintrag. False, wenn nichts Neues gewählt ist (Trennstrich:
    /// die vorige Wahl bleibt markiert).</summary>
    function Pick: Boolean;
    /// <summary>Aktuelle Wahl (fester Bereich oder einzelnes Projekt); ändert sich über Select, Pick und
    /// Fill.</summary>
    property Choice: TAtlasScopeChoice read FChoice;
    /// <summary>Einträge der Liste, wie Fill sie zuletzt geschrieben hat; gehört der Box.</summary>
    property List: TAtlasScopeList read FList;
  end;

implementation

uses
  System.SysUtils,
  System.Math,
  Winapi.Windows,
  Winapi.Messages,
  Vcl.Graphics,
  Vcl.Themes,
  Atlas.Plugin.Problems.Findings;

const
  cTexts: array[TAtlasLanguage, TAtlasScopeBoxText] of string = (
    ('%s (aktiv)', 'Einzelne Projekte der Gruppe in der Bereichsliste des Fensters'),
    ('%s (active)', 'Individual projects of the group in the window''s scope list'));
  /// <summary>Rand links im Eintrag und Zugabe der Klappliste bei 96 dpi.</summary>
  cTextIndent = 4;
  cDropExtra = 24;
  /// <summary>Bildschirmauflösung, für die die Maße oben gelten.</summary>
  cDesignPpi = 96;
  /// <summary>FShownIndex vor dem ersten Schreiben (-1 ist „kein Eintrag“).</summary>
  cNothingShown = -2;

{ TAtlasProblemsScopeBox }

constructor TAtlasProblemsScopeBox.Create(AHost: TWinControl; ACombo: TComboBox; const AFixedTexts: TArray<string>);
begin
  inherited Create;
  FHost := AHost;
  FCombo := ACombo;
  FFixedTexts := AFixedTexts;
  FShownIndex := cNothingShown;
  FShowProjects := True;
  FChoice := TAtlasScopeChoice.Create(TAtlasFindingScope.Group, '');
  FList := TAtlasScopeList.Create(nil, FShowProjects);
  FCombo.Style := csOwnerDrawFixed;
  FCombo.OnDrawItem := DrawItem;
end;

destructor TAtlasProblemsScopeBox.Destroy;
begin
  // Die Liste gehört dem Aufrufer und kann länger leben: danach nichts mehr hierher zeichnen lassen.
  if Assigned(FCombo) then
  begin
    FCombo.OnDrawItem := nil;
  end;
  inherited Destroy;
end;

procedure TAtlasProblemsScopeBox.DrawItem(AControl: TWinControl; AIndex: Integer; ARect: TRect;
  AState: TOwnerDrawState);
var
  mCanvas: TCanvas;
  mMiddle: Integer;
begin
  mCanvas := FCombo.Canvas;
  if FList.IsSeparator(AIndex) then
  begin
    // Trennstrich nie hervorgehoben: Fläche der Liste, Linie in Grau.
    mCanvas.Brush.Color := StyleServices(FCombo).GetSystemColor(clWindow);
    mCanvas.FillRect(ARect);
    mMiddle := (ARect.Top + ARect.Bottom) div 2;
    mCanvas.Pen.Color := StyleServices(FCombo).GetSystemColor(clGrayText);
    mCanvas.MoveTo(ARect.Left + MulDiv(cTextIndent, FCombo.CurrentPPI, cDesignPpi), mMiddle);
    mCanvas.LineTo(ARect.Right - MulDiv(cTextIndent, FCombo.CurrentPPI, cDesignPpi), mMiddle);
    Exit;
  end;
  mCanvas.FillRect(ARect);
  if (AIndex >= 0) and (AIndex < FCombo.Items.Count) then
  begin
    mCanvas.TextRect(ARect, ARect.Left + MulDiv(cTextIndent, FCombo.CurrentPPI, cDesignPpi),
      ARect.Top + (ARect.Height - mCanvas.TextHeight('Ag')) div 2, FCombo.Items[AIndex]);
  end;
end;

function TAtlasProblemsScopeBox.ItemText(AIndex: Integer): string;
var
  mProject: TAtlasScopeProject;
begin
  Result := '';
  if AIndex <= High(FFixedTexts) then
  begin
    Exit(FFixedTexts[AIndex]);
  end;
  if FList.ProjectAt(AIndex, mProject) then
  begin
    Result := mProject.Name;
    if mProject.Active then
    begin
      Result := Format(Text(TAtlasScopeBoxText.ActiveMark), [mProject.Name]);
    end;
  end;
end;

procedure TAtlasProblemsScopeBox.FitSizes;
var
  mIndex, mWidth: Integer;
begin
  FCombo.Canvas.Font := FCombo.Font;
  FCombo.ItemHeight := FCombo.Canvas.TextHeight('Ag') + MulDiv(cTextIndent, FCombo.CurrentPPI, cDesignPpi);
  mWidth := FCombo.Width;
  for mIndex := 0 to FCombo.Items.Count - 1 do
  begin
    mWidth := Max(mWidth, FCombo.Canvas.TextWidth(FCombo.Items[mIndex]) +
      MulDiv(cDropExtra, FCombo.CurrentPPI, cDesignPpi));
  end;
  SendMessage(FCombo.Handle, CB_SETDROPPEDWIDTH, mWidth, 0);
end;

class function TAtlasProblemsScopeBox.Text(AId: TAtlasScopeBoxText): string;
begin
  Result := cTexts[TAtlasTextLanguage.Current, AId];
end;

function TAtlasProblemsScopeBox.Fill: Boolean;
var
  mResolved: TAtlasScopeChoice;
  mIndex: Integer;
  mRefilled: Boolean;
begin
  FList := TAtlasScopeList.Create(FProjects, FShowProjects);
  mResolved := FList.Resolve(FChoice);
  Result := not mResolved.Same(FChoice);
  FChoice := mResolved;
  // Die Einträge brauchen ein Fenster (Items.Add legt es an): erst, wenn der Frame eins hat (CreateWnd).
  if not FHost.HandleAllocated then
  begin
    Exit;
  end;
  mRefilled := (FFilledKey <> FList.Key) or (FCombo.Items.Count <> FList.Count);
  if mRefilled then
  begin
    FFilledKey := FList.Key;
    FCombo.Items.BeginUpdate;
    try
      FCombo.Items.Clear;
      for mIndex := 0 to FList.Count - 1 do
      begin
        FCombo.Items.Add(ItemText(mIndex));
      end;
    finally
      FCombo.Items.EndUpdate;
    end;
    FitSizes;
  end;
  // Nur bei neuen Einträgen oder neuer Wahl: Die Markierung in der offenen Liste gehört dem Benutzer.
  mIndex := FList.IndexOf(FChoice);
  if mRefilled or (mIndex <> FShownIndex) then
  begin
    FShownIndex := mIndex;
    FCombo.ItemIndex := mIndex;
  end;
end;

function TAtlasProblemsScopeBox.SetProjects(const AProjects: TArray<TAtlasScopeProject>): Boolean;
begin
  FProjects := Copy(AProjects);
  Result := Fill;
end;

function TAtlasProblemsScopeBox.SetShowProjects(AValue: Boolean): Boolean;
begin
  FShowProjects := AValue;
  Result := Fill;
end;

procedure TAtlasProblemsScopeBox.Select(const AChoice: TAtlasScopeChoice);
begin
  FChoice := AChoice;
  Fill;
end;

function TAtlasProblemsScopeBox.Pick: Boolean;
var
  mNext: TAtlasScopeChoice;
begin
  if (FCombo.ItemIndex < 0) or FList.IsSeparator(FCombo.ItemIndex) then
  begin
    FShownIndex := FList.IndexOf(FChoice);
    FCombo.ItemIndex := FShownIndex;
    Exit(False);
  end;
  FShownIndex := FCombo.ItemIndex;
  mNext := FList.ChoiceAt(FCombo.ItemIndex);
  Result := not mNext.Same(FChoice);
  FChoice := mNext;
end;

initialization
  TAtlasTextLanguage.AddTable('Atlas.Vcl.Problems.ScopeBox', cTexts[TAtlasLanguage.German],
    cTexts[TAtlasLanguage.English]);

end.
