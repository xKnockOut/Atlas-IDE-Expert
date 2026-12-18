/// <summary>Reiter „Hauptthread“ des Diagnose-Fensters: Zeiten je Funktion und die langsamen Aufrufe.</summary>
/// <remarks>
/// Reiter „Hauptthread“ des Diagnose-Fensters, reine VCL: oben je Funktion
/// Aufrufe, Summe, Mittel, Maximum (eigene Zeit), Aufrufe ab der Schwelle und
/// Anteil; darunter (mit Teiler) die langsamen Aufrufe, neueste zuerst.
/// Doppelklick oder „Nur … zeigen“ beschränkt die langsamen Aufrufe auf eine
/// Funktion. Das Kontextmenü schaltet eine Funktion bis zum Neustart aus
/// (OnDisable) und kopiert eine Zeile (OnCopyText). Die gewählte Funktion
/// bleibt gewählt, auch wenn sich die Reihenfolge mit neuen Zeiten ändert.</remarks>
unit Atlas.IDE.Base.Platform.Diagnostics.MainThreadPage;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.Controls,
  Vcl.StdCtrls,
  Vcl.ExtCtrls,
  Atlas.Plugin.Style.Palette,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Diagnostics.PluginTimings,
  Atlas.Plugin.Diagnostics.PluginReport,
  Atlas.IDE.Base.Platform.Diagnostics.Grid,
  Atlas.IDE.Base.Platform.Diagnostics.PluginParts;

type
  TAtlasMainThreadPage = class(TPanel)
  private
    FFeatures: TAtlasDiagnosticGrid;
    FSlowCaption: TLabel;
    FSlow: TAtlasDiagnosticGrid;
    FMenu: TAtlasFeatureMenu;
    FSnapshot: TAtlasPluginSnapshot;
    FRows: TArray<TAtlasFeatureRow>;
    FFilterOn: Boolean;
    FFilter: TAtlasFeature;
    FOnDisable: TProc<TAtlasFeature>;
    FOnCopyText: TProc<string>;
    /// <summary>Füllt die Tabelle der Funktionen und behält die Auswahl.</summary>
    procedure FillFeatures;
    /// <summary>Füllt die Tabelle der langsamen Aufrufe, gefiltert nach Funktion, falls gewählt.</summary>
    procedure FillSlow;
    /// <summary>Doppelklick auf eine Funktion: zeigt nur ihre langsamen Aufrufe.</summary>
    procedure FeatureOpen(Sender: TObject);
    /// <summary>Bereitet das Kontextmenü für die gewählte Funktion vor.</summary>
    procedure MenuPopup(Sender: TObject);
    /// <summary>Menüeintrag für alle Aufrufe: hebt den Filter der langsamen Aufrufe auf.</summary>
    procedure AllClick(Sender: TObject);
    /// <summary>Menüeintrag zum Ausschalten: reicht die gewählte Funktion an OnDisable.</summary>
    procedure DisableClick(Sender: TObject);
    /// <summary>Menüeintrag „Zeile kopieren“: reicht den Text der gewählten Zeile an OnCopyText.</summary>
    procedure CopyRowClick(Sender: TObject);
  public
    constructor Create(AOwner: TComponent); override;
    /// <summary>Zeigt den Stand ASnapshot in beiden Tabellen.</summary>
    procedure SetSnapshot(const ASnapshot: TAtlasPluginSnapshot);
    /// <summary>Setzt die Farben beider Tabellen.</summary>
    procedure SetColors(const AColors: TAtlasColors);
    /// <summary>Gewählte Funktion; False ohne Wahl.</summary>
    function SelectedFeature(out AFeature: TAtlasFeature): Boolean;
    /// <summary>Langsame Aufrufe nur von AFeature zeigen bzw. (ShowAllSlow) wieder alle.</summary>
    procedure ShowOnly(AFeature: TAtlasFeature);
    /// <summary>Zeigt wieder alle langsamen Aufrufe.</summary>
    procedure ShowAllSlow;
    /// <summary>Tabelle der Funktionen.</summary>
    property Features: TAtlasDiagnosticGrid read FFeatures;
    /// <summary>Tabelle der langsamen Aufrufe.</summary>
    property Slow: TAtlasDiagnosticGrid read FSlow;
    /// <summary>Überschrift der langsamen Aufrufe.</summary>
    property SlowCaption: TLabel read FSlowCaption;
    /// <summary>Kontextmenü der Funktionen.</summary>
    property Menu: TAtlasFeatureMenu read FMenu;
    /// <summary>True, wenn die langsamen Aufrufe nach einer Funktion gefiltert sind.</summary>
    property FilterOn: Boolean read FFilterOn;
    /// <summary>Funktion, nach der gefiltert wird.</summary>
    property Filter: TAtlasFeature read FFilter;
    /// <summary>„… bis zum Neustart ausschalten“ für die gewählte Funktion.</summary>
    property OnDisable: TProc<TAtlasFeature> read FOnDisable write FOnDisable;
    /// <summary>Text für die Zwischenablage (Zeile kopieren).</summary>
    property OnCopyText: TProc<string> read FOnCopyText write FOnCopyText;
  end;

implementation

uses
  Atlas.Vcl.Controls.SplitPane,
  Winapi.Windows,
  Atlas.Plugin.Diagnostics.Strings,
  Atlas.IDE.Base.Platform.Diagnostics.PluginRows;

const
  // Höhe der Funktionsliste über dem Teiler bei 96 dpi.
  cFeaturesHeight = 200;

{ TAtlasMainThreadPage }

constructor TAtlasMainThreadPage.Create(AOwner: TComponent);
var
  mSplitter: TSplitter;
begin
  inherited Create(AOwner);
  BevelOuter := bvNone;
  ParentBackground := True;
  FFeatures := TAtlasDiagnosticGrid.Create(Self);
  FFeatures.Parent := Self;
  FFeatures.Align := alTop;
  FFeatures.Height := MulDiv(cFeaturesHeight, CurrentPPI, 96);
  FFeatures.EmptyText := TAtlasDiagnosticsStrings.Text(TAtlasDiagnosticsTextId.DiagEmpty);
  FFeatures.SetColumns(TAtlasPluginGridRows.FeatureColumns);
  FFeatures.OnOpen := FeatureOpen;
  mSplitter := TAtlasSplitPane.Place(Self, Self, FFeatures, alTop);
  FSlowCaption := TLabel.Create(Self);
  FSlowCaption.Parent := Self;
  FSlowCaption.Align := alTop;
  FSlowCaption.AlignWithMargins := True;
  FSlowCaption.ShowAccelChar := False;
  FSlowCaption.Top := mSplitter.Top + mSplitter.Height;
  FSlow := TAtlasDiagnosticGrid.Create(Self);
  FSlow.Parent := Self;
  FSlow.Align := alClient;
  FSlow.EmptyText := TAtlasDiagnosticsStrings.Text(TAtlasDiagnosticsTextId.DiagEmpty);
  FSlow.SetColumns(TAtlasPluginGridRows.SlowColumns);
  FMenu := TAtlasFeatureMenu.Create(Self);
  FMenu.OnPopup := MenuPopup;
  FMenu.OnlyItem.OnClick := FeatureOpen;
  FMenu.AllItem.OnClick := AllClick;
  FMenu.DisableItem.OnClick := DisableClick;
  FMenu.CopyRowItem.OnClick := CopyRowClick;
  FFeatures.Box.PopupMenu := FMenu;
  SetSnapshot(Default(TAtlasPluginSnapshot));
end;

procedure TAtlasMainThreadPage.FillFeatures;
var
  mIndex, mSelected: Integer;
  mKeep: TAtlasFeature;
  mHadSelection: Boolean;
begin
  mHadSelection := SelectedFeature(mKeep);
  FRows := TAtlasPluginRows.Features(FSnapshot);
  mSelected := -1;
  for mIndex := 0 to High(FRows) do
  begin
    if mHadSelection and (FRows[mIndex].Feature = mKeep) then
    begin
      mSelected := mIndex;
    end;
  end;
  FFeatures.SetRows(TAtlasPluginGridRows.Features(FRows, FSnapshot.ThresholdMs));
  // Die Wahl folgt der Funktion, nicht der Zeilennummer.
  if mSelected <> FFeatures.Selected then
  begin
    FFeatures.SelectRow(mSelected);
  end;
end;

procedure TAtlasMainThreadPage.FillSlow;
begin
  FSlow.SetRows(TAtlasPluginGridRows.Slow(TAtlasPluginRows.Slow(FSnapshot, FFilterOn, FFilter),
    FSnapshot.ThresholdMs));
  if FFilterOn then
  begin
    FSlowCaption.Caption := TAtlasDiagnosticsStrings.Fmt(TAtlasDiagnosticsTextId.DiagSlowOnly,
      [TAtlasGuard.FeatureName(FFilter)]);
  end
  else
  begin
    FSlowCaption.Caption := TAtlasDiagnosticsStrings.Fmt(TAtlasDiagnosticsTextId.DiagSlowAll,
      [TAtlasPluginRecorder.cSlowCapacity]);
  end;
end;

procedure TAtlasMainThreadPage.FeatureOpen(Sender: TObject);
var
  mFeature: TAtlasFeature;
begin
  if SelectedFeature(mFeature) then
  begin
    ShowOnly(mFeature);
  end;
end;

procedure TAtlasMainThreadPage.MenuPopup(Sender: TObject);
var
  mFeature: TAtlasFeature;
  mName: string;
begin
  mName := '';
  if SelectedFeature(mFeature) then
  begin
    mName := TAtlasGuard.FeatureName(mFeature);
  end;
  FMenu.Prepare(mName, FFilterOn);
end;

procedure TAtlasMainThreadPage.AllClick(Sender: TObject);
begin
  ShowAllSlow;
end;

procedure TAtlasMainThreadPage.DisableClick(Sender: TObject);
var
  mFeature: TAtlasFeature;
begin
  if SelectedFeature(mFeature) and Assigned(FOnDisable) then
  begin
    FOnDisable(mFeature);
  end;
end;

procedure TAtlasMainThreadPage.CopyRowClick(Sender: TObject);
begin
  if (FFeatures.Selected >= 0) and Assigned(FOnCopyText) then
  begin
    FOnCopyText(FFeatures.RowText(FFeatures.Selected));
  end;
end;

procedure TAtlasMainThreadPage.SetSnapshot(const ASnapshot: TAtlasPluginSnapshot);
begin
  FSnapshot := ASnapshot;
  FillFeatures;
  FillSlow;
end;

procedure TAtlasMainThreadPage.SetColors(const AColors: TAtlasColors);
begin
  FFeatures.SetColors(AColors);
  FSlow.SetColors(AColors);
end;

function TAtlasMainThreadPage.SelectedFeature(out AFeature: TAtlasFeature): Boolean;
var
  mIndex: Integer;
begin
  AFeature := Low(TAtlasFeature);
  mIndex := FFeatures.Selected;
  Result := (mIndex >= 0) and (mIndex <= High(FRows));
  if Result then
  begin
    AFeature := FRows[mIndex].Feature;
  end;
end;

procedure TAtlasMainThreadPage.ShowOnly(AFeature: TAtlasFeature);
begin
  FFilterOn := True;
  FFilter := AFeature;
  FillSlow;
end;

procedure TAtlasMainThreadPage.ShowAllSlow;
begin
  FFilterOn := False;
  FillSlow;
end;

end.
