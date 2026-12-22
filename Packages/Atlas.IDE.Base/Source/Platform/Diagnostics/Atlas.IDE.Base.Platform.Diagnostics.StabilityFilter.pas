/// <summary>Filterzeile des Reiters „Stabilität“ (#4016): Zeitraum, Version und Ereignisart.</summary>
/// <remarks>
/// Drei Auswahllisten in einer Fließzeile, reine VCL; eine Auswahl wirkt sofort (OnChange). Die Listen werden erst mit
/// Fenster gefüllt (CreateWnd); bis dahin und danach führt die Zeile die gewählten Nummern selbst. Vorgabe: 30 Tage,
/// alle Versionen, alle Arten.</remarks>
unit Atlas.IDE.Base.Platform.Diagnostics.StabilityFilter;

interface

uses
  System.Classes,
  Vcl.StdCtrls,
  Vcl.ExtCtrls,
  Atlas.Text.Stability.Contract;

type
{$SCOPEDENUMS ON}
  /// <summary>Auswahllisten in ihrer Reihenfolge.</summary>
  TAtlasStabilityChoice = (Period, Version, Kind);
{$SCOPEDENUMS OFF}

  /// <summary>Fließzeile mit den drei Auswahllisten.</summary>
  TAtlasStabilityFilterBar = class(TFlowPanel)
  private
    FBoxes: array[TAtlasStabilityChoice] of TComboBox;
    /// <summary>Gewählter Index je Liste; gilt auch, solange die Listen noch leer sind.</summary>
    FPicked: array[TAtlasStabilityChoice] of Integer;
    FVersions: TArray<string>;
    FOnChange: TNotifyEvent;
    /// <summary>Einträge der Liste AChoice.</summary>
    function Captions(AChoice: TAtlasStabilityChoice): TArray<string>;
    /// <summary>Füllt alle Listen und wählt, was gewählt war; ohne Fenster nichts.</summary>
    procedure Fill;
    /// <summary>Der Benutzer hat gewählt: merken und melden.</summary>
    procedure BoxChange(Sender: TObject);
    /// <summary>Auswahlliste AChoice (Boxes).</summary>
    function GetBox(AChoice: TAtlasStabilityChoice): TComboBox;
  protected
    /// <summary>Füllt die Listen, sobald es ein Fenster gibt.</summary>
    procedure CreateWnd; override;
  public
    /// <summary>Drei leere Listen mit der Vorgabe: 30 Tage, alle Versionen, alle Arten.</summary>
    constructor Create(AOwner: TComponent); override;
    /// <summary>Bietet AVersions an (neueste zuerst) und wählt ASelected; '' oder unbekannt = alle.</summary>
    procedure SetVersions(const AVersions: TArray<string>; const ASelected: string);
    /// <summary>Gewählter Zeitraum in Tagen.</summary>
    function Days: Integer;
    /// <summary>Gewählte Atlas-Version; '' = alle.</summary>
    function Version: string;
    /// <summary>Gewählte Ereignisart; leer = alle.</summary>
    function Kinds: TStabilityKinds;
    /// <summary>Auswahlliste AChoice.</summary>
    property Boxes[AChoice: TAtlasStabilityChoice]: TComboBox read GetBox;
    /// <summary>Eine Auswahl hat sich geändert.</summary>
    property OnChange: TNotifyEvent read FOnChange write FOnChange;
  end;

implementation

uses
  System.StrUtils,
  Vcl.Controls,
  Atlas.Plugin.Diagnostics.Strings,
  Atlas.Plugin.Diagnostics.StabilityView;

{ TAtlasStabilityFilterBar }

constructor TAtlasStabilityFilterBar.Create(AOwner: TComponent);
const
  // Bei 96 dpi: so breit wie der längste Eintrag samt Pfeil.
  cWidths: array[TAtlasStabilityChoice] of Integer = (90, 150, 150);
var
  mChoice: TAtlasStabilityChoice;
  mBox: TComboBox;
begin
  inherited Create(AOwner);
  BevelOuter := bvNone;
  ShowCaption := False;
  ParentBackground := True;
  AutoWrap := True;
  AutoSize := True;
  FPicked[TAtlasStabilityChoice.Period] := TAtlasStabilityView.cDefaultPeriod;
  for mChoice := Low(TAtlasStabilityChoice) to High(TAtlasStabilityChoice) do
  begin
    mBox := TComboBox.Create(Self);
    mBox.AlignWithMargins := True;
    mBox.Width := ScaleValue(cWidths[mChoice]);
    mBox.Parent := Self;
    mBox.Style := csDropDownList;
    mBox.OnChange := BoxChange;
    FBoxes[mChoice] := mBox;
  end;
end;

procedure TAtlasStabilityFilterBar.CreateWnd;
begin
  inherited CreateWnd;
  Fill;
end;

function TAtlasStabilityFilterBar.GetBox(AChoice: TAtlasStabilityChoice): TComboBox;
begin
  Result := FBoxes[AChoice];
end;

function TAtlasStabilityFilterBar.Captions(AChoice: TAtlasStabilityChoice): TArray<string>;
var
  mIndex: Integer;
  mKind: TStabilityKind;
begin
  Result := nil;
  case AChoice of
    TAtlasStabilityChoice.Period:
      begin
        SetLength(Result, Length(TAtlasStabilityView.cPeriods));
        for mIndex := 0 to High(TAtlasStabilityView.cPeriods) do
        begin
          Result[mIndex] := TAtlasDiagnosticsStrings.Fmt(TAtlasDiagnosticsTextId.StabilityPeriod,
            [TAtlasStabilityView.cPeriods[mIndex]]);
        end;
      end;
    TAtlasStabilityChoice.Version:
      Result := TArray<string>.Create(TAtlasDiagnosticsStrings.Text(TAtlasDiagnosticsTextId.StabilityAllVersions)) +
        FVersions;
  else
    SetLength(Result, Ord(High(TStabilityKind)) + 2);
    Result[0] := TAtlasDiagnosticsStrings.Text(TAtlasDiagnosticsTextId.StabilityAllKinds);
    for mKind := Low(TStabilityKind) to High(TStabilityKind) do
    begin
      Result[Ord(mKind) + 1] := TAtlasStabilityView.KindText(mKind);
    end;
  end;
end;

procedure TAtlasStabilityFilterBar.Fill;
var
  mCaption: string;
  mChoice: TAtlasStabilityChoice;
begin
  if not HandleAllocated then
  begin
    Exit;
  end;
  for mChoice := Low(TAtlasStabilityChoice) to High(TAtlasStabilityChoice) do
  begin
    FBoxes[mChoice].Items.BeginUpdate;
    try
      FBoxes[mChoice].Items.Clear;
      for mCaption in Captions(mChoice) do
      begin
        FBoxes[mChoice].Items.Add(mCaption);
      end;
    finally
      FBoxes[mChoice].Items.EndUpdate;
    end;
    FBoxes[mChoice].ItemIndex := FPicked[mChoice];
  end;
end;

procedure TAtlasStabilityFilterBar.BoxChange(Sender: TObject);
var
  mChoice: TAtlasStabilityChoice;
begin
  for mChoice := Low(TAtlasStabilityChoice) to High(TAtlasStabilityChoice) do
  begin
    if FBoxes[mChoice].ItemIndex >= 0 then
    begin
      FPicked[mChoice] := FBoxes[mChoice].ItemIndex;
    end;
  end;
  if Assigned(FOnChange) then
  begin
    FOnChange(Self);
  end;
end;

procedure TAtlasStabilityFilterBar.SetVersions(const AVersions: TArray<string>; const ASelected: string);
begin
  FVersions := AVersions;
  FPicked[TAtlasStabilityChoice.Version] := IndexStr(ASelected, AVersions) + 1;
  Fill;
end;

function TAtlasStabilityFilterBar.Days: Integer;
begin
  Result := TAtlasStabilityView.cPeriods[FPicked[TAtlasStabilityChoice.Period]];
end;

function TAtlasStabilityFilterBar.Version: string;
begin
  Result := '';
  if FPicked[TAtlasStabilityChoice.Version] > 0 then
  begin
    Result := FVersions[FPicked[TAtlasStabilityChoice.Version] - 1];
  end;
end;

function TAtlasStabilityFilterBar.Kinds: TStabilityKinds;
begin
  Result := [];
  if FPicked[TAtlasStabilityChoice.Kind] > 0 then
  begin
    Result := [TStabilityKind(FPicked[TAtlasStabilityChoice.Kind] - 1)];
  end;
end;

end.
