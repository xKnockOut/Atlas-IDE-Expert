/// <summary>Auswahlliste der Optionsseiten, als eigene Unit für Dialoge, die die Seite nicht einbinden sollen
/// (#1450).</summary>
/// <remarks>
/// Auswahlliste der Optionsseiten (eigene Unit, damit Dialoge der Seite sie
/// nutzen, ohne die Seite einzubinden, #1450). Die aufgeklappte Liste ist so
/// breit wie der längste Eintrag (höchstens der Arbeitsbereich des Monitors),
/// damit lange Einträge in schmalen Feldern lesbar bleiben.</remarks>
unit Atlas.Vcl.Options.ChoiceBox;

interface

uses
  System.Classes,
  Vcl.StdCtrls;

type
  /// <summary>Klappliste, deren Auswahl auch ohne Fensterhandle gilt: Choice liest und setzt mit Fenster
  /// ItemIndex, ohne Fenster den gemerkten Wert FChoice. Nachfahren setzen FChoice in CreateWnd wieder und
  /// sichern es in DestroyWnd.</summary>
  TAtlasHeldChoiceBox = class(TComboBox)
  private
    /// <summary>Mit Fenster ItemIndex, sonst der gemerkte Wert; -1 = keine Auswahl.</summary>
    function GetChoice: Integer;
    /// <summary>Merkt AValue für die Zeit ohne Fenster und setzt mit Fenster zugleich ItemIndex.</summary>
    procedure SetChoice(AValue: Integer);
    /// <summary>Breite der aufgeklappten Liste nach dem längsten Eintrag; braucht ein Fenster.</summary>
    procedure FitDroppedWidth;
  protected
    /// <summary>Auswahl ohne Fenster, -1 = keine.</summary>
    FChoice: Integer;
    /// <summary>Passt vor dem Aufklappen die Breite der Liste an die Einträge an.</summary>
    procedure DropDown; override;
  public
    constructor Create(AOwner: TComponent); override;
    /// <summary>Breite der aufgeklappten Liste: der breiteste Text plus AExtra (Rand und Bildlaufleiste), nie
    /// schmaler als das Feld (AWidth) und nie breiter als AMaxWidth (außer das Feld selbst ist breiter).</summary>
    class function DroppedWidth(AWidth, AMaxWidth, AExtra: Integer; const ATextWidths: TArray<Integer>): Integer;
      static;
    /// <summary>Gewählter Eintrag, -1 = keiner; gilt auch ohne Fenster.</summary>
    property Choice: Integer read GetChoice write SetChoice;
  end;

  /// <summary>Auswahlliste, die Einträge und Auswahl ohne Fensterhandle hält: Die IDE erzeugt und lädt die
  /// Optionsseiten, bevor sie ein übergeordnetes Fenster haben; Items.Add bräuchte dann schon eins. Mit
  /// Style = csDropDown (freie Eingabe) bleibt ein Text ohne passenden Eintrag (Choice = -1) beim Anlegen des
  /// Fensters und beim Füllen der Einträge stehen.</summary>
  TAtlasChoiceBox = class(TAtlasHeldChoiceBox)
  private
    FChoices: TArray<string>;
    /// <summary>Freie Eingabe AText wieder zeigen, wenn kein Eintrag gewählt ist (nur csDropDown).</summary>
    procedure KeepFreeText(const AText: string);
  protected
    procedure CreateWnd; override;
    procedure DestroyWnd; override;
  public
    constructor Create(AOwner: TComponent); override;
    /// <summary>Übernimmt die Einträge AItems; mit Fenster sofort in die Liste, Auswahl und freie Eingabe bleiben. Ohne
    /// Fenster folgen sie in CreateWnd.</summary>
    procedure SetChoices(const AItems: array of string);
  end;

implementation

uses
  System.Math,
  Winapi.Windows,
  Winapi.Messages,
  Vcl.Forms;

const
  /// <summary>Rand links und rechts plus Bildlaufleiste der Liste, bei 96 dpi.</summary>
  cDropExtra = 32;
  cDesignPpi = 96;

{ TAtlasHeldChoiceBox }

class function TAtlasHeldChoiceBox.DroppedWidth(AWidth, AMaxWidth, AExtra: Integer;
  const ATextWidths: TArray<Integer>): Integer;
var
  mText: Integer;
begin
  Result := AWidth;
  for mText in ATextWidths do
  begin
    Result := Max(Result, Min(mText + AExtra, AMaxWidth));
  end;
end;

procedure TAtlasHeldChoiceBox.FitDroppedWidth;
var
  mWidths: TArray<Integer>;
  mIndex: Integer;
begin
  Canvas.Font := Font;
  SetLength(mWidths, Items.Count);
  for mIndex := 0 to Items.Count - 1 do
  begin
    mWidths[mIndex] := Canvas.TextWidth(Items[mIndex]);
  end;
  SendMessage(Handle, CB_SETDROPPEDWIDTH, DroppedWidth(Width, Screen.MonitorFromWindow(Handle).WorkareaRect.Width,
    MulDiv(cDropExtra, CurrentPPI, cDesignPpi), mWidths), 0);
end;

procedure TAtlasHeldChoiceBox.DropDown;
begin
  // Erst beim Aufklappen: Dann gibt es Fenster, Einträge und die endgültige Schrift (DPI, Thema).
  FitDroppedWidth;
  inherited DropDown;
end;

constructor TAtlasHeldChoiceBox.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FChoice := -1;
end;

function TAtlasHeldChoiceBox.GetChoice: Integer;
begin
  if HandleAllocated then
  begin
    Result := ItemIndex;
  end
  else
  begin
    Result := FChoice;
  end;
end;

procedure TAtlasHeldChoiceBox.SetChoice(AValue: Integer);
begin
  FChoice := AValue;
  if HandleAllocated then
  begin
    ItemIndex := AValue;
  end;
end;

{ TAtlasChoiceBox }

constructor TAtlasChoiceBox.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  Style := csDropDownList;
end;

procedure TAtlasChoiceBox.CreateWnd;
var
  mItem: string;
  mText: string;
begin
  // Ohne Fenster liest Text den gemerkten Wert (auch den, den DestroyWnd beim RecreateWnd sichert).
  mText := Text;
  inherited CreateWnd;
  if Items.Count = 0 then
  begin
    for mItem in FChoices do
    begin
      Items.Add(mItem);
    end;
  end;
  ItemIndex := FChoice;
  KeepFreeText(mText);
end;

procedure TAtlasChoiceBox.KeepFreeText(const AText: string);
begin
  // ItemIndex := -1 und Items.Clear leeren das Eingabefeld.
  if (Style = csDropDown) and (FChoice < 0) and (Text <> AText) then
  begin
    Text := AText;
  end;
end;

procedure TAtlasChoiceBox.DestroyWnd;
begin
  // Auswahl sichern, bevor das Fenster wegfällt (RecreateWnd); CreateWnd setzt sie wieder. So ändert der
  // Getter nichts (getter-side-effect, #1052).
  FChoice := ItemIndex;
  inherited DestroyWnd;
end;

procedure TAtlasChoiceBox.SetChoices(const AItems: array of string);
var
  mIndex: Integer;
  mText: string;
begin
  SetLength(FChoices, Length(AItems));
  for mIndex := 0 to High(AItems) do
  begin
    FChoices[mIndex] := AItems[mIndex];
  end;
  if HandleAllocated then
  begin
    mText := Text;
    Items.Clear;
    for mIndex := 0 to High(FChoices) do
    begin
      Items.Add(FChoices[mIndex]);
    end;
    ItemIndex := FChoice;
    KeepFreeText(mText);
  end;
end;

end.
