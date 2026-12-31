/// <summary>Unterer Teil des Fensters „Atlas-Tests“: Reiter „Einzelheiten“ und „Protokoll“ über einer Liste.</summary>
/// <remarks>
/// Unterer Teil des Fensters „Atlas-Tests“ (#1776, #2168), reine VCL: Reiter
/// „Einzelheiten“ (Meldung, erwartet, erhalten, Stacktrace) und „Protokoll (n)“
/// (Zeilen des Tests aus Atlas.IDE.Tests.Testing.Internals.Log) über einer Liste. Zeilen mit
/// Fundstelle öffnen sich per Doppelklick bzw. Enter; „Kopieren“ und Strg+C
/// legen das ganze Protokoll in die Zwischenablage. Ohne tests.log gibt es den
/// Reiter „Protokoll“ nicht. Die Reiter brauchen ein Fenster: gefüllt wird mit
/// Fill, sobald der Frame eins hat.</remarks>
unit Atlas.IDE.Tests.Testing.Hosting.ExplorerDetails;

interface

uses
  Winapi.Windows,
  System.SysUtils,
  System.Classes,
  Vcl.Controls,
  Vcl.StdCtrls,
  Vcl.ExtCtrls,
  Vcl.ComCtrls,
  Vcl.Forms,
  Atlas.Text.TestSeam,
  Atlas.IDE.Tests.Testing.Contract.Explorer;

type
  TAtlasTestsExplorerDetails = class(TComponent)
  private
    FFrame: TCustomFrame;
    FPanel: TPanel;
    FTabs: TTabControl;
    FList: TListBox;
    FCopy: TButton;
    FPin: TButton;
    FPinOffered: Boolean;
    FDetailLines: TArray<TAtlasTestStackLine>;
    FLogLines: TArray<TAtlasTestStackLine>;
    FLogCount: Integer;
    FLogEnabled: Boolean;
    FOnOpenLine: TProc<string, Integer>;
    FOnPin: TProc;
    /// <summary>AValue (bei 96 dpi) auf die aktuelle Auflösung des Frames umrechnen.</summary>
    function Scaled96(AValue: Integer): Integer;
    /// <summary>Ist der Reiter „Protokoll“ gewählt?</summary>
    function ShowsLog: Boolean;
    /// <summary>Zeilen des gewählten Reiters.</summary>
    function Shown: TArray<TAtlasTestStackLine>;
    /// <summary>Reiter „Einzelheiten“ und „Protokoll (n)“ neu setzen; die Wahl bleibt, soweit es den Reiter noch
    /// gibt.</summary>
    procedure FillTabs;
    /// <summary>Liste mit den Zeilen des gewählten Reiters füllen.</summary>
    procedure FillList;
    /// <summary>Wechsel des Reiters: Liste neu füllen.</summary>
    procedure TabChange(Sender: TObject);
    /// <summary>Doppelklick: Fundstelle der Zeile öffnen.</summary>
    procedure ListDblClick(Sender: TObject);
    /// <summary>Enter öffnet die Fundstelle der Zeile; Strg+C kopiert das Protokoll.</summary>
    procedure ListKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    /// <summary>Ganzes Protokoll in die Zwischenablage kopieren.</summary>
    procedure CopyClick(Sender: TObject);
    /// <summary>Knopf „Als [TestCase] übernehmen“: OnPin melden.</summary>
    procedure PinClick(Sender: TObject);
    /// <summary>Fundstelle der gewählten Zeile über OnOpenLine öffnen; Zeilen ohne Datei nicht.</summary>
    procedure OpenLine;
  public
    /// <summary>Teil unten auf AFrame anlegen (alBottom, AHeight in 96 dpi).</summary>
    constructor Create(AFrame: TCustomFrame; AHeight: Integer); reintroduce;
    /// <summary>Einzelheiten zum gewählten Test.</summary>
    procedure SetDetails(const ALines: TArray<TAtlasTestStackLine>);
    /// <summary>Protokoll zum gewählten Test mit der Zahl ACount für den Reiter; AEnabled False = kein Reiter.
    /// </summary>
    procedure SetLog(const ALines: TArray<TAtlasTestStackLine>; ACount: Integer; AEnabled: Boolean);
    /// <summary>Knopf „Als [TestCase] übernehmen“ (#2629) zeigen bzw. verstecken; gezeigt wird er nur auf dem Reiter
    /// „Einzelheiten“.</summary>
    procedure SetPinCase(AOffered: Boolean);
    /// <summary>Reiter und Liste füllen (braucht ein Fenster).</summary>
    procedure Fill;
    /// <summary>Text des Protokolls für die Zwischenablage.</summary>
    function LogText: string;
    /// <summary>Fläche der Einzelheiten.</summary>
    property Panel: TPanel read FPanel;
    /// <summary>Liste der Zeilen (für Tests).</summary>
    [TestSeam]
    property List: TListBox read FList;
    /// <summary>Reiter „Einzelheiten“ und „Protokoll“ (für Tests).</summary>
    [TestSeam]
    property Tabs: TTabControl read FTabs;
    /// <summary>Fundstelle einer Zeile öffnen (Datei und Zeile).</summary>
    property OnOpenLine: TProc<string, Integer> read FOnOpenLine write FOnOpenLine;
    /// <summary>Knopf „Als [TestCase] übernehmen“ gedrückt (#2629).</summary>
    property OnPin: TProc read FOnPin write FOnPin;
  end;

implementation

uses
  Vcl.Clipbrd,
  Atlas.Vcl.Controls.ListBox,
  Atlas.IDE.Tests.Testing.Hosting.Texts;

const
  cBasePpi = 96;
  cGap = 6;
  cCopyHeight = 28;
  cCopyWidth = 110;
  cPinWidth = 200;
  /// <summary>Index der Reiter.</summary>
  cDetailsTab = 0;
  cLogTab = 1;

{ TAtlasTestsExplorerDetails }

constructor TAtlasTestsExplorerDetails.Create(AFrame: TCustomFrame; AHeight: Integer);
var
  mStrip: TPanel;
begin
  inherited Create(AFrame);
  FFrame := AFrame;
  FPanel := TPanel.Create(FFrame);
  FPanel.Height := Scaled96(AHeight);
  FPanel.BevelOuter := bvNone;
  FPanel.Align := alBottom;
  FPanel.Parent := FFrame;
  mStrip := TPanel.Create(FFrame);
  mStrip.Height := Scaled96(cCopyHeight + cGap);
  mStrip.BevelOuter := bvNone;
  mStrip.Align := alBottom;
  mStrip.Parent := FPanel;
  FCopy := TButton.Create(FFrame);
  FCopy.Caption := TAtlasTestsHostingTexts.Text(TAtlasTestsHostingTextId.ExplorerLogCopy);
  FCopy.SetBounds(Scaled96(cGap), Scaled96(cGap) div 2, Scaled96(cCopyWidth), Scaled96(cCopyHeight));
  FCopy.OnClick := CopyClick;
  FCopy.Visible := False;
  FCopy.Parent := mStrip;
  FPin := TButton.Create(FFrame);
  FPin.Caption := TAtlasTestsHostingTexts.Text(TAtlasTestsHostingTextId.ExplorerPinCase);
  FPin.SetBounds(Scaled96(cGap), Scaled96(cGap) div 2, Scaled96(cPinWidth), Scaled96(cCopyHeight));
  FPin.OnClick := PinClick;
  FPin.Visible := False;
  FPin.Parent := mStrip;
  FTabs := TTabControl.Create(FFrame);
  FTabs.Align := alClient;
  FTabs.OnChange := TabChange;
  FTabs.Parent := FPanel;
  FList := TAtlasListBox.Create(FFrame);
  FList.Align := alClient;
  FList.OnDblClick := ListDblClick;
  FList.OnKeyDown := ListKeyDown;
  FList.Parent := FTabs;
end;

function TAtlasTestsExplorerDetails.Scaled96(AValue: Integer): Integer;
begin
  Result := MulDiv(AValue, FFrame.CurrentPPI, cBasePpi);
end;

function TAtlasTestsExplorerDetails.ShowsLog: Boolean;
begin
  Result := FLogEnabled and FTabs.HandleAllocated and (FTabs.TabIndex = cLogTab);
end;

function TAtlasTestsExplorerDetails.Shown: TArray<TAtlasTestStackLine>;
begin
  Result := FDetailLines;
  if ShowsLog then
  begin
    Result := FLogLines;
  end;
end;

procedure TAtlasTestsExplorerDetails.FillTabs;
var
  mIndex: Integer;
begin
  FTabs.HandleNeeded;
  mIndex := FTabs.TabIndex;
  FTabs.Tabs.BeginUpdate;
  try
    FTabs.Tabs.Clear;
    FTabs.Tabs.Add(TAtlasTestsHostingTexts.Text(TAtlasTestsHostingTextId.ExplorerDetailsTab));
    if FLogEnabled then
    begin
      FTabs.Tabs.Add(TAtlasTestsHostingTexts.Fmt(TAtlasTestsHostingTextId.ExplorerLogTab, [FLogCount]));
    end;
  finally
    FTabs.Tabs.EndUpdate;
  end;
  if (mIndex < 0) or (mIndex >= FTabs.Tabs.Count) then
  begin
    mIndex := cDetailsTab;
  end;
  FTabs.TabIndex := mIndex;
end;

procedure TAtlasTestsExplorerDetails.FillList;
var
  mLine: TAtlasTestStackLine;
begin
  FList.HandleNeeded;
  FList.Items.BeginUpdate;
  try
    FList.Items.Clear;
    for mLine in Shown do
    begin
      FList.Items.Add(mLine.Text);
    end;
  finally
    FList.Items.EndUpdate;
  end;
  FCopy.Visible := ShowsLog;
  FPin.Visible := FPinOffered and not ShowsLog;
end;

procedure TAtlasTestsExplorerDetails.TabChange(Sender: TObject);
begin
  FillList;
end;

procedure TAtlasTestsExplorerDetails.ListDblClick(Sender: TObject);
begin
  OpenLine;
end;

procedure TAtlasTestsExplorerDetails.ListKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if Key = VK_RETURN then
  begin
    Key := 0;
    OpenLine;
  end
  else if (Key = Ord('C')) and (Shift = [ssCtrl]) and ShowsLog then
  begin
    Key := 0;
    CopyClick(Sender);
  end;
end;

procedure TAtlasTestsExplorerDetails.CopyClick(Sender: TObject);
begin
  Clipboard.AsText := LogText;
end;

procedure TAtlasTestsExplorerDetails.PinClick(Sender: TObject);
begin
  if Assigned(FOnPin) then
  begin
    FOnPin();
  end;
end;

procedure TAtlasTestsExplorerDetails.SetPinCase(AOffered: Boolean);
begin
  FPinOffered := AOffered;
  FPin.Visible := FPinOffered and not ShowsLog;
end;

procedure TAtlasTestsExplorerDetails.OpenLine;
var
  mIndex: Integer;
  mLines: TArray<TAtlasTestStackLine>;
begin
  mIndex := FList.ItemIndex;
  mLines := Shown;
  if (mIndex < 0) or (mIndex > High(mLines)) or (mLines[mIndex].FileName = '') then
  begin
    Exit;
  end;
  if Assigned(FOnOpenLine) then
  begin
    FOnOpenLine(mLines[mIndex].FileName, mLines[mIndex].Line);
  end;
end;

procedure TAtlasTestsExplorerDetails.SetDetails(const ALines: TArray<TAtlasTestStackLine>);
begin
  FDetailLines := ALines;
  if FFrame.HandleAllocated then
  begin
    FillList;
  end;
end;

procedure TAtlasTestsExplorerDetails.SetLog(const ALines: TArray<TAtlasTestStackLine>; ACount: Integer;
  AEnabled: Boolean);
begin
  FLogLines := ALines;
  FLogCount := ACount;
  FLogEnabled := AEnabled;
  if FFrame.HandleAllocated then
  begin
    Fill;
  end;
end;

procedure TAtlasTestsExplorerDetails.Fill;
begin
  FillTabs;
  FillList;
end;

function TAtlasTestsExplorerDetails.LogText: string;
var
  mLine: TAtlasTestStackLine;
begin
  Result := '';
  for mLine in FLogLines do
  begin
    Result := Result + mLine.Text + sLineBreak;
  end;
end;

end.
