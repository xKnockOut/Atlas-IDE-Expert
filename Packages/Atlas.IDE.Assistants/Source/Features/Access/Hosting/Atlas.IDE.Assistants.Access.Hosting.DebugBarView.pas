/// <summary>Leiste im Editorfenster, solange ein KI-Assistent den Debugger steuert (#1874).</summary>
/// <remarks>
/// Links, wer debuggt, wie viele Aufträge und das letzte Werkzeug; rechts „Pause für KI“ (bzw. „Fortsetzen“) und
/// „Übernehmen“. Gezeichnet wie die übrigen Editorleisten (TAtlasEditorBar: Höhe nach DPI, Klick beim Loslassen,
/// Tooltips). Texte und Klicks setzt die IDE-Schicht (Atlas.IDE.Assistants.Access.Hosting.DebugBar); Beschriftung,
/// Lage, Treffer und Tooltips kommen aus Atlas.IDE.Assistants.Access.Hosting.DebugBarModel, die Leiste misst und
/// zeichnet nur.</remarks>
unit Atlas.IDE.Assistants.Access.Hosting.DebugBarView;

interface

uses
  System.SysUtils,
  System.Classes,
  System.Types,
  Atlas.Vcl.Controls.EditorBar,
  Atlas.IDE.Assistants.Access.Contract.DebugBar,
  Atlas.IDE.Assistants.Access.Hosting.DebugBarModel,
  Atlas.Text.TestSeam;

type
  TAtlasAssistantDebugBar = class(TAtlasEditorBar)
  private
    FView: TAtlasAssistantDebugView;
    FButtons: TAtlasDebugBarRects;
    FOnButton: TProc<TAtlasAssistantDebugButton>;
    /// <summary>Knöpfe nach Stand und Größe neu anordnen; ohne Fensterhandle später.</summary>
    procedure Layout;
    /// <summary>Maße der Leiste für das Modell, nach DPI skaliert.</summary>
    function Metrics: TAtlasDebugBarMetrics;
  protected
    function PartAt(AX, AY: Integer): Integer; override;
    function PartHint(APart: Integer): string; override;
    procedure PartClicked(APart: Integer; AShift: TShiftState; AX, AY: Integer); override;
    procedure Paint; override;
    procedure Resize; override;
  public
    /// <summary>Stand AView übernehmen, neu anordnen und neu zeichnen.</summary>
    procedure SetView(const AView: TAtlasAssistantDebugView);
    /// <summary>Fläche eines Knopfs (Client; für Tests); leer, wenn er fehlt.</summary>
    [TestSeam]
    function ButtonRect(AButton: TAtlasAssistantDebugButton): TRect;
    /// <summary>Wie ein Klick auf den Knopf am Punkt (Client): meldet OnButton, wenn dort einer ist (für
    /// Tests).</summary>
    [TestSeam]
    procedure ClickAt(AX, AY: Integer);
    /// <summary>Angezeigter Stand.</summary>
    property View: TAtlasAssistantDebugView read FView;
    /// <summary>Klick auf einen Knopf.</summary>
    property OnButton: TProc<TAtlasAssistantDebugButton> read FOnButton write FOnButton;
  end;

implementation

uses
  Vcl.Graphics;

const
  cPad = 8;
  cGap = 6;
  cInset = 3;
  /// <summary>Rundung der Knopfecken.</summary>
  cRound = 4;

{ TAtlasAssistantDebugBar }

function TAtlasAssistantDebugBar.Metrics: TAtlasDebugBarMetrics;
begin
  Result.Width := ClientWidth;
  Result.Height := ClientHeight;
  Result.Pad := Scale(cPad);
  Result.Gap := Scale(cGap);
  Result.Inset := Scale(cInset);
end;

procedure TAtlasAssistantDebugBar.Layout;
begin
  // Text messen braucht ein Fenster; Resize und Paint holen es nach.
  if not HandleAllocated then
  begin
    Exit;
  end;
  Canvas.Font := Font;
  FButtons := TAtlasDebugBarModel.Place(FView, Metrics,
    function(AText: string): Integer
    begin
      Result := Canvas.TextWidth(AText);
    end);
end;

procedure TAtlasAssistantDebugBar.SetView(const AView: TAtlasAssistantDebugView);
begin
  FView := AView;
  Layout;
  Invalidate;
end;

function TAtlasAssistantDebugBar.ButtonRect(AButton: TAtlasAssistantDebugButton): TRect;
begin
  Result := FButtons[AButton];
end;

procedure TAtlasAssistantDebugBar.ClickAt(AX, AY: Integer);
begin
  PartClicked(PartAt(AX, AY), [], AX, AY);
end;

procedure TAtlasAssistantDebugBar.Resize;
begin
  inherited Resize;
  Layout;
end;

function TAtlasAssistantDebugBar.PartAt(AX, AY: Integer): Integer;
begin
  Result := TAtlasDebugBarModel.PartAt(FButtons, AX, AY);
end;

function TAtlasAssistantDebugBar.PartHint(APart: Integer): string;
begin
  Result := TAtlasDebugBarModel.Hint(FView, APart);
end;

procedure TAtlasAssistantDebugBar.PartClicked(APart: Integer; AShift: TShiftState; AX, AY: Integer);
begin
  if (APart < Ord(Low(TAtlasAssistantDebugButton))) or (APart > Ord(High(TAtlasAssistantDebugButton))) or
    not Assigned(FOnButton) then
  begin
    Exit;
  end;
  FOnButton(TAtlasAssistantDebugButton(APart));
end;

procedure TAtlasAssistantDebugBar.Paint;
var
  mButton: TAtlasAssistantDebugButton;
  mRect: TRect;
  mText: string;
  mY: Integer;
begin
  Layout;
  PaintChrome(True);
  Canvas.Font := Font;
  mY := (ClientHeight - Canvas.TextHeight('Ag')) div 2;
  for mButton := Low(TAtlasAssistantDebugButton) to High(TAtlasAssistantDebugButton) do
  begin
    mRect := FButtons[mButton];
    if mRect.IsEmpty then
    begin
      Continue;
    end;
    Canvas.Brush.Style := bsSolid;
    Canvas.Pen.Color := TColor(Colors.Line);
    Canvas.Brush.Color := TColor(Colors.Surface);
    if Hot = Ord(mButton) then
    begin
      Canvas.Brush.Color := TColor(Colors.AccentSoft);
    end;
    Canvas.RoundRect(mRect.Left, mRect.Top, mRect.Right, mRect.Bottom, Scale(cRound), Scale(cRound));
    Canvas.Brush.Style := bsClear;
    Canvas.Font.Color := TColor(Colors.Text);
    mText := TAtlasDebugBarModel.Caption(FView, mButton);
    Canvas.TextOut(mRect.Left + (mRect.Width - Canvas.TextWidth(mText)) div 2, mY, mText);
  end;
  // Text links, vor den Knöpfen abgeschnitten.
  mRect := TAtlasDebugBarModel.TextRect(FButtons, Metrics);
  if not mRect.IsEmpty then
  begin
    Canvas.Brush.Style := bsClear;
    Canvas.Font.Color := TColor(Colors.Accent);
    mText := FView.Text;
    Canvas.TextRect(mRect, mText, [tfSingleLine, tfVerticalCenter, tfEndEllipsis, tfNoPrefix]);
  end;
end;

end.
