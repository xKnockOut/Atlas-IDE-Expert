/// <summary>Graue Status- bzw. Summenzeile unter einer Liste, die bei schmalem Fenster einheitlich mit „…“
/// kürzt.</summary>
/// <remarks>
/// Status- bzw. Summenzeile unter einer Liste („12 von 40 Einträgen“, gewählter Ort). Frames legten sie je selbst an:
/// TLabel mit alBottom, Rand, ohne Kürzel-Zeichen, grau über UseFontColor, leerer Text; bei schmalem Fenster mal mit
/// „…“ gekürzt, mal abgeschnitten.
/// - Kürzt immer am Ende mit „…“ (EllipsisPosition), damit die Zeile im schmalen Andockfenster lesbar endet.
/// - Grau folgt dem Thema (TAtlasUiTheme.UseFontColor mit clGrayText), auch nach einem Themenwechsel.
/// - ShowFull: Ist der Text gekürzt, zeigt der Tooltipp ihn ganz (Hint folgt dem Text, wenn gesetzt).
/// Ausrichtung und Lage kann der Aufrufer wie bei jedem TLabel ändern (etwa alRight und rechtsbündig).</remarks>
unit Atlas.Vcl.Controls.StatusLine;

interface

uses
  Winapi.Messages,
  System.Classes,
  Vcl.Controls,
  Vcl.StdCtrls;

type
  TAtlasStatusLabel = class(TLabel)
  private
    FShowFull: Boolean;
    /// <summary>Mit AValue zeigt der Tooltipp den ganzen Text (ShowHint an, Hint = Caption); ausschalten lässt Hint und
    /// ShowHint stehen.</summary>
    procedure SetShowFull(AValue: Boolean);
    /// <summary>Neuer Text: mit ShowFull folgt der Tooltipp der Beschriftung.</summary>
    procedure CMTextChanged(var Message: TMessage); message CM_TEXTCHANGED;
  public
    /// <summary>Legt die Zeile mit alBottom, Rand, grauer Schrift und Kürzung am Ende an.</summary>
    constructor Create(AOwner: TComponent); override;
    /// <summary>Tooltipp zeigt den ganzen Text (Hint folgt Caption, ShowHint an).</summary>
    property ShowFull: Boolean read FShowFull write SetShowFull;
  end;

implementation

uses
  Vcl.Graphics,
  Atlas.Vcl.Theme.Service;

{ TAtlasStatusLabel }

constructor TAtlasStatusLabel.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  Align := alBottom;
  AlignWithMargins := True;
  ShowAccelChar := False;
  EllipsisPosition := epEndEllipsis;
  TAtlasUiTheme.UseFontColor(Self, clGrayText);
  Caption := '';
end;

procedure TAtlasStatusLabel.SetShowFull(AValue: Boolean);
begin
  FShowFull := AValue;
  if FShowFull then
  begin
    ShowHint := True;
    Hint := Caption;
  end;
end;

procedure TAtlasStatusLabel.CMTextChanged(var Message: TMessage);
begin
  inherited;
  if FShowFull then
  begin
    Hint := Caption;
  end;
end;

end.
