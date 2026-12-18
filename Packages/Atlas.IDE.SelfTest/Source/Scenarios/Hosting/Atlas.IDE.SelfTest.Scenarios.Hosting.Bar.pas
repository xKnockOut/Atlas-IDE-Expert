/// <summary>Obere Leisten des Fensters „Atlas-Selbsttest“: Meldungszeile, Befehlszeile und Filterzeile.</summary>
/// <remarks>
/// Obere Leisten des Fensters „Atlas-Selbsttest“ (#3638), aufgebaut wie die des Fensters Atlas-Tests: die Meldungszeile
/// (nur wenn Atlas nicht bereit ist), die Befehlszeile („Alle ausführen“, „Fehlgeschlagene ausführen“, „Ausgewählte
/// ausführen“, „Bericht speichern …“, während eines Laufs „Anhalten“) und die Filterzeile (Szenariensatz, „Nur
/// fehlgeschlagene“, Suche). Beide Zeilen sind Fließzeilen und brechen bei schmalem Fenster um. Die Steuerelemente
/// gehören dem Frame.</remarks>
unit Atlas.IDE.SelfTest.Scenarios.Hosting.Bar;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.Controls,
  Vcl.StdCtrls,
  Vcl.ExtCtrls,
  Atlas.IDE.SelfTest.Scenarios.Hosting.Measure,
  Atlas.IDE.SelfTest.Scenarios.Hosting.Texts,
  Atlas.IDE.SelfTest.Scenarios.Hosting.Tree,
  Atlas.IDE.SelfTest.Scenarios.Hosting.View,
  Atlas.Vcl.Controls.FilterBar,
  Atlas.Vcl.Controls.WrapLabel;

type
  /// <summary>Steuerelemente der oberen Leisten; Flows sind die beiden Fließzeilen.</summary>
  TAtlasSelfTestBarParts = record
    Message: TAtlasWrapLabel;
    Flows: TArray<TWinControl>;
    RunAll: TButton;
    RunFailed: TButton;
    RunSelected: TButton;
    SaveReport: TButton;
    Stop: TButton;
    SetBox: TComboBox;
    OnlyFailed: TCheckBox;
    SearchBar: TAtlasFilterBar;
    Search: TEdit;
  end;

  TAtlasSelfTestBar = class(TComponent)
  private
    FFrame: TWinControl;
    FMeasure: TAtlasSelfTestMeasure;
    FParts: TAtlasSelfTestBarParts;
    FHandlers: TAtlasSelfTestHandlers;
    FOnFilter: TProc;
    function NewFlow(ATop: Integer): TFlowPanel;
    function NewButton(AParent: TWinControl; AId: TAtlasSelfTestHostingTextId): TButton;
    /// <summary>Baut die Meldungszeile (zunächst ausgeblendet) als oberste Zeile.</summary>
    procedure BuildMessage;
    /// <summary>Baut die Befehlszeile ab ATop („Anhalten“ zunächst ausgeblendet); Ergebnis: ihre Unterkante.</summary>
    function BuildCommandRow(ATop: Integer): Integer;
    /// <summary>Baut die Filterzeile ab ATop: Auswahl des Satzes, „Nur fehlgeschlagene“ und Suchfeld.</summary>
    procedure BuildFilterRow(ATop: Integer);
    /// <summary>Klick auf einen Befehlsknopf: ruft den passenden Handler.</summary>
    procedure ButtonClick(Sender: TObject);
    /// <summary>Anderer Satz gewählt: meldet seinen Index an OnSet.</summary>
    procedure SetChange(Sender: TObject);
    /// <summary>„Nur fehlgeschlagene“ oder Suchtext geändert: meldet es an den Frame.</summary>
    procedure FilterChange(Sender: TObject);
    /// <summary>Lesefunktion von OnlyFailed.</summary>
    function GetOnlyFailed: Boolean;
    /// <summary>Lesefunktion von SearchText (ohne Leerraum am Rand).</summary>
    function GetSearchText: string;
  public
    /// <summary>Baut die Leisten als oberste Teile von AFrame (in dieser Reihenfolge, damit Tab-Reihenfolge und
    /// Ausrichtung stimmen).</summary>
    constructor Create(AFrame: TWinControl; AMeasure: TAtlasSelfTestMeasure); reintroduce;
    /// <summary>Methodenreferenzen der Sitzung für Knöpfe und Satzwahl.</summary>
    procedure SetHandlers(const AHandlers: TAtlasSelfTestHandlers);
    /// <summary>Szenariensätze zur Wahl (Beschriftung mit Anzahl) und der gewählte; braucht ein Fenster.</summary>
    procedure FillSets(const ACaptions: TArray<string>; AIndex: Integer);
    /// <summary>Meldungszeile; leerer Text blendet sie aus.</summary>
    procedure SetMessage(const AText: string);
    /// <summary>Knöpfe sperren oder freigeben, „Anhalten“ nur während eines Laufs.</summary>
    procedure Apply(const AButtons: TAtlasSelfTestButtons);
    /// <summary>Farbe der Meldung nach einem Themenwechsel neu setzen.</summary>
    procedure ThemeChanged;
    /// <summary>Die Steuerelemente der Leisten (Knöpfe, Filter, Meldung).</summary>
    property Parts: TAtlasSelfTestBarParts read FParts;
    /// <summary>Ist „Nur fehlgeschlagene“ angekreuzt?</summary>
    property OnlyFailed: Boolean read GetOnlyFailed;
    /// <summary>Suchtext ohne Leerraum an den Rändern.</summary>
    property SearchText: string read GetSearchText;
    /// <summary>Ein Filter hat sich geändert (Haken oder Suchtext).</summary>
    property OnFilter: TProc read FOnFilter write FOnFilter;
  end;

implementation

uses
  Atlas.IDE.SelfTest.Scenarios.Hosting.Layout,
  Atlas.Plugin.Calls.Optional,
  Atlas.Plugin.Style.Signal,
  Atlas.Vcl.Theme.Service;

type
  TId = TAtlasSelfTestHostingTextId;

{ TAtlasSelfTestBar }

constructor TAtlasSelfTestBar.Create(AFrame: TWinControl; AMeasure: TAtlasSelfTestMeasure);
var
  mTop: Integer;
begin
  inherited Create(AFrame);
  FFrame := AFrame;
  FMeasure := AMeasure;
  BuildMessage;
  mTop := BuildCommandRow(0);
  BuildFilterRow(mTop);
end;

/// <summary>Fließende Leiste (alTop, wächst mit Umbrüchen): Knöpfe und Filter brechen bei schmalem Fenster in weitere
/// Zeilen um, statt sich zu überdecken.</summary>
function TAtlasSelfTestBar.NewFlow(ATop: Integer): TFlowPanel;
begin
  // alTop: Top vor Align und Parent, sonst vertauscht die VCL die Reihenfolge.
  Result := TFlowPanel.Create(FFrame);
  Result.Top := ATop;
  Result.BevelOuter := bvNone;
  Result.ShowCaption := False;
  Result.AutoWrap := True;
  Result.AutoSize := True;
  Result.Align := alTop;
  Result.Parent := FFrame;
  FParts.Flows := FParts.Flows + [Result];
end;

/// <summary>Knopf mit dem Text AId; die Breite folgt dem längeren der beiden Sprachen.</summary>
function TAtlasSelfTestBar.NewButton(AParent: TWinControl; AId: TAtlasSelfTestHostingTextId): TButton;
begin
  Result := TButton.Create(FFrame);
  Result.Caption := TAtlasSelfTestHostingTexts.Text(AId);
  Result.AlignWithMargins := True;
  Result.SetBounds(0, 0, FMeasure.ButtonWidth(AId), FMeasure.Scaled(TAtlasSelfTestLayout.cButtonHeight));
  Result.OnClick := ButtonClick;
  Result.Parent := AParent;
end;

procedure TAtlasSelfTestBar.BuildMessage;
var
  mGap: Integer;
begin
  mGap := FMeasure.Scaled(TAtlasSelfTestLayout.cGap);
  FParts.Message := TAtlasWrapLabel.Create(FFrame);
  FParts.Message.AlignWithMargins := True;
  FParts.Message.Margins.SetBounds(mGap, mGap div 2, mGap, mGap div 2);
  FParts.Message.Align := alTop;
  FParts.Message.Visible := False;
  FParts.Message.Parent := FFrame;
end;

function TAtlasSelfTestBar.BuildCommandRow(ATop: Integer): Integer;
var
  mBar: TFlowPanel;
begin
  mBar := NewFlow(ATop);
  FParts.RunAll := NewButton(mBar, TId.RunAll);
  FParts.RunFailed := NewButton(mBar, TId.RunFailed);
  FParts.RunSelected := NewButton(mBar, TId.RunSelected);
  FParts.SaveReport := NewButton(mBar, TId.SaveReport);
  FParts.Stop := NewButton(mBar, TId.Stop);
  // Nur während eines Laufs.
  FParts.Stop.Visible := False;
  Result := mBar.Top + mBar.Height;
end;

procedure TAtlasSelfTestBar.BuildFilterRow(ATop: Integer);
var
  mBar: TFlowPanel;
begin
  mBar := NewFlow(ATop);
  FParts.SetBox := TComboBox.Create(FFrame);
  FParts.SetBox.Style := csDropDownList;
  FParts.SetBox.AlignWithMargins := True;
  FParts.SetBox.Width := FMeasure.Scaled(TAtlasSelfTestLayout.cSetWidth);
  FParts.SetBox.OnChange := SetChange;
  FParts.SetBox.Parent := mBar;
  FParts.OnlyFailed := TCheckBox.Create(FFrame);
  FParts.OnlyFailed.Caption := TAtlasSelfTestHostingTexts.Text(TId.OnlyFailed);
  FParts.OnlyFailed.AlignWithMargins := True;
  // Breite nach dem Text, sonst läuft die Beschriftung in das Suchfeld.
  FParts.OnlyFailed.SetBounds(0, 0, FMeasure.TextWidth(FParts.OnlyFailed.Caption) +
    FMeasure.Scaled(TAtlasSelfTestLayout.cCheckPadding), FMeasure.Scaled(TAtlasSelfTestLayout.cButtonHeight));
  FParts.OnlyFailed.OnClick := FilterChange;
  FParts.OnlyFailed.Parent := mBar;
  FParts.SearchBar := TAtlasFilterBar.Create(FFrame);
  FParts.SearchBar.SetBounds(0, 0, FMeasure.Scaled(TAtlasSelfTestLayout.cSearchWidth),
    FMeasure.Scaled(TAtlasSelfTestLayout.cButtonHeight));
  FParts.SearchBar.Delay := 0;
  FParts.SearchBar.OnFilter := FilterChange;
  FParts.SearchBar.Parent := mBar;
  FParts.Search := FParts.SearchBar.Edit;
  FParts.Search.AlignWithMargins := False;
  FParts.Search.TextHint := TAtlasSelfTestHostingTexts.Text(TId.SearchHint);
end;

procedure TAtlasSelfTestBar.SetHandlers(const AHandlers: TAtlasSelfTestHandlers);
begin
  FHandlers := AHandlers;
end;

procedure TAtlasSelfTestBar.ButtonClick(Sender: TObject);
begin
  if Sender = FParts.RunAll then
  begin
    TAtlasCalls.Call(FHandlers.OnRunAll);
  end
  else if Sender = FParts.RunFailed then
  begin
    TAtlasCalls.Call(FHandlers.OnRunFailed);
  end
  else if Sender = FParts.RunSelected then
  begin
    TAtlasCalls.Call(FHandlers.OnRunSelected);
  end
  else if Sender = FParts.SaveReport then
  begin
    TAtlasCalls.Call(FHandlers.OnSaveReport);
  end
  else if Sender = FParts.Stop then
  begin
    TAtlasCalls.Call(FHandlers.OnStop);
  end;
end;

procedure TAtlasSelfTestBar.SetChange(Sender: TObject);
begin
  if Assigned(FHandlers.OnSet) then
  begin
    FHandlers.OnSet(FParts.SetBox.ItemIndex);
  end;
end;

procedure TAtlasSelfTestBar.FilterChange(Sender: TObject);
begin
  TAtlasCalls.Call(FOnFilter);
end;

function TAtlasSelfTestBar.GetOnlyFailed: Boolean;
begin
  Result := FParts.OnlyFailed.Checked;
end;

function TAtlasSelfTestBar.GetSearchText: string;
begin
  Result := Trim(FParts.Search.Text);
end;

procedure TAtlasSelfTestBar.FillSets(const ACaptions: TArray<string>; AIndex: Integer);
var
  mCaption: string;
begin
  FParts.SetBox.HandleNeeded;
  FParts.SetBox.Items.BeginUpdate;
  try
    FParts.SetBox.Items.Clear;
    for mCaption in ACaptions do
    begin
      FParts.SetBox.Items.Add(mCaption);
    end;
  finally
    FParts.SetBox.Items.EndUpdate;
  end;
  FParts.SetBox.ItemIndex := AIndex;
  FParts.SetBox.Enabled := Length(ACaptions) > 0;
end;

procedure TAtlasSelfTestBar.SetMessage(const AText: string);
begin
  FParts.Message.Caption := AText;
  FParts.Message.StyleElements := FParts.Message.StyleElements - [seFont];
  FParts.Message.Font.Color := TAtlasUiTheme.TextColor(TAtlasSignalKind.Warn);
  FParts.Message.Visible := AText <> '';
end;

procedure TAtlasSelfTestBar.Apply(const AButtons: TAtlasSelfTestButtons);
begin
  FParts.RunAll.Enabled := AButtons.RunAll;
  FParts.RunFailed.Enabled := AButtons.RunFailed;
  FParts.RunSelected.Enabled := AButtons.RunSelected;
  FParts.SaveReport.Enabled := AButtons.SaveReport;
  FParts.Stop.Visible := AButtons.Stop;
end;

procedure TAtlasSelfTestBar.ThemeChanged;
begin
  if FParts.Message.Visible then
  begin
    FParts.Message.Font.Color := TAtlasUiTheme.TextColor(TAtlasSignalKind.Warn);
  end;
end;

end.
