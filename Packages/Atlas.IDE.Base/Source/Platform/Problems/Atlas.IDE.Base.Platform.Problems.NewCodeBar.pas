/// <summary>Schalter „Nur neu“ in der Leiste des Fensters „Atlas-Prüfung“ mit Klappmenü der Basis.</summary>
/// <remarks>
/// Schalter „Nur neu“ in der Leiste des Fensters „Atlas-Prüfung“ (#2374), reine VCL: ein Umschalter (flacher
/// TSpeedButton mit eigener Gruppe, gedrückt = an) und daneben „▾“ mit dem Klappmenü der Basis (Nicht übertragene
/// Änderungen, Abzweig vom Hauptzweig, Letzte N Tage; die gewählte mit Häkchen). Ohne Versionsverwaltung ist der
/// Schalter gesperrt, sein Hinweis nennt den Grund; unter SVN ist im Menü „Abzweig vom Hauptzweig“ gesperrt. Was gilt
/// und warum, entscheidet TAtlasNewCodeSource; hier nur Anzeige und Ereignisse: OnSwitch nach einem Klick auf den
/// Schalter, OnBase mit uncommitted, branch oder days nach einer Wahl im Menü. Beide Knöpfe stehen nebeneinander in
/// einem Feld, damit sie in der fließenden Leiste zusammen umbrechen.</remarks>
unit Atlas.IDE.Base.Platform.Problems.NewCodeBar;

interface

uses
  System.SysUtils,
  System.Classes,
  System.Types,
  Vcl.Controls,
  Vcl.ExtCtrls,
  Vcl.Buttons,
  Vcl.Menus;

type
  TAtlasProblemsNewCodeBar = class(TPanel)
  private
    FSwitch: TSpeedButton;
    FBaseButton: TSpeedButton;
    FBaseMenu: TPopupMenu;
    FBaseItems: array[0..2] of TMenuItem;
    FUpdating: Boolean;
    FOnSwitch: TProc;
    FOnBase: TProc<string>;
    /// <summary>Umschalter geklickt: ruft OnSwitch.</summary>
    procedure SwitchClick(Sender: TObject);
    /// <summary>Pfeil geklickt: öffnet das Menü der Basis unter dem Knopf.</summary>
    procedure BaseButtonClick(Sender: TObject);
    /// <summary>Basis gewählt: reicht sie an OnBase.</summary>
    procedure BaseItemClick(Sender: TObject);
    /// <summary>AValue bei 96 dpi in Pixeln der Anzeige.</summary>
    function Scaled(AValue: Integer): Integer;
  public
    /// <summary>Feld mit beiden Knöpfen auf AParent; AGroupIndex: eigene Gruppe des Umschalters.</summary>
    constructor CreateIn(AOwner: TComponent; AParent: TWinControl; AGroupIndex, AButtonHeight: Integer);
    /// <summary>Stand zeigen: AOn gedrückt, ABase mit Häkchen, ADays im Menütext; AReason sperrt den Schalter
    /// (Grund im Hinweis), ABranchReason sperrt die Basis „Abzweig“.</summary>
    procedure ShowState(AOn: Boolean; const ABase: string; ADays: Integer; const AReason, ABranchReason: string);
    /// <summary>True, wenn der Schalter gedrückt ist.</summary>
    function SwitchedOn: Boolean;
    /// <summary>Umschalter geklickt.</summary>
    property OnSwitch: TProc read FOnSwitch write FOnSwitch;
    /// <summary>Basis gewählt, mit ihrer Kennung.</summary>
    property OnBase: TProc<string> read FOnBase write FOnBase;
  end;

implementation

uses
  Winapi.Windows,
  Atlas.IDE.Base.Platform.Problems.Texts;

const
  /// <summary>Breiten bei 96 dpi: Umschalter (Text plus 32 am längeren von „Nur neu“ und „New only“) und „▾“.</summary>
  cSwitchWidth = 90;
  cBaseWidth = 18;
  /// <summary>Werte von problems.newCode.base in der Reihenfolge des Menüs.</summary>
  cBases: array[0..2] of string = ('uncommitted', 'branch', 'days');
  cBranchIndex = 1;
  cDaysIndex = 2;
  cEyeMark = '◉';
  cDropMark = '▾';

{ TAtlasProblemsNewCodeBar }

function TAtlasProblemsNewCodeBar.Scaled(AValue: Integer): Integer;
begin
  Result := MulDiv(AValue, CurrentPPI, 96);
end;

constructor TAtlasProblemsNewCodeBar.CreateIn(AOwner: TComponent; AParent: TWinControl;
  AGroupIndex, AButtonHeight: Integer);
var
  mIndex: Integer;
begin
  inherited Create(AOwner);
  Parent := AParent;
  BevelOuter := bvNone;
  ShowCaption := False;
  ParentBackground := True;
  AlignWithMargins := True;
  Height := Scaled(AButtonHeight);
  Width := Scaled(cSwitchWidth + cBaseWidth);
  FSwitch := TSpeedButton.Create(Self);
  FSwitch.Parent := Self;
  FSwitch.SetBounds(0, 0, Scaled(cSwitchWidth), Height);
  FSwitch.Flat := True;
  FSwitch.GroupIndex := AGroupIndex;
  FSwitch.AllowAllUp := True;
  FSwitch.Caption := cEyeMark + ' ' + TAtlasProblemsStrings.Text(TAtlasProblemsTextId.NewCodeSwitch);
  FSwitch.ShowHint := True;
  FSwitch.OnClick := SwitchClick;
  FBaseButton := TSpeedButton.Create(Self);
  FBaseButton.Parent := Self;
  FBaseButton.SetBounds(FSwitch.Width, 0, Scaled(cBaseWidth), Height);
  FBaseButton.Flat := True;
  FBaseButton.Caption := cDropMark;
  FBaseButton.Hint := TAtlasProblemsStrings.Text(TAtlasProblemsTextId.NewCodeBaseHint);
  FBaseButton.ShowHint := True;
  FBaseButton.OnClick := BaseButtonClick;
  FBaseMenu := TPopupMenu.Create(Self);
  for mIndex := 0 to High(FBaseItems) do
  begin
    FBaseItems[mIndex] := TMenuItem.Create(FBaseMenu);
    FBaseItems[mIndex].Tag := mIndex;
    FBaseItems[mIndex].RadioItem := True;
    FBaseItems[mIndex].OnClick := BaseItemClick;
    FBaseMenu.Items.Add(FBaseItems[mIndex]);
  end;
  FBaseItems[0].Caption := TAtlasProblemsStrings.Text(TAtlasProblemsTextId.NewCodeMenuUncommitted);
  FBaseItems[cBranchIndex].Caption := TAtlasProblemsStrings.Text(TAtlasProblemsTextId.NewCodeMenuBranch);
end;

procedure TAtlasProblemsNewCodeBar.ShowState(AOn: Boolean; const ABase: string; ADays: Integer;
  const AReason, ABranchReason: string);
var
  mIndex: Integer;
begin
  FUpdating := True;
  try
    FSwitch.Down := AOn;
  finally
    FUpdating := False;
  end;
  FSwitch.Enabled := AReason = '';
  FSwitch.Hint := TAtlasProblemsStrings.Text(TAtlasProblemsTextId.NewCodeSwitchHint);
  if AReason <> '' then
  begin
    FSwitch.Hint := AReason;
  end;
  FBaseButton.Enabled := AReason = '';
  for mIndex := 0 to High(FBaseItems) do
  begin
    FBaseItems[mIndex].Checked := SameText(ABase, cBases[mIndex]);
  end;
  FBaseItems[cBranchIndex].Enabled := ABranchReason = '';
  FBaseItems[cDaysIndex].Caption := TAtlasProblemsStrings.Fmt(TAtlasProblemsTextId.NewCodeMenuDays, [ADays]);
end;

function TAtlasProblemsNewCodeBar.SwitchedOn: Boolean;
begin
  Result := FSwitch.Down;
end;

procedure TAtlasProblemsNewCodeBar.SwitchClick(Sender: TObject);
begin
  if not FUpdating and Assigned(FOnSwitch) then
  begin
    FOnSwitch();
  end;
end;

procedure TAtlasProblemsNewCodeBar.BaseButtonClick(Sender: TObject);
var
  mPoint: TPoint;
begin
  mPoint := FBaseButton.ClientToScreen(Point(0, FBaseButton.Height));
  FBaseMenu.Popup(mPoint.X, mPoint.Y);
end;

procedure TAtlasProblemsNewCodeBar.BaseItemClick(Sender: TObject);
begin
  if Assigned(FOnBase) then
  begin
    FOnBase(cBases[TMenuItem(Sender).Tag]);
  end;
end;

end.
