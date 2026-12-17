/// <summary>Anordnung des Dialogs „Projektaufgaben einrichten“: unterer Block und Mindesthöhe.</summary>
/// <remarks>
/// Anordnung des Dialogs „Projektaufgaben einrichten“ (#2298), aus TAtlasTaskSetupDialog herausgelöst: der untere
/// Block (Fließzeilen mit Gruppen aus Beschriftung und Auswahlliste, Knöpfe, Vorschau) und die Mindesthöhe.
/// - Kein AutoSize am Block und an den Gruppen: Ohne sichtbares Fenster rechnet die VCL deren Höhe erst nach dem
///   Ausrichten des Formulars bzw. nach ScaleForPPI nicht nach; der Block ragte unten hinaus, Labels aus ihrer
///   Gruppe. FitBottom und FitField setzen die Maße aus den tatsächlichen Höhen.
/// - UpdateMinHeight lässt der Liste immer cListMinHeight, bei jeder Breite (Zeilen brechen um) und mit Vorschau.
/// </remarks>
unit Atlas.IDE.Build.Tasks.Hosting.SetupLayout;

interface

uses
  System.Classes,
  Vcl.Controls,
  Vcl.Forms,
  Vcl.StdCtrls,
  Vcl.ExtCtrls;

type
  TAtlasTaskSetupLayout = class(TComponent)
  public const
    /// <summary>Mindesthöhe der Liste, logische Pixel.</summary>
    cListMinHeight = 100;
    /// <summary>Rand der Steuerelemente in Fließzeilen (R-RASTER-03), logische Pixel.</summary>
    cFlowMargin = 3;
    /// <summary>Platz für das Kästchen vor dem Text eines TCheckBox, logische Pixel.</summary>
    cCheckBoxExtra = 24;
  private
    FForm: TForm;
    FBottom: TPanel;
    FFields: TArray<TPanel>;
    /// <summary>AValue96 (logische Pixel) in Gerätepixeln des Formulars.</summary>
    function Scaled(AValue96: Integer): Integer;
  public
    /// <summary>Anordnung für AForm; AForm besitzt sie und alles, was sie anlegt.</summary>
    constructor CreateFor(AForm: TForm);
    /// <summary>Unteren Block (alBottom) anlegen.</summary>
    procedure BuildBottom;
    /// <summary>Oberkante unter dem bisher Untersten im unteren Block (alTop ordnet nach Top).</summary>
    function BottomTop: Integer;
    /// <summary>Fließzeile im unteren Block, unter allem bisher darin.</summary>
    function NewFlow: TFlowPanel;
    /// <summary>Beschriftung ACaption und Auswahlliste (Breite AWidth96) als Gruppe, die zusammen umbricht.</summary>
    function NewField(AFlow: TFlowPanel; const ACaption: string; AWidth96: Integer): TComboBox;
    /// <summary>Gruppe aus Beschriftung und Auswahlliste nach den tatsächlichen Maßen anordnen.</summary>
    procedure FitField(AGroup: TPanel);
    /// <summary>Alle Gruppen anordnen, danach FitBottom.</summary>
    procedure FitFields;
    /// <summary>Höhe des unteren Blocks aus den tatsächlichen Höhen seiner sichtbaren Zeilen samt Rändern.</summary>
    procedure FitBottom;
    /// <summary>Mindesthöhe des Formulars so, dass AList (alClient, nimmt die Restfläche) cListMinHeight behält;
    /// ohne AList nichts.</summary>
    procedure UpdateMinHeight(AList: TControl);
    /// <summary>AControl und allen Steuerelementen darin ein Fenster geben (der Parent hat schon eins).</summary>
    class procedure RealizeTree(AControl: TWinControl); static;
    /// <summary>Unterer Block mit Auswahlzeilen, Knöpfen und Vorschau.</summary>
    property Bottom: TPanel read FBottom;
  end;

implementation

uses
  System.Math,
  Atlas.Plugin.Style.Scaling,
  Atlas.Vcl.Forms.Dialog;

{ TAtlasTaskSetupLayout }

constructor TAtlasTaskSetupLayout.CreateFor(AForm: TForm);
begin
  inherited Create(AForm);
  FForm := AForm;
end;

function TAtlasTaskSetupLayout.Scaled(AValue96: Integer): Integer;
begin
  Result := TAtlasScaling.ToDevice(AValue96, FForm.CurrentPPI);
end;

procedure TAtlasTaskSetupLayout.BuildBottom;
begin
  FBottom := TPanel.Create(FForm);
  FBottom.BevelOuter := bvNone;
  FBottom.Caption := '';
  FBottom.ShowCaption := False;
  FBottom.Align := alBottom;
  // Kein AutoSize: Ohne sichtbares Fenster wächst der Block erst, nachdem das Formular ausgerichtet ist, und
  // ragt dann unten hinaus. FitBottom setzt die Höhe selbst.
  FBottom.Parent := FForm;
end;

function TAtlasTaskSetupLayout.BottomTop: Integer;
var
  mIndex: Integer;
begin
  Result := 0;
  for mIndex := 0 to FBottom.ControlCount - 1 do
  begin
    Result := Max(Result, FBottom.Controls[mIndex].Top + FBottom.Controls[mIndex].Height + 1);
  end;
end;

function TAtlasTaskSetupLayout.NewFlow: TFlowPanel;
begin
  Result := TFlowPanel.Create(FForm);
  // Lage vor Align und Parent: alTop ordnet nach Top.
  Result.Top := BottomTop;
  Result.BevelOuter := bvNone;
  Result.Caption := '';
  Result.ShowCaption := False;
  Result.AutoWrap := True;
  Result.AutoSize := True;
  Result.AlignWithMargins := True;
  // Die Steuerelemente tragen selbst cFlowMargin; zusammen ergibt das cRowGap zum Fensterrand.
  Result.Margins.SetBounds(Scaled(TAtlasDialog.cRowGap - cFlowMargin), 0, Scaled(TAtlasDialog.cRowGap - cFlowMargin),
    0);
  Result.Align := alTop;
  Result.Parent := FBottom;
end;

function TAtlasTaskSetupLayout.NewField(AFlow: TFlowPanel; const ACaption: string; AWidth96: Integer): TComboBox;
var
  mGroup: TPanel;
  mLabel: TLabel;
begin
  mGroup := TPanel.Create(FForm);
  mGroup.BevelOuter := bvNone;
  mGroup.Caption := '';
  mGroup.ShowCaption := False;
  mGroup.AlignWithMargins := True;
  mGroup.Margins.SetBounds(Scaled(cFlowMargin), Scaled(cFlowMargin), Scaled(cFlowMargin), Scaled(cFlowMargin));
  // Kein AutoSize: Nach ScaleForPPI wuchs das Label (neue Schrift), das Panel blieb bei der alten Höhe. FitField
  // setzt Größe und Lage aus den tatsächlichen Maßen.
  mGroup.Parent := AFlow;
  mLabel := TLabel.Create(FForm);
  mLabel.Parent := mGroup;
  mLabel.Caption := ACaption;
  mLabel.Left := 0;
  Result := TComboBox.Create(FForm);
  Result.Parent := mGroup;
  Result.Style := csDropDownList;
  Result.Width := Scaled(AWidth96);
  FFields := FFields + [mGroup];
  FitField(mGroup);
end;

procedure TAtlasTaskSetupLayout.FitField(AGroup: TPanel);
var
  mLabel, mCombo: TControl;
begin
  if AGroup.ControlCount < 2 then
  begin
    Exit;
  end;
  mLabel := AGroup.Controls[0];
  mCombo := AGroup.Controls[1];
  mCombo.Left := mLabel.Left + mLabel.Width + Scaled(TAtlasDialog.cRowGap);
  mCombo.Top := 0;
  AGroup.SetBounds(AGroup.Left, AGroup.Top, mCombo.Left + mCombo.Width, Max(mCombo.Height, mLabel.Height));
  // Beschriftung senkrecht mittig zur Auswahlliste.
  mLabel.Top := (AGroup.Height - mLabel.Height) div 2;
end;

procedure TAtlasTaskSetupLayout.FitFields;
var
  mGroup: TPanel;
begin
  for mGroup in FFields do
  begin
    FitField(mGroup);
  end;
  FitBottom;
end;

procedure TAtlasTaskSetupLayout.FitBottom;
var
  mIndex, mHeight: Integer;
  mControl: TControl;
begin
  if FBottom = nil then
  begin
    Exit;
  end;
  mHeight := 0;
  for mIndex := 0 to FBottom.ControlCount - 1 do
  begin
    mControl := FBottom.Controls[mIndex];
    if mControl.Visible then
    begin
      Inc(mHeight, mControl.Margins.Top + mControl.Height + mControl.Margins.Bottom);
    end;
  end;
  if FBottom.Height <> mHeight then
  begin
    // Richtet das Formular neu aus: Die Liste gibt die Höhe ab bzw. bekommt sie.
    FBottom.Height := mHeight;
  end;
end;

procedure TAtlasTaskSetupLayout.UpdateMinHeight(AList: TControl);
var
  mNeeded: Integer;
begin
  if (AList = nil) or (FBottom = nil) or not FForm.HandleAllocated then
  begin
    Exit;
  end;
  // Alles außer der Liste plus ihre Mindesthöhe; bei schmalem Fenster brechen die Zeilen um und brauchen mehr.
  mNeeded := FForm.Height - AList.Height + Scaled(cListMinHeight);
  if FForm.Constraints.MinHeight <> mNeeded then
  begin
    FForm.Constraints.MinHeight := mNeeded;
  end;
end;

class procedure TAtlasTaskSetupLayout.RealizeTree(AControl: TWinControl);
var
  mIndex: Integer;
begin
  AControl.HandleNeeded;
  for mIndex := 0 to AControl.ControlCount - 1 do
  begin
    if AControl.Controls[mIndex] is TWinControl then
    begin
      RealizeTree(TWinControl(AControl.Controls[mIndex]));
    end;
  end;
end;

end.
