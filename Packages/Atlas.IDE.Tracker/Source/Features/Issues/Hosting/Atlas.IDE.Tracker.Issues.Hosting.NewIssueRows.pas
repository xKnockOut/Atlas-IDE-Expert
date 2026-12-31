/// <summary>Gemeinsame Grundlage der Zeilen im Dialog „Issue anlegen“: Texte mit Knöpfen am rechten Rand.</summary>
/// <remarks>
/// Grundlage für „Hinweise“ (#2646) und „Gibt es schon?“ (#3805): Die Ableitung merkt sich ihre Einträge und baut die
/// Steuerelemente bei jeder Änderung neu; hier steht, wie eine Zeile aussieht. Alle Lagen sind schon skaliert.
/// Rechte Anker gelten nicht, solange die Zeile 0 hoch ist: erst die Höhe setzen, dann bauen.</remarks>
unit Atlas.IDE.Tracker.Issues.Hosting.NewIssueRows;

interface

uses
  System.Classes,
  Vcl.Controls,
  Vcl.StdCtrls,
  Vcl.ExtCtrls;

type
  /// <summary>Zeile des Dialogs aus Texten mit Knöpfen am rechten Rand; ohne Einträge 0 hoch.</summary>
  TAtlasNewIssueLineRow = class(TPanel)
  public const
    /// <summary>Abstand am Rand und zwischen Text und Knopf.</summary>
    cGap = 8;
    /// <summary>Höhe einer Zeile mit Knopf.</summary>
    cLineHeight = 26;
  protected
    /// <summary>Alle Steuerelemente der Zeile freigeben.</summary>
    procedure ClearLines;
    /// <summary>Beschriftung AText in ihrer Breite; ATop ist die Oberkante der Textzeile.</summary>
    function AddCaption(const AText: string; ALeft, ATop: Integer): TLabel;
    /// <summary>Knopf in Textbreite, rechtes Ende bei ARight, rechts verankert; ATag nennt den Eintrag.</summary>
    function AddLineButton(const AText: string; ATop, ARight, ATag: Integer; AOnClick: TNotifyEvent): TButton;
    /// <summary>Text von ALeft bis ARight, am Ende „…“, mit dem ganzen Text als Hinweis; wächst mit der Zeile.
    /// </summary>
    function AddLineText(const AText: string; ATop, ALeft, ARight: Integer): TLabel;
  public
    /// <summary>Leere Zeile ab ATop in AParent einhängen (Lage vor Align und Parent).</summary>
    procedure PlaceIn(AParent: TWinControl; ATop: Integer);
  end;

implementation

uses
  System.Math,
  Atlas.Vcl.Forms.Dialog;

const
  cButtonHeight = 24;
  cButtonExtra = 32;
  cButtonMinWidth = 75;
  /// <summary>Text sitzt so viel tiefer als der Knopf daneben.</summary>
  cLabelTop = 4;
  cLabelHeight = 18;

{ TAtlasNewIssueLineRow }

procedure TAtlasNewIssueLineRow.PlaceIn(AParent: TWinControl; ATop: Integer);
begin
  Top := ATop;
  Height := 0;
  Align := alTop;
  Parent := AParent;
  BevelOuter := bvNone;
end;

procedure TAtlasNewIssueLineRow.ClearLines;
begin
  while ControlCount > 0 do
  begin
    Controls[0].Free;
  end;
end;

function TAtlasNewIssueLineRow.AddCaption(const AText: string; ALeft, ATop: Integer): TLabel;
begin
  Result := TLabel.Create(Self);
  Result.Parent := Self;
  Result.ShowAccelChar := False;
  Result.Left := ALeft;
  Result.Top := ATop + ScaleValue(cLabelTop);
  Result.Caption := AText;
end;

function TAtlasNewIssueLineRow.AddLineButton(const AText: string; ATop, ARight, ATag: Integer;
  AOnClick: TNotifyEvent): TButton;
begin
  Result := TButton.Create(Self);
  Result.Parent := Self;
  Result.Caption := AText;
  Result.Tag := ATag;
  Result.OnClick := AOnClick;
  // Breite aus dem Text; ein Knopf misst ihn nicht selbst.
  Result.Width := Max(TAtlasDialog.TextWidth(Font, AText) + ScaleValue(cButtonExtra), ScaleValue(cButtonMinWidth));
  Result.Height := ScaleValue(cButtonHeight);
  Result.Top := ATop;
  Result.Left := ARight - Result.Width;
  Result.Anchors := [akTop, akRight];
end;

function TAtlasNewIssueLineRow.AddLineText(const AText: string; ATop, ALeft, ARight: Integer): TLabel;
begin
  Result := TLabel.Create(Self);
  Result.AutoSize := False;
  Result.ShowAccelChar := False;
  Result.EllipsisPosition := epEndEllipsis;
  Result.Parent := Self;
  Result.SetBounds(ALeft, ATop + ScaleValue(cLabelTop), Max(0, ARight - ALeft), ScaleValue(cLabelHeight));
  Result.Anchors := [akLeft, akTop, akRight];
  Result.Caption := AText;
  Result.Hint := AText;
  Result.ShowHint := True;
end;

end.
